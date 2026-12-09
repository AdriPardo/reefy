import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round_result.dart';

/// What a daily mission counts.
///
/// "Total" kinds add up across every round of the day. "Best" kinds keep the
/// best single round of the day.
enum MissionKind {
  playRounds,
  sortTotal,
  scoreBest,
  comboBest,
  perfectTotal,
  dodgeTotal,
  sortColorTotal,
  surviveBest,
  coinsTotal,
}

class MissionDefinition {
  const MissionDefinition({
    required this.kind,
    required this.target,
    required this.rewardCoins,
    this.color,
  });

  final MissionKind kind;
  final int target;
  final int rewardCoins;

  /// The color for [MissionKind.sortColorTotal].
  final ObjectColor? color;

  bool get keepsBest =>
      kind == MissionKind.scoreBest ||
      kind == MissionKind.comboBest ||
      kind == MissionKind.surviveBest;

  /// This round's contribution, before it is summed or compared.
  int measure(RoundResult result) {
    return switch (kind) {
      MissionKind.playRounds => 1,
      MissionKind.sortTotal => result.objectsSorted,
      MissionKind.scoreBest => result.score,
      MissionKind.comboBest => result.bestCombo,
      MissionKind.perfectTotal => result.perfectSorts,
      MissionKind.dodgeTotal => result.bombsDodged,
      MissionKind.sortColorTotal =>
        color != null && color!.index < result.sortedByColor.length
            ? result.sortedByColor[color!.index]
            : 0,
      MissionKind.surviveBest => result.durationSeconds.floor(),
      MissionKind.coinsTotal => result.coinsCollected,
    };
  }

  int advance(int progress, RoundResult result) {
    final int value = measure(result);
    final int next = keepsBest
        ? (value > progress ? value : progress)
        : progress + value;
    return next > target ? target : next;
  }
}

/// Pool the daily three are drawn from. Each slot draws from its own tier,
/// so a day always has one easy, one medium, and one harder mission.
const List<List<MissionDefinition>> missionTiers = <List<MissionDefinition>>[
  <MissionDefinition>[
    MissionDefinition(kind: MissionKind.playRounds, target: 3, rewardCoins: 20),
    MissionDefinition(
      kind: MissionKind.sortTotal,
      target: 150,
      rewardCoins: 20,
    ),
    MissionDefinition(
      kind: MissionKind.sortColorTotal,
      target: 40,
      rewardCoins: 20,
      color: ObjectColor.red,
    ),
    MissionDefinition(
      kind: MissionKind.sortColorTotal,
      target: 40,
      rewardCoins: 20,
      color: ObjectColor.blue,
    ),
    MissionDefinition(
      kind: MissionKind.sortColorTotal,
      target: 40,
      rewardCoins: 20,
      color: ObjectColor.yellow,
    ),
  ],
  <MissionDefinition>[
    MissionDefinition(
      kind: MissionKind.scoreBest,
      target: 3000,
      rewardCoins: 30,
    ),
    MissionDefinition(kind: MissionKind.comboBest, target: 30, rewardCoins: 30),
    MissionDefinition(
      kind: MissionKind.perfectTotal,
      target: 40,
      rewardCoins: 30,
    ),
    MissionDefinition(
      kind: MissionKind.surviveBest,
      target: 90,
      rewardCoins: 30,
    ),
    MissionDefinition(kind: MissionKind.playRounds, target: 5, rewardCoins: 30),
  ],
  <MissionDefinition>[
    MissionDefinition(
      kind: MissionKind.scoreBest,
      target: 10000,
      rewardCoins: 45,
    ),
    MissionDefinition(kind: MissionKind.comboBest, target: 60, rewardCoins: 45),
    MissionDefinition(kind: MissionKind.dodgeTotal, target: 8, rewardCoins: 45),
    MissionDefinition(
      kind: MissionKind.surviveBest,
      target: 150,
      rewardCoins: 45,
    ),
    MissionDefinition(
      kind: MissionKind.sortColorTotal,
      target: 40,
      rewardCoins: 45,
      color: ObjectColor.green,
    ),
    MissionDefinition(kind: MissionKind.coinsTotal, target: 4, rewardCoins: 45),
  ],
];

/// Experience for each claimed mission.
const int missionXp = 25;

/// A stable number for a `YYYY-MM-DD` date. Same date, same number, on every
/// device, so the daily missions and the daily run match for everyone.
int dateSeed(String date) {
  var hash = 17;
  for (final int unit in date.codeUnits) {
    hash = (hash * 31 + unit) & 0x3fffffff;
  }
  return hash;
}

/// The three missions of [date].
List<MissionDefinition> missionsFor(String date) {
  final int seed = dateSeed(date);
  return <MissionDefinition>[
    for (var tier = 0; tier < missionTiers.length; tier++)
      missionTiers[tier][(seed ~/ (tier * 7 + 1)) % missionTiers[tier].length],
  ];
}

/// Bigger goals that add up over a week. Each slot draws from its own tier.
const List<List<MissionDefinition>> weeklyMissionTiers =
    <List<MissionDefinition>>[
      <MissionDefinition>[
        MissionDefinition(
          kind: MissionKind.playRounds,
          target: 30,
          rewardCoins: 120,
        ),
        MissionDefinition(
          kind: MissionKind.sortTotal,
          target: 1500,
          rewardCoins: 120,
        ),
        MissionDefinition(
          kind: MissionKind.sortColorTotal,
          target: 300,
          rewardCoins: 120,
          color: ObjectColor.blue,
        ),
        MissionDefinition(
          kind: MissionKind.sortColorTotal,
          target: 300,
          rewardCoins: 120,
          color: ObjectColor.red,
        ),
      ],
      <MissionDefinition>[
        MissionDefinition(
          kind: MissionKind.perfectTotal,
          target: 400,
          rewardCoins: 180,
        ),
        MissionDefinition(
          kind: MissionKind.coinsTotal,
          target: 25,
          rewardCoins: 180,
        ),
        MissionDefinition(
          kind: MissionKind.dodgeTotal,
          target: 40,
          rewardCoins: 180,
        ),
        MissionDefinition(
          kind: MissionKind.sortColorTotal,
          target: 200,
          rewardCoins: 180,
          color: ObjectColor.green,
        ),
      ],
      <MissionDefinition>[
        MissionDefinition(
          kind: MissionKind.scoreBest,
          target: 30000,
          rewardCoins: 250,
        ),
        MissionDefinition(
          kind: MissionKind.comboBest,
          target: 150,
          rewardCoins: 250,
        ),
        MissionDefinition(
          kind: MissionKind.surviveBest,
          target: 300,
          rewardCoins: 250,
        ),
        MissionDefinition(
          kind: MissionKind.sortColorTotal,
          target: 150,
          rewardCoins: 250,
          color: ObjectColor.purple,
        ),
      ],
    ];

/// Experience for each claimed weekly mission.
const int weeklyMissionXp = 80;

/// The Monday, as a local `YYYY-MM-DD`, of the week that contains [date].
String weekStart(String date) {
  final List<String> parts = date.split('-');
  final DateTime day = DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
    12,
  );
  final DateTime monday = DateTime(
    day.year,
    day.month,
    day.day - (day.weekday - DateTime.monday),
    12,
  );
  final String month = monday.month.toString().padLeft(2, '0');
  final String dd = monday.day.toString().padLeft(2, '0');
  return '${monday.year}-$month-$dd';
}

/// The three weekly missions of the week starting on [monday].
List<MissionDefinition> weeklyMissionsFor(String monday) {
  final int seed = dateSeed('week:$monday');
  return <MissionDefinition>[
    for (var tier = 0; tier < weeklyMissionTiers.length; tier++)
      weeklyMissionTiers[tier][(seed ~/ (tier * 5 + 1)) %
          weeklyMissionTiers[tier].length],
  ];
}
