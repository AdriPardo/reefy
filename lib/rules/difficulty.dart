import 'package:reefy/rules/object_color.dart';

/// One moment in a round when the schedule changes one thing.
///
/// A step may change belt speed, the spawn interval, how many colors are
/// active, how many belts run, or unlock a special object. [atSeconds] is
/// elapsed playing time; paused time does not count. Omit a value to leave
/// that family alone. A step that sets both speed and interval is legal only
/// when the config says so. The default schedule never does that.
class DifficultyStep {
  const DifficultyStep({
    required this.atSeconds,
    this.beltSpeed,
    this.spawnInterval,
    this.colors,
    this.lanes,
    this.wave,
    this.unlock,
    this.swaps = false,
  }) : assert(atSeconds >= 0, 'atSeconds must be >= 0'),
       assert(
         beltSpeed != null ||
             spawnInterval != null ||
             colors != null ||
             lanes != null ||
             wave != null ||
             unlock != null ||
             swaps,
         'a step must change a value',
       ),
       assert(beltSpeed == null || beltSpeed > 0, 'beltSpeed must be positive'),
       assert(
         spawnInterval == null || spawnInterval > 0,
         'spawnInterval must be positive',
       ),
       assert(colors == null || colors >= 2, 'colors must be >= 2'),
       assert(lanes == null || lanes >= 1, 'lanes must be >= 1'),
       assert(wave == null || wave >= 1, 'wave must be >= 1');

  final double atSeconds;
  final double? beltSpeed;
  final double? spawnInterval;

  /// How many of [ObjectColor.values] are active, counted from the left.
  final int? colors;

  /// How many belts run side by side.
  final int? lanes;

  /// Most objects that may appear together, one per belt.
  final int? wave;

  /// A special object that may appear from this step on.
  final ObjectKind? unlock;

  /// From this step on, two containers trade places every so often (see
  /// `RoundConfig.swapGap`). Each swap is announced first.
  final bool swaps;

  /// True when the step adds something the player has to learn or juggle:
  /// a color, a belt, a wave size, a special object, or swaps. The round
  /// brings these in one at a time.
  bool get isNovelty =>
      colors != null ||
      lanes != null ||
      wave != null ||
      unlock != null ||
      swaps;

  bool get changesSpeed => beltSpeed != null;

  bool get changesInterval => spawnInterval != null;

  bool get changesBoth => changesSpeed && changesInterval;
}

/// Plays the schedule forward. The round owns one of these.
class DifficultyCursor {
  DifficultyCursor({
    required this.beltSpeed,
    required this.spawnInterval,
    required this.steps,
    this.colors = 3,
    this.lanes = 1,
  }) : _openingColors = colors,
       _openingLanes = lanes;

  final List<DifficultyStep> steps;
  final int _openingColors;
  final int _openingLanes;
  double beltSpeed;
  double spawnInterval;
  int colors;
  int lanes;
  int wave = 1;
  bool swaps = false;
  final Set<ObjectKind> unlocked = <ObjectKind>{};
  int applied = 0;

  /// Steps applied by the latest [catchUp], in order. Cleared on each call.
  final List<DifficultyStep> fresh = <DifficultyStep>[];

  /// Applies every step whose time is at or before [elapsedSeconds], but at
  /// most [maxNovelties] novelty steps (see [DifficultyStep.isNovelty]). The
  /// rest wait, in order, for a later call.
  void catchUp(double elapsedSeconds, {int maxNovelties = 1 << 30}) {
    fresh.clear();
    var novelties = 0;
    while (applied < steps.length &&
        elapsedSeconds >= steps[applied].atSeconds) {
      final DifficultyStep step = steps[applied];
      if (step.isNovelty) {
        if (novelties >= maxNovelties) {
          break;
        }
        novelties += 1;
      }
      final double? speed = step.beltSpeed;
      final double? interval = step.spawnInterval;
      if (speed != null) {
        beltSpeed = speed;
      }
      if (interval != null) {
        spawnInterval = interval;
      }
      final int? nextColors = step.colors;
      if (nextColors != null) {
        colors = nextColors.clamp(2, ObjectColor.values.length);
      }
      final int? nextLanes = step.lanes;
      if (nextLanes != null) {
        lanes = nextLanes.clamp(1, maxLanes);
      }
      final int? nextWave = step.wave;
      if (nextWave != null) {
        wave = nextWave.clamp(1, maxLanes);
      }
      final ObjectKind? kind = step.unlock;
      if (kind != null) {
        unlocked.add(kind);
      }
      if (step.swaps) {
        swaps = true;
      }
      fresh.add(step);
      applied += 1;
    }
  }

  void reset({required double beltSpeed, required double spawnInterval}) {
    this.beltSpeed = beltSpeed;
    this.spawnInterval = spawnInterval;
    colors = _openingColors;
    lanes = _openingLanes;
    wave = 1;
    swaps = false;
    unlocked.clear();
    fresh.clear();
    applied = 0;
  }
}

/// Most belts a round can run.
const int maxLanes = 4;

/// The endless ramp. Speed and spawn gap are not here: they rise on their
/// own, without a ceiling, as the difficulty clock runs (see
/// `RoundConfig.speedGrowth`). These steps add something new every 10 to 25
/// seconds so the round keeps changing:
///
/// - 22 s wild objects. 35 s a fourth color (green). 45 s a second belt.
/// - 60 s objects start arriving two at a time on different belts.
/// - 78 s bombs. 100 s a fifth color (purple). 110 s a third belt.
/// - 130 s coins. 150 s chameleons. 165 s waves of three. 180 s a fourth belt.
/// - 210 s containers start swapping places. 250 s waves of four.
///
/// The round never brings two of these in together: each waits until the
/// previous one has had `RoundConfig.noveltyGap` seconds of play.
/// Reefy's schedule. One novelty at a time, friendliest first: pearls, a
/// new species, shoals, jellyfish, golden fish, pufferfish, then currents.
/// Speed keeps growing on top of this with no ceiling.
const List<DifficultyStep> defaultDifficultySteps = <DifficultyStep>[
  DifficultyStep(atSeconds: 18, unlock: ObjectKind.coin),
  DifficultyStep(atSeconds: 32, colors: 4),
  DifficultyStep(atSeconds: 46, wave: 2),
  DifficultyStep(atSeconds: 62, unlock: ObjectKind.bomb),
  DifficultyStep(atSeconds: 82, unlock: ObjectKind.wild),
  DifficultyStep(atSeconds: 100, colors: 5),
  DifficultyStep(atSeconds: 120, unlock: ObjectKind.chameleon),
  DifficultyStep(atSeconds: 145, wave: 3),
  DifficultyStep(atSeconds: 170, swaps: true),
  DifficultyStep(atSeconds: 205, wave: 4),
];
