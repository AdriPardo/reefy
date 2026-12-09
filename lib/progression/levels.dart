import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/rules/round_result.dart';

/// Player level from lifetime experience.
///
/// Level 1 starts at 0 XP. Reaching level `n + 1` from level `n` costs
/// `base + step * (n - 1)` XP, so early levels come fast and later ones
/// take a few more rounds.
class LevelCurve {
  const LevelCurve({this.base = 60, this.step = 30});

  final int base;
  final int step;

  int costOf(int level) => base + step * (level - 1);

  int levelFor(int xp) {
    var level = 1;
    var remaining = xp < 0 ? 0 : xp;
    while (remaining >= costOf(level)) {
      remaining -= costOf(level);
      level += 1;
      if (level > 999) {
        break;
      }
    }
    return level;
  }

  /// XP already earned inside the current level.
  int xpIntoLevel(int xp) {
    var level = 1;
    var remaining = xp < 0 ? 0 : xp;
    while (remaining >= costOf(level) && level < 999) {
      remaining -= costOf(level);
      level += 1;
    }
    return remaining;
  }

  /// XP the current level needs in total.
  int xpForNext(int xp) => costOf(levelFor(xp));

  /// Experience for one finished round.
  int xpForRound(RoundResult result) {
    final int fromScore = result.score ~/ 40;
    final int fromSorts = result.objectsSorted ~/ 2;
    return 10 + fromScore + fromSorts;
  }
}

const LevelCurve defaultLevelCurve = LevelCurve();

/// What reaching [level] grants.
class LevelReward {
  const LevelReward({
    required this.level,
    required this.coins,
    this.secondChance = 0,
    this.slowMotion = 0,
    this.cosmetics = const <String>[],
  });

  final int level;
  final int coins;
  final int secondChance;
  final int slowMotion;
  final List<String> cosmetics;
}

LevelReward rewardForLevel(int level) {
  return LevelReward(
    level: level,
    coins: 20 + level * 5,
    secondChance: level % 4 == 0 ? 1 : 0,
    slowMotion: level % 2 == 0 ? 1 : 0,
    cosmetics: <String>[
      for (final Cosmetic cosmetic in cosmeticCatalog)
        if (cosmetic.unlockLevel == level) cosmetic.id,
    ],
  );
}

/// The next level, at or above [after], that unlocks a cosmetic, or null.
int? nextCosmeticLevel(int after) {
  int? best;
  for (final Cosmetic cosmetic in cosmeticCatalog) {
    final int? level = cosmetic.unlockLevel;
    if (level != null && level > after && (best == null || level < best)) {
      best = level;
    }
  }
  return best;
}
