import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/combo.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';

/// Balance for one swim. Pure data: no Flutter, no Flame.
///
/// Distances use screen fractions: x is a share of the width, y a share of
/// the height. Sizes use the player's scale: the player starts at 1.
class RoundConfig {
  const RoundConfig({
    this.pointsPerCorrect = 10,
    this.startingLives = 3,
    this.beltSpeed = 0.24,
    this.spawnInterval = 0.95,
    this.combos = defaultComboTable,
    this.difficultySteps = defaultDifficultySteps,
    this.slowMotionFactor = 0.55,
    this.slowMotionSeconds = 6,
    this.openingColors = 3,
    this.perfectRatio = 0.75,
    this.perfectBonus = 5,
    this.wildMultiplier = 2,
    this.dodgePoints = 5,
    this.feverEvery = 15,
    this.feverSeconds = 6,
    this.feverMultiplier = 2,
    this.chameleonSwitchAt = 0.42,
    this.specialChances = defaultSpecialChances,
    this.pace = PaceConfig.fixed,
    this.speedGrowth = 0.005,
    this.gapGrowth = 0.004,
    this.minSpawnInterval = 0.32,
    this.waveChance = 0.35,
    this.unlockFreezeSeconds = 2.2,
    this.noveltyGap = 8,
    this.safeOpeningSeconds = 6,
    this.bigFishChance = 0.22,
    this.bigFishGrowth = 0.0022,
    this.maxBigFishChance = 0.5,
    this.growthPerBite = 0.06,
    this.hungerSeconds = 9,
    this.hungerPerBite = 0.34,
    this.hurtGraceSeconds = 1.4,
    this.playerSpeed = 1.9,
    this.firstSwapDelay = 6,
    this.swapGap = 20,
    this.swapGapShrink = 0.04,
    this.minSwapGap = 10,
    this.swapWarningSeconds = 2.4,
    this.currentSeconds = 3.5,
    this.currentStrength = 0.26,
  }) : assert(pointsPerCorrect >= 0, 'pointsPerCorrect must be >= 0'),
       assert(startingLives > 0, 'startingLives must be positive'),
       assert(beltSpeed > 0, 'beltSpeed must be positive'),
       assert(spawnInterval > 0, 'spawnInterval must be positive'),
       assert(
         slowMotionFactor > 0 && slowMotionFactor <= 1,
         'slowMotionFactor must be in (0, 1]',
       ),
       assert(slowMotionSeconds > 0, 'slowMotionSeconds must be positive'),
       assert(openingColors >= 2, 'openingColors must be >= 2'),
       assert(hungerSeconds > 0, 'hungerSeconds must be positive'),
       assert(swapWarningSeconds > 0, 'swapWarningSeconds must be positive'),
       assert(minSwapGap > 0, 'minSwapGap must be positive');

  final int pointsPerCorrect;
  final int startingLives;

  /// Opening scroll speed, in screen heights per second.
  final double beltSpeed;

  /// Opening gap between spawns, in seconds.
  final double spawnInterval;

  final ComboTable combos;
  final List<DifficultyStep> difficultySteps;
  final PaceConfig pace;

  /// Speed grows by this share per second of difficulty clock, forever.
  final double speedGrowth;

  /// The spawn gap shrinks by this share per second, down to
  /// [minSpawnInterval].
  final double gapGrowth;
  final double minSpawnInterval;

  /// Chance that a spawn is a shoal of several small fish, once unlocked.
  final double waveChance;

  /// How long the reef stops while a brand-new thing is announced.
  final double unlockFreezeSeconds;

  /// Seconds after a novelty before the next one may arrive.
  final double noveltyGap;

  /// Opening seconds with only edible fish, so the first bite is easy.
  final double safeOpeningSeconds;

  /// Share of plain fish that are bigger than you, growing with the clock up
  /// to [maxBigFishChance].
  final double bigFishChance;
  final double bigFishGrowth;
  final double maxBigFishChance;

  /// Share of an eaten fish's size that the player gains.
  final double growthPerBite;

  /// Seconds a full belly lasts. An empty belly costs a life.
  final double hungerSeconds;

  /// Belly refilled by each bite.
  final double hungerPerBite;

  /// Seconds of invulnerability after a hit.
  final double hurtGraceSeconds;

  /// Player swim speed toward the finger, in screen widths per second.
  final double playerSpeed;

  final double slowMotionFactor;
  final double slowMotionSeconds;
  final int openingColors;

  /// A bite of a fish at least this share of your size is a big bite.
  final double perfectRatio;
  final int perfectBonus;
  final int wildMultiplier;
  final int dodgePoints;

  final int feverEvery;
  final double feverSeconds;
  final int feverMultiplier;

  /// Pufferfish puff up when they reach this share of the screen height.
  final double chameleonSwitchAt;

  final Map<ObjectKind, double> specialChances;

  final double firstSwapDelay;
  final double swapGap;
  final double swapGapShrink;
  final double minSwapGap;

  /// Warning before a current starts pushing.
  final double swapWarningSeconds;

  /// How long one current pushes.
  final double currentSeconds;

  /// Current push in screen widths per second.
  final double currentStrength;
}

const Map<ObjectKind, double> defaultSpecialChances = <ObjectKind, double>{
  ObjectKind.wild: 0.05,
  ObjectKind.bomb: 0.12,
  ObjectKind.coin: 0.08,
  ObjectKind.chameleon: 0.08,
};
