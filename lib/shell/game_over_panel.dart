import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:reefy/progression/achievements.dart';
import 'package:reefy/progression/challenges.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/levels.dart';
import 'package:reefy/progression/missions.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Everything the result screen shows besides the score.
class GameOverDetails {
  const GameOverDetails({
    this.newBest = false,
    this.previousBest = 0,
    this.xpGained = 0,
    this.level = 1,
    this.xpInto = 0,
    this.xpNeed = 1,
    this.levelRewards = const <LevelReward>[],
    this.challengesDone = const <String>[],
    this.missionsDone = const <MissionDefinition>[],
    this.nextChallengeId,
    this.nextChallengeProgress = 0,
    this.title,
    this.weeklyDone = const <MissionDefinition>[],
    this.achievementsReached = const <({String id, int tier})>[],
    this.livesLostLine,
  });

  final List<MissionDefinition> weeklyDone;

  /// One line on why the round ended, or null.
  final String? livesLostLine;

  /// Achievement tiers reached this round, ready to claim.
  final List<({String id, int tier})> achievementsReached;

  final bool newBest;
  final int previousBest;
  final int xpGained;
  final int level;
  final int xpInto;
  final int xpNeed;
  final List<LevelReward> levelRewards;
  final List<String> challengesDone;
  final List<MissionDefinition> missionsDone;
  final String? nextChallengeId;
  final double nextChallengeProgress;

  /// Overrides the default "Round over" title, e.g. for the daily run.
  final String? title;
}

/// Score, best, rewards, progress, and the next action.
class GameOverPanel extends StatelessWidget {
  const GameOverPanel({
    required this.score,
    required this.bestScore,
    required this.coinsEarned,
    required this.onPlayAgain,
    required this.onMenu,
    this.details = const GameOverDetails(),
    this.onContinue,
    this.onDoubleCoins,
    this.onJoinLeague,
    super.key,
  });

  final int score;
  final int bestScore;
  final int coinsEarned;
  final VoidCallback onPlayAgain;
  final VoidCallback onMenu;
  final GameOverDetails details;
  final VoidCallback? onContinue;
  final VoidCallback? onDoubleCoins;

  /// Shows the league invite when set. Opens the leagues.
  final VoidCallback? onJoinLeague;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final double scoreSize = (width * 0.2).clamp(56.0, 88.0);
    final int gap = details.previousBest - score;
    final bool close =
        !details.newBest &&
        details.previousBest > 0 &&
        gap > 0 &&
        gap <= (details.previousBest * 0.25).ceil();

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(opacity: t, child: child);
      },
      child: Material(
        color: const Color(0xF004182C),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _stagger(<Widget>[
                          Text(
                            details.title ?? s.gameOver,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: ReefyColors.mist,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: 0,
                                end: score.toDouble(),
                              ),
                              duration: Duration(
                                milliseconds: score == 0 ? 1 : 900,
                              ),
                              curve: Curves.easeOutCubic,
                              builder:
                                  (
                                    BuildContext context,
                                    double v,
                                    Widget? child,
                                  ) {
                                    return Text(
                                      '${v.round()}',
                                      style: TextStyle(
                                        color: details.newBest
                                            ? ReefyColors.sun
                                            : ReefyColors.cream,
                                        fontSize: scoreSize,
                                        fontWeight: FontWeight.w900,
                                        height: 1.05,
                                        shadows: const <Shadow>[
                                          Shadow(
                                            color: Color(0x88000000),
                                            offset: Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (details.newBest)
                            const _NewBestBadge()
                          else if (close)
                            Text(
                              s.toBest(gap),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: ReefyColors.sun,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            )
                          else
                            Text(
                              s.best(bestScore),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: ReefyColors.mist,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          if (details.livesLostLine != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                details.livesLostLine!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: ReefyColors.mist,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (onJoinLeague != null) ...<Widget>[
                            const SizedBox(height: 16),
                            _LeagueInvite(score: score, onJoin: onJoinLeague!),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _Chip(
                                  leading: const CoinIcon(size: 24),
                                  label: s.coinsEarned,
                                  value: '+$coinsEarned',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _Chip(
                                  leading: const Icon(
                                    Icons.star_rounded,
                                    color: ReefyColors.grape,
                                    size: 26,
                                  ),
                                  label: s.xpEarned,
                                  value: '+${details.xpGained}',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ReefyCard(
                            padding: const EdgeInsets.all(12),
                            child: LevelBar(
                              level: details.level,
                              into: details.xpInto,
                              need: details.xpNeed,
                              label: s.xpLabel(details.xpInto, details.xpNeed),
                            ),
                          ),
                          for (final LevelReward reward in details.levelRewards)
                            _Banner(
                              icon: Icons.military_tech_rounded,
                              color: ReefyColors.grape,
                              title: s.levelUp(reward.level),
                              body: <String>[
                                '+${reward.coins}',
                                if (reward.secondChance + reward.slowMotion > 0)
                                  s.boostersAdded,
                                for (final String id in reward.cosmetics)
                                  '${s.unlockedLook}: ${cosmeticById(id) == null ? id : s.cosmeticName(cosmeticById(id)!)}',
                              ].join(' · '),
                            ),
                          for (final String id in details.challengesDone)
                            if (challengeById(id) != null)
                              _Banner(
                                icon: Icons.emoji_events_rounded,
                                color: ReefyColors.sun,
                                title: s.challengeDone,
                                body:
                                    '${s.challengeTitle(challengeById(id)!)} · +${challengeById(id)!.rewardCoins}',
                              ),
                          for (final MissionDefinition mission
                              in details.missionsDone)
                            _Banner(
                              icon: Icons.checklist_rounded,
                              color: ReefyColors.mint,
                              title: s.missionDone,
                              body: s.missionTitle(mission),
                            ),
                          for (final MissionDefinition mission
                              in details.weeklyDone)
                            _Banner(
                              icon: Icons.date_range_rounded,
                              color: ReefyColors.grape,
                              title: s.weeklyDone,
                              body: s.missionTitle(mission),
                            ),
                          for (final ({String id, int tier}) reached
                              in details.achievementsReached)
                            if (achievementById(reached.id) != null)
                              _Banner(
                                icon: Icons.workspace_premium_rounded,
                                color: ReefyColors.gold,
                                title: s.achievementReady,
                                body:
                                    '${s.achievementName(achievementById(reached.id)!)} ${tierNumeral(reached.tier)}',
                              ),
                          if (details.nextChallengeId != null &&
                              challengeById(details.nextChallengeId!) !=
                                  null) ...<Widget>[
                            const SizedBox(height: 12),
                            ReefyCard(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    s.nextChallenge,
                                    style: const TextStyle(
                                      color: ReefyColors.mist,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    s.challengeTitle(
                                      challengeById(details.nextChallengeId!)!,
                                    ),
                                    style: const TextStyle(
                                      color: ReefyColors.cream,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  ProgressBar(
                                    value: details.nextChallengeProgress,
                                    color: ReefyColors.sun,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ]),
                      ),
                    ),
                  ),
                  Reveal(
                    delay: const Duration(milliseconds: 250),
                    offset: 40,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (onContinue != null) ...<Widget>[
                            ReefySecondaryButton(
                              label: s.continueLabel,
                              onPressed: onContinue!,
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (onDoubleCoins != null) ...<Widget>[
                            ReefySecondaryButton(
                              label: s.doubleCoins,
                              icon: Icons.smart_display_rounded,
                              onPressed: onDoubleCoins!,
                            ),
                            const SizedBox(height: 10),
                          ],
                          ReefyPrimaryButton(
                            label: s.playAgain,
                            icon: Icons.replay_rounded,
                            onPressed: onPlayAgain,
                          ),
                          const SizedBox(height: 10),
                          ReefySecondaryButton(
                            label: s.menu,
                            icon: Icons.home_rounded,
                            onPressed: onMenu,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Lands the result lines one after another, quickly enough that a
  /// player tapping "Play again" right away is never kept waiting.
  static List<Widget> _stagger(List<Widget> children) {
    return <Widget>[
      for (var i = 0; i < children.length; i++)
        Reveal(
          delay: Duration(milliseconds: math.min(i, 10) * 70),
          child: children[i],
        ),
    ];
  }
}

class _NewBestBadge extends StatelessWidget {
  const _NewBestBadge();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: Curves.elasticOut,
        builder: (BuildContext context, double t, Widget? child) {
          return Transform.scale(scale: t, child: child);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[ReefyColors.sun, ReefyColors.sunDeep],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x88FF9F1C), blurRadius: 18),
            ],
          ),
          child: Text(
            Strings.of(context).newBest,
            style: const TextStyle(
              color: ReefyColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.leading,
    required this.label,
    required this.value,
  });

  final Widget leading;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ReefyCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          leading,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: ReefyColors.mist,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: ReefyColors.cream,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ReefyCard(
        padding: const EdgeInsets.all(12),
        border: color,
        child: Row(
          children: <Widget>[
            Icon(icon, color: color, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      color: color,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    body,
                    style: const TextStyle(
                      color: ReefyColors.cream,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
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

/// Points a new player at the weekly league, right where their score is.
class _LeagueInvite extends StatelessWidget {
  const _LeagueInvite({required this.score, required this.onJoin});

  final int score;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    return ReefyCard(
      padding: const EdgeInsets.all(14),
      color: const Color(0xFF1E2A5E),
      border: ReefyColors.sky,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.leaderboard_rounded,
                color: ReefyColors.sky,
                size: 30,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.leagueInviteTitle,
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
            s.leagueInviteBody(score),
            style: const TextStyle(
              color: ReefyColors.mist,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          ChunkyButton(
            label: s.leagueInviteCta,
            icon: Icons.emoji_events_rounded,
            tone: ButtonTone.sky,
            height: 48,
            fontSize: 17,
            onPressed: onJoin,
          ),
        ],
      ),
    );
  }
}
