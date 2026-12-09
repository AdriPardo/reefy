import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/player_save.dart';

/// A lifetime number an achievement reads.
///
/// Counter stats live in [PlayerSave.stats] under their [name]. The others
/// are read from fields the save already keeps.
enum LifetimeStat {
  sorted,
  perfects,
  fevers,
  bombsDodged,
  rounds,
  missions,
  dailyRuns,
  bestStreak,
  looksOwned,
  bestScore,
  bestCombo,
  coinsEarned,
}

/// Reads [stat] from [save].
int statValue(PlayerSave save, LifetimeStat stat) {
  return switch (stat) {
    LifetimeStat.rounds => save.totalGames,
    LifetimeStat.bestScore => save.bestScore,
    LifetimeStat.bestCombo => save.bestCombo,
    LifetimeStat.looksOwned => _looksOwned(save),
    LifetimeStat.bestStreak =>
      (save.stats[stat.name] ?? 0) > save.dailyStreak
          ? save.stats[stat.name]!
          : save.dailyStreak,
    _ => save.stats[stat.name] ?? 0,
  };
}

int _looksOwned(PlayerSave save) {
  var count = 0;
  for (final String id in save.unlockedCosmetics) {
    final Cosmetic? cosmetic = cosmeticById(id);
    if (cosmetic != null && cosmetic.slot != CosmeticSlot.title) {
      count += 1;
    }
  }
  return count;
}

/// An achievement with five tiers (I to V). Each tier pays coins once.
class AchievementDefinition {
  const AchievementDefinition({
    required this.id,
    required this.stat,
    required this.targets,
    this.rewards = defaultTierRewards,
  });

  final String id;
  final LifetimeStat stat;

  /// Ascending goal for each tier.
  final List<int> targets;
  final List<int> rewards;

  int get tierCount => targets.length;

  /// Tiers [value] has reached, from 0 to [tierCount].
  int tierFor(int value) {
    var tier = 0;
    while (tier < targets.length && value >= targets[tier]) {
      tier += 1;
    }
    return tier;
  }

  /// Coins tier [tier] (1-based) pays.
  int rewardFor(int tier) => rewards[(tier - 1).clamp(0, rewards.length - 1)];

  /// Title look granted at [tier] (1-based), or null.
  String? titleAt(int tier) {
    for (final Cosmetic cosmetic in cosmeticCatalog) {
      if (cosmetic.achievementId == id && cosmetic.achievementTier == tier) {
        return cosmetic.id;
      }
    }
    return null;
  }
}

const List<int> defaultTierRewards = <int>[50, 100, 200, 400, 800];

/// Long-term goals. Tier V is meant to take months of dedicated play.
const List<AchievementDefinition> achievementCatalog = <AchievementDefinition>[
  AchievementDefinition(
    id: 'sorted',
    stat: LifetimeStat.sorted,
    targets: <int>[1000, 5000, 20000, 60000, 150000],
  ),
  AchievementDefinition(
    id: 'perfects',
    stat: LifetimeStat.perfects,
    targets: <int>[250, 1500, 6000, 20000, 50000],
  ),
  AchievementDefinition(
    id: 'fevers',
    stat: LifetimeStat.fevers,
    targets: <int>[25, 150, 500, 1500, 4000],
  ),
  AchievementDefinition(
    id: 'bombs',
    stat: LifetimeStat.bombsDodged,
    targets: <int>[50, 300, 1000, 3000, 8000],
  ),
  AchievementDefinition(
    id: 'rounds',
    stat: LifetimeStat.rounds,
    targets: <int>[25, 150, 500, 1500, 4000],
  ),
  AchievementDefinition(
    id: 'missions',
    stat: LifetimeStat.missions,
    targets: <int>[10, 50, 150, 400, 1000],
  ),
  AchievementDefinition(
    id: 'daily_runs',
    stat: LifetimeStat.dailyRuns,
    targets: <int>[7, 30, 90, 180, 365],
  ),
  AchievementDefinition(
    id: 'streak',
    stat: LifetimeStat.bestStreak,
    targets: <int>[7, 14, 30, 60, 120],
  ),
  AchievementDefinition(
    id: 'looks',
    stat: LifetimeStat.looksOwned,
    targets: <int>[8, 14, 20, 26, 33],
  ),
  AchievementDefinition(
    id: 'score',
    stat: LifetimeStat.bestScore,
    targets: <int>[5000, 15000, 40000, 80000, 150000],
  ),
  AchievementDefinition(
    id: 'combo',
    stat: LifetimeStat.bestCombo,
    targets: <int>[30, 75, 150, 300, 500],
  ),
  AchievementDefinition(
    id: 'coins',
    stat: LifetimeStat.coinsEarned,
    targets: <int>[1000, 5000, 15000, 40000, 100000],
  ),
];

AchievementDefinition? achievementById(String id) {
  for (final AchievementDefinition a in achievementCatalog) {
    if (a.id == id) {
      return a;
    }
  }
  return null;
}

/// One achievement with the player's value and tiers.
class AchievementStatus {
  const AchievementStatus({
    required this.definition,
    required this.value,
    required this.reached,
    required this.claimed,
  });

  final AchievementDefinition definition;
  final int value;

  /// Tiers the value has reached.
  final int reached;

  /// Tiers already paid out.
  final int claimed;

  bool get claimable => reached > claimed;

  bool get maxed => claimed >= definition.tierCount;

  /// Goal of the next tier to claim or reach, or the last goal when maxed.
  int get nextTarget =>
      definition.targets[claimed.clamp(0, definition.tierCount - 1)];
}

AchievementStatus achievementStatus(
  PlayerSave save,
  AchievementDefinition definition,
) {
  final int value = statValue(save, definition.stat);
  return AchievementStatus(
    definition: definition,
    value: value,
    reached: definition.tierFor(value),
    claimed: (save.achievementTiers[definition.id] ?? 0).clamp(
      0,
      definition.tierCount,
    ),
  );
}

List<AchievementStatus> achievementStatuses(PlayerSave save) {
  return <AchievementStatus>[
    for (final AchievementDefinition a in achievementCatalog)
      achievementStatus(save, a),
  ];
}

/// What claiming one achievement tier granted.
class AchievementClaim {
  const AchievementClaim({
    required this.save,
    required this.tier,
    required this.coins,
    this.titleId,
  });

  final PlayerSave save;
  final int tier;
  final int coins;
  final String? titleId;

  bool get granted => tier > 0;
}

/// Pays the next unclaimed tier of [id], if reached. Tiers are claimed one at
/// a time so each one gets its moment.
AchievementClaim claimAchievementTier(PlayerSave save, String id) {
  final AchievementDefinition? definition = achievementById(id);
  if (definition == null) {
    return AchievementClaim(save: save, tier: 0, coins: 0);
  }
  final AchievementStatus status = achievementStatus(save, definition);
  if (!status.claimable) {
    return AchievementClaim(save: save, tier: 0, coins: 0);
  }
  final int tier = status.claimed + 1;
  final int coins = definition.rewardFor(tier);
  final String? title = definition.titleAt(tier);
  final PlayerSave next = save.copyWith(
    coins: save.coins + coins,
    achievementTiers: <String, int>{...save.achievementTiers, id: tier},
    unlockedCosmetics: title == null || save.owns(title)
        ? null
        : <String>[...save.unlockedCosmetics, title],
  );
  return AchievementClaim(save: next, tier: tier, coins: coins, titleId: title);
}

/// Roman numeral for a tier from 1 to 5.
String tierNumeral(int tier) {
  const List<String> numerals = <String>['I', 'II', 'III', 'IV', 'V'];
  if (tier < 1) {
    return '';
  }
  return numerals[(tier - 1).clamp(0, numerals.length - 1)];
}
