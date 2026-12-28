import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:reefy/game/fish_art.dart';
import 'package:reefy/game/presentation.dart';

import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_scope.dart';

/// Switches looping decoration off. Widget tests turn it off so
/// `pumpAndSettle` can settle; it never changes rules or input.
abstract final class AmbientMotion {
  static bool enabled = true;

  /// True when looping decoration may run here: not in tests, and not when
  /// the player asked the system to reduce motion.
  static bool allowed(BuildContext context) {
    return enabled && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }
}

/// The light click every tappable control gives: the button sound and a
/// selection tick.
void tapFeedback(BuildContext context) {
  final services = ReefyScope.maybeOf(context);
  services?.audio.play(AudioCue.button);
  services?.haptics.fire(HapticCue.tap);
}

/// Shrinks its child a little while a finger is down, then calls [onTap]
/// with the tap sound and haptic. The whole box is the touch target.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.child,
    required this.onTap,
    this.scale = 0.95,
    this.feedback = true,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  /// Plays [tapFeedback] before [onTap].
  final bool feedback;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) {
      setState(() => _down = down);
    }
  }

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onTap = widget.onTap;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: onTap == null ? null : (_) => _set(true),
      onTapUp: onTap == null ? null : (_) => _set(false),
      onTapCancel: onTap == null ? null : () => _set(false),
      onTap: onTap == null
          ? null
          : () {
              if (widget.feedback) {
                tapFeedback(context);
              }
              onTap();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Starts or stops a looping decoration.
void _syncMotion(
  AnimationController controller,
  bool on, {
  bool reverse = false,
}) {
  if (on && !controller.isAnimating) {
    controller.repeat(reverse: reverse);
  } else if (!on && controller.isAnimating) {
    controller.stop();
  }
}

/// Public twin of [_syncMotion] for other looping decorations in the shell.
void syncAmbientMotion(
  AnimationController controller,
  BuildContext context, {
  bool reverse = false,
}) {
  _syncMotion(controller, AmbientMotion.allowed(context), reverse: reverse);
}

/// Night gradient with slow floating shapes in the sorting colors.
class NightBackground extends StatefulWidget {
  const NightBackground({required this.child, this.shapes = 9, super.key});

  final Widget child;
  final int shapes;

  @override
  State<NightBackground> createState() => _NightBackgroundState();
}

class _NightBackgroundState extends State<NightBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion(_controller, AmbientMotion.allowed(context));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF0F4A6E), ReefyColors.inkDeep],
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _FloatingShapes(_controller, widget.shapes),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _FloatingShapes extends CustomPainter {
  _FloatingShapes(this.animation, this.count) : super(repaint: animation);

  final Animation<double> animation;
  final int count;
  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final math.Random random = math.Random(7);
    final double t = animation.value;
    for (var i = 0; i < count; i++) {
      final Color color = ReefyColors.sorting[i % ReefyColors.sorting.length];
      final double baseX = random.nextDouble();
      final double baseY = random.nextDouble();
      final double radius = 10 + random.nextDouble() * 26;
      final double speed = 0.5 + random.nextDouble();
      final double phase = random.nextDouble() * math.pi * 2;
      final double y =
          ((baseY - t * speed * 0.5) % 1.0) * (size.height + 120) - 60;
      final double x =
          baseX * size.width + math.sin(t * math.pi * 2 * speed + phase) * 18;
      _paint.color = color.withValues(alpha: 0.13);
      canvas.save();
      canvas.translate(x, y);
      if (i % 3 == 0) {
        // A bubble rising.
        _paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x22FFFFFF);
        canvas.drawCircle(Offset.zero, radius * 0.6, _paint);
        _paint.style = PaintingStyle.fill;
      } else {
        // A fish silhouette drifting by.
        canvas.rotate(math.sin(t * math.pi * 2 + phase) * 0.15 + math.pi / 2);
        canvas.drawPath(
          ObjectArt.shape(
            Rect.fromCenter(
              center: Offset.zero,
              width: radius * 2.4,
              height: radius * 1.8,
            ),
            ObjectShape.rounded,
          ),
          _paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FloatingShapes oldDelegate) => false;
}

/// The REEFY word mark, each letter in a sorting color.
class ReefyLogo extends StatefulWidget {
  const ReefyLogo({required this.size, super.key});

  final double size;

  @override
  State<ReefyLogo> createState() => _ReefyLogoState();
}

class _ReefyLogoState extends State<ReefyLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion(_controller, AmbientMotion.allowed(context));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const String word = 'REEFY';
    return Semantics(
      label: word,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final String? family = Theme.of(context)
              .textTheme
              .bodyLarge
              ?.fontFamily;
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (var i = 0; i < word.length; i++)
                  Transform.translate(
                    offset: Offset(
                      0,
                      math.sin((_controller.value * 2 * math.pi) - i * 0.7) *
                          widget.size *
                          0.05,
                    ),
                    child: Text(
                      word[i],
                      style: TextStyle(
                        fontFamily: family,
                        fontSize: widget.size,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        color: ReefyColors.sorting[i % 5],
                        shadows: <Shadow>[
                          Shadow(
                            color: Color.lerp(
                              ReefyColors.sorting[i % 5],
                              const Color(0xFF000000),
                              0.55,
                            )!,
                            offset: Offset(0, widget.size * 0.08),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Rounded surface card.
class ReefyCard extends StatelessWidget {
  const ReefyCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = ReefyColors.surface,
    this.border,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color? border;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget body = Padding(padding: padding, child: child);
    final Widget card = Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: border ?? ReefyColors.stroke, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: body,
    );
    if (onTap == null) {
      return card;
    }
    return Semantics(
      button: true,
      child: Pressable(scale: 0.97, onTap: onTap, child: card),
    );
  }
}

/// Gold coin with an amount.
class CoinPill extends StatelessWidget {
  const CoinPill({required this.coins, super.key});

  final int coins;

  @override
  Widget build(BuildContext context) {
    return Semantics(label: '$coins', excludeSemantics: true, child: _pill());
  }

  Widget _pill() {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ReefyColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const CoinIcon(size: 24),
          const SizedBox(width: 6),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: coins.toDouble()),
            duration: const Duration(milliseconds: 500),
            builder: (BuildContext context, double value, Widget? child) {
              return Text(
                '${value.round()}',
                style: const TextStyle(
                  color: ReefyColors.cream,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class CoinIcon extends StatelessWidget {
  const CoinIcon({this.size = 20, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFFE680), Color(0xFFFFB020)],
        ),
        border: Border.all(color: const Color(0xFFC98A00), width: 2),
      ),
      alignment: Alignment.center,
      child: Container(
        width: size * 0.36,
        height: size * 0.36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFC98A00), width: 1.5),
        ),
      ),
    );
  }
}

/// A rounded progress bar.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    required this.value,
    this.color = ReefyColors.mint,
    this.height = 10,
    super.key,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const ColoredBox(color: Color(0x55000000)),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: value.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double v, Widget? child) {
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(height),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Level number in a star-ish badge, with an XP bar beside it.
class LevelBar extends StatelessWidget {
  const LevelBar({
    required this.level,
    required this.into,
    required this.need,
    required this.label,
    super.key,
  });

  final int level;
  final int into;
  final int need;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[ReefyColors.grape, Color(0xFF7C3FDB)],
            ),
            border: Border.all(color: ReefyColors.cream, width: 2),
          ),
          alignment: Alignment.center,
          child: Text(
            '$level',
            style: const TextStyle(
              color: ReefyColors.cream,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  color: ReefyColors.mist,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              ProgressBar(
                value: need <= 0 ? 0 : into / need,
                color: ReefyColors.grape,
                height: 8,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A round icon button used in the HUD and on page bars.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 46,
    this.color = ReefyColors.surfaceHigh,
    this.badge,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;
  final Color color;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    // Small icons still get a 48 point touch target around them.
    final double box = math.max(48, size + 6);
    final double inset = (box - size) / 2;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: tooltip,
      excludeSemantics: true,
      child: Pressable(
        onTap: onPressed,
        scale: 0.9,
        child: Opacity(
          opacity: onPressed == null ? 0.4 : 1,
          child: SizedBox(
            width: box,
            height: box,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: inset,
                  top: inset - 1,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: ReefyColors.stroke, width: 2),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x55000000),
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      icon,
                      color: ReefyColors.cream,
                      size: size * 0.5,
                    ),
                  ),
                ),
                if (badge != null)
                  Positioned(
                    right: inset - 5,
                    bottom: inset - 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: ReefyColors.sun,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ReefyColors.ink, width: 2),
                      ),
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          color: ReefyColors.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Section heading on a dark page.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: ReefyColors.mist,
          fontSize: 13,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
        ),
      ),
    );
  }
}

/// Small color swatch strip for theme previews.
class SwatchStrip extends StatelessWidget {
  const SwatchStrip({required this.colors, this.size = 44, super.key});

  final List<Color> colors;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: Column(
          children: <Widget>[
            for (final Color color in colors)
              Expanded(child: ColoredBox(color: color)),
          ],
        ),
      ),
    );
  }
}

/// Fades and slides its child in once, after [delay]. Used to stagger the
/// result screen so rewards land one after another instead of all at once.
class Reveal extends StatefulWidget {
  const Reveal({
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 320),
    this.offset = 24,
    this.pop = false,
    super.key,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  /// Vertical slide distance in logical pixels.
  final double offset;

  /// Also scales up from 0.85 with a little overshoot.
  final bool pop;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      widget.delay.inMicroseconds /
          math.max(1, (widget.delay + widget.duration).inMicroseconds),
      1,
      curve: widget.pop ? Curves.easeOutBack : Curves.easeOutCubic,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) {
      return;
    }
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (BuildContext context, Widget? child) {
        final double v = _t.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - v) * widget.offset),
            child: widget.pop
                ? Transform.scale(scale: 0.85 + 0.15 * v, child: child)
                : child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
