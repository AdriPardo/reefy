import 'package:material_ui/material_ui.dart';

import 'package:reefy/rules/round_snapshot.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// A booster or other small HUD action.
class HudAction {
  const HudAction({
    required this.label,
    required this.icon,
    required this.count,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final int count;
  final VoidCallback? onPressed;
}

/// Pause, score and best, hearts, the combo meter, and boosters.
class PlayHud extends StatelessWidget {
  const PlayHud({
    required this.snapshot,
    required this.bestScore,
    this.onPause,
    this.actions = const <HudAction>[],
    super.key,
  });

  final RoundSnapshot snapshot;
  final int bestScore;
  final VoidCallback? onPause;
  final List<HudAction> actions;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double scoreSize = width < 360 ? 34 : 40;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 2),
      child: Column(
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              RoundIconButton(
                icon: Icons.pause_rounded,
                tooltip: s.pause,
                size: 42,
                onPressed: onPause,
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    _PopNumber(
                      value: snapshot.score,
                      style: TextStyle(
                        color: snapshot.fever
                            ? ReefyColors.sun
                            : ReefyColors.cream,
                        fontSize: scoreSize,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        shadows: const <Shadow>[
                          Shadow(
                            color: Color(0x66000000),
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      s.best(bestScore),
                      style: const TextStyle(
                        color: ReefyColors.mist,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              _Hearts(
                lives: snapshot.lives,
                total: snapshot.startingLives,
                label: s.lives,
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 48,
            child: Row(
              children: <Widget>[
                Expanded(child: _ComboMeter(snapshot: snapshot)),
                for (final HudAction action in actions) ...<Widget>[
                  const SizedBox(width: 2),
                  RoundIconButton(
                    icon: action.icon,
                    tooltip: action.label,
                    size: 38,
                    color: ReefyColors.sky,
                    badge: '${action.count}',
                    onPressed: action.onPressed,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Number that pops a little each time it changes.
class _PopNumber extends StatelessWidget {
  const _PopNumber({required this.value, required this.style});

  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey<int>(value),
      tween: Tween<double>(begin: value == 0 ? 1 : 1.18, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (BuildContext context, double scale, Widget? child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: Text('$value', style: style),
    );
  }
}

class _Hearts extends StatelessWidget {
  const _Hearts({
    required this.lives,
    required this.total,
    required this.label,
  });

  final int lives;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    final int count = total < 1 ? 1 : total;
    return Semantics(
      label: '$label $lives',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < count; i++)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (Widget child, Animation<double> animation) {
                return ScaleTransition(scale: animation, child: child);
              },
              child: Icon(
                i < lives ? Icons.favorite_rounded : Icons.heart_broken_rounded,
                key: ValueKey<bool>(i < lives),
                color: i < lives ? ReefyColors.coral : const Color(0x55FFFFFF),
                size: 28,
              ),
            ),
        ],
      ),
    );
  }
}

class _ComboMeter extends StatelessWidget {
  const _ComboMeter({required this.snapshot});

  final RoundSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final int combo = snapshot.combo;
    final int? next = snapshot.nextMilestone;
    final double fill = next == null ? 1 : (combo / next).clamp(0.0, 1.0);
    final bool hot = snapshot.fever;
    final String status = hot
        ? s.feverOn
        : snapshot.slowMotion
        ? s.slowOn
        : '';
    return AnimatedOpacity(
      opacity: combo > 0 || hot || snapshot.slowMotion ? 1 : 0.35,
      duration: const Duration(milliseconds: 200),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
        decoration: BoxDecoration(
          color: hot ? const Color(0x55FF9F1C) : const Color(0x44000000),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: hot ? ReefyColors.sun : ReefyColors.stroke,
            width: hot ? 2 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 38,
              height: 30,
              decoration: BoxDecoration(
                color: snapshot.multiplier > 1
                    ? ReefyColors.sun
                    : ReefyColors.surfaceHigh,
                borderRadius: BorderRadius.circular(15),
              ),
              alignment: Alignment.center,
              child: Text(
                'x${snapshot.multiplier}',
                style: TextStyle(
                  color: snapshot.multiplier > 1
                      ? ReefyColors.ink
                      : ReefyColors.cream,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        s.combo(combo),
                        style: const TextStyle(
                          color: ReefyColors.cream,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (status.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            status,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ReefyColors.sun,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  ProgressBar(
                    value: fill,
                    color: hot ? ReefyColors.sun : ReefyColors.mint,
                    height: 6,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
