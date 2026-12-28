import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:reefy/core/route_names.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/gameplay_screen.dart';
import 'package:reefy/shell/permission_copy.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Logo, level, coins, daily streak, missions, daily run, and Play.
class MainMenuScreen extends StatelessWidget {
  const MainMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double logoSize = (width * 0.15).clamp(46.0, 76.0);
    final double horizontal = width < 360 ? 14.0 : 20.0;
    final ReefyServices? services = ReefyScope.watch(context);
    final PlayerProgress? progress = services?.progress;

    return Scaffold(
      backgroundColor: ReefyColors.inkDeep,
      body: NightBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 10, horizontal, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (progress != null)
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: LevelBar(
                              level: progress.level,
                              into: progress.xpIntoLevel,
                              need: progress.xpForNext,
                              label:
                                  '${s.cosmeticName(progress.title)} · '
                                  '${s.xpLabel(progress.xpIntoLevel, progress.xpForNext)}',
                            ),
                          ),
                          const SizedBox(width: 12),
                          CoinPill(coins: progress.save.coins),
                          const SizedBox(width: 4),
                          RoundIconButton(
                            icon: Icons.settings_rounded,
                            tooltip: s.settings,
                            size: 40,
                            onPressed: () =>
                                Navigator.of(context)
                                    .pushNamed(RouteNames.settings),
                          ),
                        ],
                      ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const SizedBox(height: 18),
                            Center(child: ReefyLogo(size: logoSize)),
                            const SizedBox(height: 12),
                            Text(
                              s.tagline,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: ReefyColors.mist,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (progress != null && progress.save.bestScore > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  s.best(progress.save.bestScore),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: ReefyColors.sun,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 18),
                            if (services != null)
                              _LaterPermission(
                                // A fresh check after every round and answer.
                                key: ValueKey<String>(
                                  '${progress!.save.totalGames}/'
                                  '${progress.save.seenTips.length}',
                                ),
                                services: services,
                              ),
                            if (services != null) ...<Widget>[
                              _DailyCard(services: services),
                              const SizedBox(height: 12),
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Expanded(
                                      child: _MissionsTile(progress: progress!),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DailyRunTile(progress: progress),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _NavTile(
                            label: s.achievements,
                            icon: Icons.emoji_events_rounded,
                            color: ReefyColors.sun,
                            badge: progress?.claimableAchievements ?? 0,
                            route: RouteNames.challenges,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _NavTile(
                            label: s.shop,
                            icon: Icons.storefront_rounded,
                            color: ReefyColors.mint,
                            route: RouteNames.shop,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _NavTile(
                            label: s.collection,
                            icon: Icons.palette_rounded,
                            color: ReefyColors.grape,
                            route: RouteNames.collection,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _NavTile(
                            label: s.leaguesShort,
                            semanticsLabel: s.rankings,
                            icon: Icons.leaderboard_rounded,
                            color: ReefyColors.sky,
                            route: RouteNames.rankings,
                            invite:
                                services != null &&
                                services.leagueInvitePending &&
                                (progress?.save.totalGames ?? 0) > 0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Pulse(
                      child: ReefyPrimaryButton(
                        label: s.play,
                        icon: Icons.play_arrow_rounded,
                        onPressed: () {
                          Navigator.of(context).pushNamed(RouteNames.gameplay);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A permission question the player put off with "Not now", asked again
/// at a good moment (see [PermissionFlow.laterQuestion]). Nothing shows
/// when there is nothing to ask.
class _LaterPermission extends StatefulWidget {
  const _LaterPermission({required this.services, super.key});

  final ReefyServices services;

  @override
  State<_LaterPermission> createState() => _LaterPermissionState();
}

class _LaterPermissionState extends State<_LaterPermission> {
  PermissionStep? _step;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final ReefyServices services = widget.services;
    services.permissions
        .laterQuestion(playedThisSession: !services.adSession.coldStart)
        .then((PermissionStep? step) {
          if (mounted && step != null) {
            setState(() => _step = step);
          }
        });
  }

  Future<void> _answer(bool accepted) async {
    final PermissionStep? step = _step;
    if (step == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    await widget.services.permissions.answer(step, accepted: accepted);
    if (mounted) {
      setState(() {
        _step = null;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final PermissionStep? step = _step;
    if (step == null) {
      return const SizedBox.shrink();
    }
    final Strings s = Strings.of(context);
    final PermissionCopy copy = PermissionCopy.of(s, step.kind);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Reveal(
        child: ReefyCard(
          border: copy.tint.withValues(alpha: 0.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(copy.icon, color: copy.tint),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      copy.title,
                      style: const TextStyle(
                        color: ReefyColors.cream,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                copy.body,
                style: const TextStyle(
                  color: ReefyColors.mist,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: ChunkyButton(
                      label: s.notNow,
                      tone: ButtonTone.night,
                      height: 44,
                      fontSize: 15,
                      onPressed: _busy ? null : () => _answer(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChunkyButton(
                      label: copy.yes,
                      tone: ButtonTone.mint,
                      height: 44,
                      fontSize: 15,
                      onPressed: _busy ? null : () => _answer(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gentle breathing scale for the main action.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});

  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncAmbientMotion(_controller, context, reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = Curves.easeInOut.transform(_controller.value);
        return Transform.scale(scale: 1 + 0.03 * t, child: child);
      },
      child: widget.child,
    );
  }
}

class _DailyCard extends StatelessWidget {
  const _DailyCard({required this.services});

  final ReefyServices services;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final PlayerProgress progress = services.progress;
    final bool available = progress.dailyAvailable();
    final int today = progress.dailyDayIndex();
    final List<int> coins = progress.daily.coins;
    final int streak = available
        ? progress.daily.streakAfterClaim(progress.save, progress.clock.now()) -
              1
        : progress.save.dailyStreak;

    return ReefyCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      border: available ? ReefyColors.sun : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.local_fire_department_rounded,
                color: ReefyColors.sunDeep,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.dailyReward,
                  style: const TextStyle(
                    color: ReefyColors.cream,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (streak > 0)
                Text(
                  s.streak(streak),
                  style: const TextStyle(
                    color: ReefyColors.sun,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (var i = 0; i < coins.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: _DayCell(
                    label: s.day(i + 1),
                    coins: coins[i],
                    done: available ? i < today : i <= today,
                    current: i == today,
                    big: i == coins.length - 1,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (available)
            ChunkyButton(
              label: '${s.claim}  +${coins[today]}',
              icon: Icons.redeem_rounded,
              tone: ButtonTone.mint,
              height: 46,
              fontSize: 17,
              onPressed: () {
                final int gained = progress.claimDaily();
                if (gained <= 0) {
                  return;
                }
                services.audio.play(AudioCue.reward);
                services.haptics.fire(HapticCue.milestone);
                services.analytics.track(
                  const AnalyticsEvent(
                    name: AnalyticsEvent.rewardClaimed,
                    rewardType: 'daily',
                  ),
                );
              },
            )
          else
            Text(
              '${s.dailyClaimed}. ${s.comeBackTomorrow}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ReefyColors.mist,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.label,
    required this.coins,
    required this.done,
    required this.current,
    required this.big,
  });

  final String label;
  final int coins;
  final bool done;
  final bool current;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final Color fill = done
        ? ReefyColors.mintDeep
        : current
        ? ReefyColors.sunDeep
        : ReefyColors.surfaceHigh;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: current ? ReefyColors.cream : ReefyColors.stroke,
          width: current ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            child: Text(
              label,
              style: const TextStyle(
                color: ReefyColors.cream,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 3),
          if (done)
            const Icon(Icons.check_rounded, color: ReefyColors.cream, size: 18)
          else if (big)
            const Icon(
              Icons.card_giftcard_rounded,
              color: ReefyColors.grape,
              size: 18,
            )
          else
            const SizedBox(
              height: 18,
              child: Center(child: CoinIcon(size: 16)),
            ),
          const SizedBox(height: 2),
          FittedBox(
            child: Text(
              '$coins',
              style: const TextStyle(
                color: ReefyColors.cream,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionsTile extends StatelessWidget {
  const _MissionsTile({required this.progress});

  final PlayerProgress progress;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final List<MissionStatus> list = progress.missions();
    final int done = list.where((MissionStatus m) => m.complete).length;
    final int ready = progress.claimableMissions;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: <Widget>[
        ReefyCard(
          padding: const EdgeInsets.all(12),
          onTap: () => Navigator.of(context).pushNamed(RouteNames.missions),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.checklist_rounded, color: ReefyColors.mint),
              const SizedBox(height: 6),
              Text(
                s.missions,
                style: const TextStyle(
                  color: ReefyColors.cream,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                ready > 0
                    ? s.missionsReady(ready)
                    : s.missionsLeft(done, list.length),
                maxLines: 2,
                style: TextStyle(
                  color: ready > 0 ? ReefyColors.sun : ReefyColors.mist,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              const SizedBox(height: 8),
              ProgressBar(value: done / math.max(1, list.length), height: 7),
            ],
          ),
        ),
        if (ready > 0)
          Positioned(right: -4, top: -6, child: CountBadge(count: ready)),
      ],
    );
  }
}

class _DailyRunTile extends StatelessWidget {
  const _DailyRunTile({required this.progress});

  final PlayerProgress progress;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    return ReefyCard(
      padding: const EdgeInsets.all(12),
      onTap: () => Navigator.of(context).pushNamed(
        RouteNames.gameplay,
        arguments: const GameplayArgs(mode: GameMode.daily),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.today_rounded, color: ReefyColors.sky),
          const SizedBox(height: 6),
          Text(
            s.dailyRun,
            style: const TextStyle(
              color: ReefyColors.cream,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            progress.dailyRunPlayed
                ? s.dailyRunBest(progress.dailyRunBest)
                : s.dailyRunHint,
            maxLines: 2,
            style: const TextStyle(
              color: ReefyColors.mist,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              const Icon(
                Icons.play_circle_fill_rounded,
                color: ReefyColors.sky,
                size: 22,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  s.letsGo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ReefyColors.sky,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One of the four square shortcuts above Play: icon over a short label,
/// with a red count when something is ready to claim.
class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.route,
    this.badge = 0,
    this.semanticsLabel,
    this.invite = false,
  });

  final String label;
  final String? semanticsLabel;
  final IconData icon;
  final Color color;
  final String route;
  final int badge;

  /// Glows and wears a "new" tag until the player looks inside.
  final bool invite;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      child: Pressable(
        onTap: () => Navigator.of(context).pushNamed(route),
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.passthrough,
          children: <Widget>[
            Container(
              height: 66,
              decoration: BoxDecoration(
                color: ReefyColors.surfaceHigh,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: invite ? color : ReefyColors.stroke,
                  width: invite ? 2.5 : 1.5,
                ),
                boxShadow: <BoxShadow>[
                  const BoxShadow(
                    color: Color(0xFF0E3F5E),
                    offset: Offset(0, 4),
                  ),
                  if (invite)
                    BoxShadow(
                      color: color.withValues(alpha: 0.45),
                      blurRadius: 14,
                    ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, color: color, size: 26),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        color: ReefyColors.cream,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (badge > 0)
              Positioned(right: -4, top: -6, child: CountBadge(count: badge))
            else if (invite)
              const Positioned(right: -6, top: -8, child: _NewTag()),
          ],
        ),
      ),
    );
  }
}

/// Small sunny tag on a menu tile the player has not opened yet.
class _NewTag extends StatelessWidget {
  const _NewTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: ReefyColors.sun,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ReefyColors.ink, width: 2),
      ),
      child: Text(
        Strings.of(context).newTag,
        style: const TextStyle(
          color: ReefyColors.ink,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
