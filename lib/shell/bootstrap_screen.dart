import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:reefy/core/route_names.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/main_menu_screen.dart';
import 'package:reefy/shell/permission_copy.dart';
import 'package:reefy/shell/shell_chrome.dart';
import 'package:reefy/shell/splash_art.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// The animated splash, and the place where the first-launch permission
/// questions are asked.
///
/// It picks up where the native splash (three dots on night blue) leaves
/// off: the dots breathe, two more colors pop in, they fly out weaving a
/// knot of ribbons, the knot closes with a flash and confetti, and the word
/// drops in. A tap skips to the end. With reduced motion, or in tests, the
/// intro is skipped.
///
/// Then, if [PermissionFlow.launchQueue] has questions, the knot moves up
/// and one card at a time asks them. Otherwise the menu fades in.
class BootstrapScreen extends StatefulWidget {
  const BootstrapScreen({super.key});

  /// Longest wait for the saved profile before the menu opens anyway.
  static const Duration saveTimeout = Duration(seconds: 4);

  @override
  State<BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends State<BootstrapScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: SplashArt.introDuration,
  );
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );
  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  bool _motion = true;
  bool _started = false;
  bool _impactFired = false;
  bool _leaving = false;
  bool _busy = false;
  List<PermissionStep> _queue = const <PermissionStep>[];
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _intro.addListener(_onIntroTick);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    _lift.dispose();
    _exit.dispose();
    super.dispose();
  }

  ReefyServices? get _services => ReefyScope.maybeOf(context);

  void _onIntroTick() {
    if (!_impactFired && _intro.value >= SplashBeats.impact) {
      _impactFired = true;
      final ReefyServices? services = _services;
      services?.haptics.fire(HapticCue.heavy);
      services?.audio.play(AudioCue.levelUp);
    }
  }

  Future<void> _start() async {
    if (_started || !mounted) {
      return;
    }
    _started = true;
    // The platform call is asynchronous and the manifests already lock
    // portrait, so nothing waits on it.
    unawaited(applyShellChrome());
    _motion = AmbientMotion.allowed(context);
    final ReefyServices? services = _services;

    final Future<void> intro;
    if (_motion) {
      unawaited(_loop.repeat());
      intro = _intro.forward().orCancel.catchError((Object _) {});
    } else {
      _intro.value = 1;
      intro = Future<void>.value();
    }

    List<PermissionStep> queue = const <PermissionStep>[];
    if (services != null) {
      try {
        await services.ready.timeout(BootstrapScreen.saveTimeout);
      } on TimeoutException {
        // A slow disk must not hold the player here. The questions wait for
        // the next launch.
      }
      queue = await services.permissions.launchQueue();
    }
    await intro;
    if (!mounted) {
      return;
    }
    if (queue.isEmpty) {
      await _leave();
      return;
    }
    setState(() {
      _queue = queue;
      _index = 0;
    });
    if (_motion) {
      await _lift.forward();
    } else {
      _lift.value = 1;
    }
  }

  void _skip() {
    if (_intro.isAnimating) {
      // Jumping to the end cancels the running forward(), which completes
      // the intro future through orCancel.
      _intro.value = 1;
    }
  }

  Future<void> _answer(bool accepted) async {
    final ReefyServices? services = _services;
    if (_busy || services == null || _index >= _queue.length) {
      return;
    }
    setState(() => _busy = true);
    // A failure is not shown: the question simply comes back next launch.
    await services.permissions.answer(_queue[_index], accepted: accepted);
    if (!mounted) {
      return;
    }
    if (_index + 1 < _queue.length) {
      setState(() {
        _index += 1;
        _busy = false;
      });
      return;
    }
    await _leave();
  }

  Future<void> _leave() async {
    if (_leaving || !mounted) {
      return;
    }
    _leaving = true;
    if (_motion) {
      await _exit.forward();
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: RouteNames.mainMenu),
        // With reduced motion the menu replaces the splash at once.
        transitionDuration: _motion
            ? const Duration(milliseconds: 360)
            : Duration.zero,
        pageBuilder: (BuildContext context, _, _) => const MainMenuScreen(),
        transitionsBuilder:
            (
              BuildContext context,
              Animation<double> animation,
              _,
              Widget child,
            ) {
              final Animation<double> curve = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              );
              return FadeTransition(
                opacity: curve,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 1.06, end: 1).animate(curve),
                  child: child,
                ),
              );
            },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final bool asking = _queue.isNotEmpty && !_leaving;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: asking ? null : _skip,
      child: ColoredBox(
        color: ReefyColors.inkDeep,
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[
            _intro,
            _loop,
            _lift,
            _exit,
          ]),
          builder: (BuildContext context, Widget? child) {
            final double t = _intro.value;
            final double lift = Curves.easeInOutCubic.transform(_lift.value);
            final double impact = SplashEase.seg(
              t,
              SplashBeats.impact,
              SplashBeats.impact + 0.12,
            );
            // A short camera shake when the knot closes.
            final double shake = impact > 0 && impact < 1
                ? math.sin(impact * math.pi * 7) * (1 - impact) * 6
                : 0;
            return Transform.translate(
              offset: Offset(shake, -shake * 0.5),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  CustomPaint(
                    painter: SplashPainter(
                      t: t,
                      loop: _loop.value,
                      lift: lift,
                      exit: _exit.value,
                    ),
                  ),
                  _Wordmark(
                    t: t,
                    loop: _loop.value,
                    lift: lift,
                    exit: _exit.value,
                  ),
                  if (!asking && _motion)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 36,
                      child: SafeArea(
                        top: false,
                        child: Opacity(
                          opacity:
                              0.55 *
                              SplashEase.seg(t, 0.25, 0.4) *
                              (1 - SplashEase.seg(t, 0.92, 1)),
                          child: Text(
                            s.splashTapToSkip,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.fontFamily,
                              color: ReefyColors.mist,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (asking)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Opacity(
                        opacity: 1 - _exit.value,
                        child: FractionalTranslation(
                          translation: Offset(0, 1 - lift),
                          child: child,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
          child: asking ? _buildCard(context, s) : null,
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, Strings s) {
    final PermissionStep step = _queue[_index];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: _motion ? 320 : 0),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.25, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: _PermissionCard(
            key: ValueKey<PermissionKind>(step.kind),
            step: step,
            index: _index,
            count: _queue.length,
            busy: _busy,
            onAccept: () => _answer(true),
            onLater: step.canPostpone ? () => _answer(false) : null,
          ),
        ),
      ),
    );
  }
}

/// REEFY, letter by letter, with a light sweep, then the tagline.
class _Wordmark extends StatelessWidget {
  const _Wordmark({
    required this.t,
    required this.loop,
    required this.lift,
    required this.exit,
  });

  final double t;
  final double loop;
  final double lift;
  final double exit;

  @override
  Widget build(BuildContext context) {
    const String word = 'REEFY';
    final Strings s = Strings.of(context);
    final String? family = Theme.of(context).textTheme.bodyLarge?.fontFamily;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final Size size = box.biggest;
        final double u = SplashPainter.unit(size);
        final Offset c = SplashPainter.knotCenter(size, lift);
        final double scale =
            (1 - 0.28 * lift) * (1 + 0.6 * SplashEase.inOut(exit));
        final double fontSize = u * 0.13;
        final double shine = SplashEase.seg(t, SplashBeats.shineStart, 1);
        final double tagline = SplashEase.seg(t, 0.84, 1) * (1 - lift);

        final Widget letters = Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var i = 0; i < word.length; i++)
              () {
                final double start =
                    SplashBeats.lettersStart +
                    i *
                        (SplashBeats.lettersEnd -
                            SplashBeats.lettersStart -
                            0.12) /
                        (word.length - 1);
                final double p = SplashEase.seg(t, start, start + 0.12);
                final double bob =
                    math.sin(loop * 2 * math.pi * 2 - i * 0.7) *
                    fontSize *
                    0.04;
                final Color color = ReefyColors.sorting[i % 5];
                return Opacity(
                  opacity: p.clamp(0, 1).toDouble(),
                  child: Transform.translate(
                    offset: Offset(
                      0,
                      (1 - SplashEase.out(p)) * -fontSize * 1.6 + bob,
                    ),
                    child: Transform.scale(
                      scale: 0.4 + 0.6 * SplashEase.back(p),
                      child: Text(
                        word[i],
                        style: TextStyle(
                          fontFamily: family,
                          fontSize: fontSize,
                          fontWeight: FontWeight.w900,
                          height: 1,
                          decoration: TextDecoration.none,
                          color: color,
                          shadows: <Shadow>[
                            Shadow(
                              color: Color.lerp(
                                color,
                                const Color(0xFF000000),
                                0.55,
                              )!,
                              offset: Offset(0, fontSize * 0.08),
                            ),
                            Shadow(
                              color: color.withValues(alpha: 0.6),
                              blurRadius: fontSize * 0.35,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }(),
          ],
        );

        // A band of light crosses the word once, then rests off to the side.
        final Widget shined = shine <= 0 || shine >= 1
            ? letters
            : ShaderMask(
                blendMode: BlendMode.srcATop,
                shaderCallback: (Rect bounds) {
                  final double x = -0.4 + 1.8 * SplashEase.inOut(shine);
                  return LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: const <Color>[
                      Color(0x00FFFFFF),
                      Color(0xCCFFFFFF),
                      Color(0x00FFFFFF),
                    ],
                    stops: <double>[
                      (x - 0.18).clamp(0, 1).toDouble(),
                      x.clamp(0, 1).toDouble(),
                      (x + 0.18).clamp(0, 1).toDouble(),
                    ],
                  ).createShader(bounds);
                },
                child: letters,
              );

        return Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              top: c.dy - fontSize * 0.55,
              child: Transform.scale(
                scale: scale,
                child: Semantics(
                  label: word,
                  excludeSemantics: true,
                  child: Center(child: FittedBox(child: shined)),
                ),
              ),
            ),
            if (tagline > 0)
              Positioned(
                left: 24,
                right: 24,
                top: c.dy + u * 0.45,
                child: Opacity(
                  opacity: tagline * (1 - exit),
                  child: Transform.translate(
                    offset: Offset(0, (1 - SplashEase.out(tagline)) * 12),
                    child: Text(
                      s.tagline,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: family,
                        color: ReefyColors.mist,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One permission question on the splash.
class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.step,
    required this.index,
    required this.count,
    required this.busy,
    required this.onAccept,
    required this.onLater,
    super.key,
  });

  final PermissionStep step;
  final int index;
  final int count;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final PermissionCopy copy = PermissionCopy.of(s, step.kind);
    final IconData icon = copy.icon;
    final Color tint = copy.tint;
    final String title = copy.title;
    final String body = copy.body;
    final String yes = copy.yes;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(color: tint.withValues(alpha: 0.25), blurRadius: 36),
        ],
      ),
      child: Material(
        color: ReefyColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: tint.withValues(alpha: 0.45), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tint.withValues(alpha: 0.18),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: tint.withValues(alpha: 0.35),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: Icon(icon, color: tint, size: 30),
                  ),
                  const Spacer(),
                  if (count > 1)
                    Row(
                      children: <Widget>[
                        for (var i = 0; i < count; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.only(left: 6),
                            width: i == index ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i <= index
                                  ? tint
                                  : ReefyColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
              if (count > 1)
                Semantics(
                  label: s.permissionStep(index + 1, count),
                  child: const SizedBox(height: 14),
                )
              else
                const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  color: ReefyColors.cream,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                style: const TextStyle(
                  color: ReefyColors.mist,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              ChunkyButton(
                label: yes,
                tone: ButtonTone.sun,
                height: 56,
                fontSize: 19,
                onPressed: busy ? null : onAccept,
              ),
              if (onLater != null)
                TextButton(
                  onPressed: busy ? null : onLater,
                  child: Text(
                    s.notNow,
                    style: const TextStyle(
                      color: ReefyColors.mist,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
