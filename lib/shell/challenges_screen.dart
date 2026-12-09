import 'package:material_ui/material_ui.dart';

import 'package:reefy/progression/achievements.dart';
import 'package:reefy/progression/challenges.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_page.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Lifetime achievements (tiered) and one-round challenges, in two tabs.
class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final int ready =
        ReefyScope.watch(context)?.progress.claimableAchievements ?? 0;
    return ReefyPage(
      title: s.achievements,
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: <Widget>[
            TabBar(
              tabs: <Widget>[
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          s.achievements,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (ready > 0) ...<Widget>[
                        const SizedBox(width: 6),
                        CountBadge(count: ready),
                      ],
                    ],
                  ),
                ),
                Tab(text: s.roundChallenges),
              ],
            ),
            const Expanded(
              child: TabBarView(
                children: <Widget>[_AchievementsTab(), _ChallengesTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AchievementsTab extends StatelessWidget {
  const _AchievementsTab();

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final services = ReefyScope.watch(context);
    final PlayerSave save =
        services?.progress.save ?? const PlayerSave.initial();
    final List<AchievementStatus> list = achievementStatuses(save);
    list.sort((AchievementStatus a, AchievementStatus b) {
      if (a.claimable != b.claimable) {
        return a.claimable ? -1 : 1;
      }
      if (a.maxed != b.maxed) {
        return a.maxed ? 1 : -1;
      }
      return 0;
    });
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text(
            s.achievementsSubtitle,
            style: const TextStyle(
              color: ReefyColors.mist,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (final AchievementStatus a in list) ...<Widget>[
          _AchievementCard(status: a),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({required this.status});

  final AchievementStatus status;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final services = ReefyScope.maybeOf(context);
    final AchievementDefinition def = status.definition;
    final int shownTier = status.claimed;
    final int nextTier = (status.claimed + 1).clamp(1, def.tierCount);
    final String? nextTitle = status.maxed ? null : def.titleAt(nextTier);
    return ReefyCard(
      padding: const EdgeInsets.all(12),
      border: status.claimable ? ReefyColors.sun : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                status.maxed
                    ? Icons.workspace_premium_rounded
                    : Icons.emoji_events_rounded,
                color: status.maxed ? ReefyColors.gold : ReefyColors.sun,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  shownTier == 0
                      ? s.achievementName(def)
                      : '${s.achievementName(def)} ${tierNumeral(shownTier)}',
                  style: const TextStyle(
                    color: ReefyColors.cream,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              for (var t = 1; t <= def.tierCount; t++)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Icon(
                    t <= status.claimed
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 16,
                    color: t <= status.claimed
                        ? ReefyColors.sun
                        : t <= status.reached
                        ? ReefyColors.mint
                        : ReefyColors.mist,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            status.maxed
                ? s.maxed
                : '${s.achievementGoal(def, status.nextTarget)} · '
                      '${tierNumeral(nextTier)}',
            style: const TextStyle(
              color: ReefyColors.mist,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (nextTitle != null && cosmeticById(nextTitle) != null)
            Text(
              '${cosmeticById(nextTitle)!.slot == CosmeticSlot.title ? s.newTitle : s.exclusiveReward}: '
              '${s.cosmeticName(cosmeticById(nextTitle)!)}',
              style: const TextStyle(
                color: ReefyColors.grape,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          if (!status.maxed) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: ProgressBar(
                    value: (status.value / status.nextTarget).clamp(0.0, 1.0),
                    color: status.claimable
                        ? ReefyColors.mint
                        : ReefyColors.sky,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${status.value.clamp(0, status.nextTarget)} / ${status.nextTarget}',
                  style: const TextStyle(
                    color: ReefyColors.mist,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
          if (status.claimable) ...<Widget>[
            const SizedBox(height: 10),
            ChunkyButton(
              label: '${s.claim} +${def.rewardFor(nextTier)}',
              icon: Icons.redeem_rounded,
              tone: ButtonTone.mint,
              height: 44,
              fontSize: 16,
              onPressed: services == null
                  ? null
                  : () {
                      final AchievementClaim claim = services.progress
                          .claimAchievement(def.id);
                      if (claim.granted) {
                        services.audio.play(AudioCue.reward);
                        services.haptics.fire(HapticCue.milestone);
                      }
                    },
            ),
          ],
        ],
      ),
    );
  }
}

class _ChallengesTab extends StatelessWidget {
  const _ChallengesTab();

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final completed =
        ReefyScope.watch(context)?.progress.save.completedChallenges ??
        const <String>[];
    // Ids of retired, easier challenges do not count.
    final Set<String> done = <String>{
      for (final String id in completed)
        if (challengeById(id) != null) id,
    };

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: <Widget>[
              Text(
                '${done.length} / ${challengeCatalog.length}',
                style: const TextStyle(
                  color: ReefyColors.sun,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ProgressBar(
                  value: done.length / challengeCatalog.length,
                  color: ReefyColors.sun,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: challengeCatalog.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: 8),
            itemBuilder: (BuildContext context, int index) {
              final ChallengeDefinition challenge = challengeCatalog[index];
              final bool complete = done.contains(challenge.id);
              return ReefyCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                color: complete
                    ? const Color(0xFF1D3B45)
                    : ReefyColors.surface,
                border: complete ? ReefyColors.mint : null,
                child: Row(
                  children: <Widget>[
                    Icon(
                      complete
                          ? Icons.check_circle_rounded
                          : Icons.emoji_events_outlined,
                      color: complete ? ReefyColors.mint : ReefyColors.sun,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.challengeTitle(challenge),
                        style: const TextStyle(
                          color: ReefyColors.cream,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (complete)
                      Text(
                        s.done,
                        style: const TextStyle(
                          color: ReefyColors.mint,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const CoinIcon(size: 18),
                          const SizedBox(width: 4),
                          Text(
                            '${challenge.rewardCoins}',
                            style: const TextStyle(
                              color: ReefyColors.cream,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
