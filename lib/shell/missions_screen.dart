import 'package:material_ui/material_ui.dart';

import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_page.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Today's and this week's missions, their progress, and the claim buttons.
class MissionsScreen extends StatelessWidget {
  const MissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final services = ReefyScope.watch(context);
    final PlayerProgress? progress = services?.progress;
    final List<MissionStatus> list = progress?.missions() ?? <MissionStatus>[];
    final List<MissionStatus> weekList =
        progress?.weeklyMissions() ?? <MissionStatus>[];

    Widget card(
      MissionStatus mission,
      int Function(int slot) claim, {
      bool weekly = false,
    }) {
      return ReefyCard(
        border: mission.claimable ? ReefyColors.sun : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  mission.claimed
                      ? Icons.check_circle_rounded
                      : Icons.flag_rounded,
                  color: mission.claimed
                      ? ReefyColors.mint
                      : ReefyColors.sorting[mission.slot * 2 % 5],
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.missionTitle(mission.definition),
                    style: const TextStyle(
                      color: ReefyColors.cream,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const CoinIcon(size: 18),
                const SizedBox(width: 4),
                Text(
                  '${mission.definition.rewardCoins}',
                  style: const TextStyle(
                    color: ReefyColors.cream,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: ProgressBar(
                    value: mission.progress / mission.definition.target,
                    color: mission.complete
                        ? ReefyColors.mint
                        : ReefyColors.sky,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${mission.progress} / ${mission.definition.target}',
                  style: const TextStyle(
                    color: ReefyColors.mist,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            if (mission.claimable) ...<Widget>[
              const SizedBox(height: 12),
              ChunkyButton(
                label: s.claim,
                icon: Icons.redeem_rounded,
                tone: ButtonTone.mint,
                height: 44,
                fontSize: 16,
                onPressed: () {
                  final int coins = claim(mission.slot);
                  if (coins > 0) {
                    services?.analytics.track(
                      AnalyticsEvent(
                        name: AnalyticsEvent.missionClaimed,
                        rewardType: weekly
                            ? 'weekly:${mission.definition.kind.name}'
                            : mission.definition.kind.name,
                      ),
                    );
                    services?.audio.play(AudioCue.reward);
                    services?.haptics.fire(HapticCue.milestone);
                  }
                },
              ),
            ],
          ],
        ),
      );
    }

    return ReefyPage(
      title: s.missions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              s.missionsSubtitle,
              style: const TextStyle(
                color: ReefyColors.mist,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SectionTitle(s.dailyMissions),
          for (final MissionStatus mission in list) ...<Widget>[
            card(mission, (int slot) => progress?.claimMission(slot) ?? 0),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(child: SectionTitle(s.weeklyMissions)),
              if (progress != null)
                Text(
                  s.weekDaysLeft(progress.weekDaysLeft),
                  style: const TextStyle(
                    color: ReefyColors.grape,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
          for (final MissionStatus mission in weekList) ...<Widget>[
            card(
              mission,
              (int slot) => progress?.claimWeeklyMission(slot) ?? 0,
              weekly: true,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
