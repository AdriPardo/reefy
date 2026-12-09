import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/combo.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';

/// Balance for one endless round.
///
/// Positions along the belt are measured in belt lengths: 0 is the spawn end
/// and [beltLength] is the classification end. [beltSpeed] and [spawnInterval]
/// are the opening values. [difficultySteps] replaces them, and adds colors,
/// a second belt, and special objects, as playing time advances.
///
/// A correct sort scores [pointsPerCorrect] times the combo multiplier.
class RoundConfig {
  const RoundConfig({
    this.pointsPerCorrect = 10,
    this.startingLives = 3,
    this.beltLength = 1,
    this.beltSpeed = 0.28,
    this.spawnInterval = 1.4,
    this.combos = defaultComboTable,
    this.difficultySteps = defaultDifficultySteps,
    this.slowMotionFactor = 0.55,
    this.slowMotionSeconds = 6,
    this.openingColors = 3,
    this.openingLanes = 1,
    this.laneSpeedFactors = const <double>[1, 1.25, 1.1, 1.35],
    this.perfectFrom = 0.68,
    this.perfectBonus = 5,
    this.wildMultiplier = 2,
    this.dodgePoints = 5,
    this.feverEvery = 15,
    this.feverSeconds = 6,
    this.feverMultiplier = 2,
    this.chameleonSwitchAt = 0.45,
    this.specialChances = defaultSpecialChances,
    this.pace = PaceConfig.fixed,
    this.speedGrowth = 0.005,
    this.gapGrowth = 0.004,
    this.minSpawnInterval = 0.4,
    this.waveChance = 0.4,
    this.unlockFreezeSeconds = 2.2,
    this.missGraceSeconds = 1.2,
    this.noveltyGap = 8,
    this.firstSwapDelay = 6,
    this.gentleSwaps = 3,
    this.swapGap = 20,
    this.swapGapShrink = 0.04,
    this.minSwapGap = 9,
    this.swapWarningSeconds = 2.4,
  }) : assert(pointsPerCorrect >= 0, 'pointsPerCorrect must be >= 0'),
       assert(startingLives > 0, 'startingLives must be positive'),
       assert(beltLength > 0, 'beltLength must be positive'),
       assert(beltSpeed > 0, 'beltSpeed must be positive'),
       assert(spawnInterval > 0, 'spawnInterval must be positive'),
       assert(
         slowMotionFactor > 0 && slowMotionFactor <= 1,
         'slowMotionFactor must be in (0, 1]',
       ),
       assert(slowMotionSeconds > 0, 'slowMotionSeconds must be positive'),
       assert(openingColors >= 2, 'openingColors must be >= 2'),
       assert(openingLanes >= 1, 'openingLanes must be >= 1'),
       assert(swapWarningSeconds > 0, 'swapWarningSeconds must be positive'),
       assert(minSwapGap > 0, 'minSwapGap must be positive');

  final int pointsPerCorrect;
  final int startingLives;
  final double beltLength;

  /// Opening belt speed, in belt lengths per second, before any step.
  final double beltSpeed;

  /// Opening seconds between objects after the one that starts the round.
  final double spawnInterval;

  final ComboTable combos;
  final List<DifficultyStep> difficultySteps;

  /// How fast [difficultySteps] play out, and whether that adapts to the
  /// player. The default is the plain schedule in real seconds.
  final PaceConfig pace;

  /// Belt speed keeps rising with no ceiling: the scheduled speed is
  /// multiplied by 1 + [speedGrowth] × seconds of difficulty clock. At the
  /// default that is ×1.5 after 100 s and ×2 after 200 s.
  final double speedGrowth;

  /// The spawn gap shrinks the same way: divided by 1 + [gapGrowth] × clock,
  /// never below [minSpawnInterval].
  final double gapGrowth;
  final double minSpawnInterval;

  /// Once the schedule allows waves, the chance that a spawn puts several
  /// objects on different belts at once.
  final double waveChance;

  /// When a new color, belt, or wave size arrives, the belts stop, nothing
  /// spawns, and taps are ignored for this many seconds, so the announcement
  /// can be read without losing a life.
  final double unlockFreezeSeconds;

  /// After an object escapes and costs a life, further escapes within this
  /// many seconds clear the combo but cost no life. With several fast belts a
  /// single slip could otherwise let two or three objects out at once and end
  /// the round in a blink. Wrong taps always cost a life.
  final double missGraceSeconds;

  /// Seconds of play (announcement freezes do not count) after something new
  /// arrives before the next new thing may. A step that comes due sooner
  /// waits its turn, so novelties never pile up, even when the adaptive pace
  /// runs the schedule fast. Swap warnings wait for it too.
  final double noveltyGap;

  /// The first this-many swaps only trade neighbors. Later swaps may trade
  /// any two containers.
  final int gentleSwaps;

  /// Once a step turns swaps on, the first swap is announced this many
  /// seconds of difficulty clock after the unlock banner.
  final double firstSwapDelay;

  /// Seconds of difficulty clock between swaps. The gap shrinks by
  /// [swapGapShrink] for every second since swaps started, never below
  /// [minSwapGap]. Because it runs on the difficulty clock, a player the
  /// adaptive pace is slowing down also gets swaps less often.
  final double swapGap;
  final double swapGapShrink;
  final double minSwapGap;

  /// Real seconds the two containers shake before they trade places. Taps
  /// still go to the old places during the warning, so it is fair.
  final double swapWarningSeconds;

  /// Fraction of the scheduled speed used while slow motion is running.
  final double slowMotionFactor;
  final double slowMotionSeconds;

  /// Colors active at the start, counted from the left of [ObjectColor].
  final int openingColors;

  /// Belts running at the start.
  final int openingLanes;

  /// Speed multiplier for each lane. A missing entry means 1.
  final List<double> laneSpeedFactors;

  /// Sorting at or after this fraction of the belt is a "perfect" sort.
  final double perfectFrom;

  /// Extra base points for a perfect sort, also multiplied by the combo.
  final int perfectBonus;

  /// Points multiplier for a wild object.
  final int wildMultiplier;

  /// Flat points for letting a bomb leave the belt. Combo is untouched.
  final int dodgePoints;

  /// Fever starts each time the combo reaches a multiple of this number.
  final int feverEvery;
  final double feverSeconds;
  final int feverMultiplier;

  /// Fraction of the belt where a chameleon switches color.
  final double chameleonSwitchAt;

  /// Spawn chance of each unlocked special kind. The rest are normal.
  final Map<ObjectKind, double> specialChances;

  /// Seconds an object takes to cross at the opening speed.
  double get secondsToCross => beltLength / beltSpeed;

  double laneFactor(int lane) {
    if (lane < 0 || lane >= laneSpeedFactors.length) {
      return 1;
    }
    return laneSpeedFactors[lane];
  }
}

const Map<ObjectKind, double> defaultSpecialChances = <ObjectKind, double>{
  ObjectKind.wild: 0.06,
  ObjectKind.bomb: 0.1,
  ObjectKind.coin: 0.07,
  ObjectKind.chameleon: 0.1,
};
