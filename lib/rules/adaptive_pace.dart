import 'dart:math' as math;

/// How fast the difficulty schedule plays for one round.
///
/// The schedule in `difficulty.dart` is written in seconds of a "difficulty
/// clock". This clock runs at [startPace] times real time and, when
/// [adaptive] is on, drifts toward a pace that matches how the player is doing:
/// clean, late sorts push it up to [maxPace]; mistakes pull it down to
/// [minPace]. Right after a mistake the clock runs at [breatherPace] for
/// [breatherSeconds], and on the last life it never runs faster than
/// [lastLifeCap]. [headStartSeconds] starts the clock ahead, so a strong
/// player skips the slow opening, and [startSpeed] runs the belts faster from
/// the first second, so a strong player never sits through a slow start.
///
/// Only the schedule is affected. Points, lives, and the rules do not change,
/// so a score is always earned the same way.
class PaceConfig {
  const PaceConfig({
    this.adaptive = false,
    this.startPace = 1,
    this.minPace = 0.6,
    this.maxPace = 1.6,
    this.headStartSeconds = 0,
    this.startSpeed = 1,
    this.window = 12,
    this.response = 0.35,
    this.breatherSeconds = 5,
    this.breatherPace = 0.35,
    this.lastLifeCap = 0.8,
    this.reliefSeconds = 8,
    this.reliefSpeed = 0.15,
    this.reliefGap = 0.25,
    this.lastLifeRelief = 0.5,
  }) : assert(minPace > 0, 'minPace must be positive'),
       assert(maxPace >= minPace, 'maxPace must be >= minPace'),
       assert(window > 0, 'window must be positive'),
       assert(headStartSeconds >= 0, 'headStartSeconds must be >= 0'),
       assert(startSpeed >= 1, 'startSpeed must be >= 1');

  /// The fixed schedule: same clock as real time. Daily runs and tests use it.
  static const PaceConfig fixed = PaceConfig();

  final bool adaptive;
  final double startPace;
  final double minPace;
  final double maxPace;
  final double headStartSeconds;

  /// Belt speed multiplier for the whole round, on top of the schedule. 1 for
  /// new players, higher for players whose recent rounds went far.
  final double startSpeed;

  /// How many recent sorts or mistakes the pace looks at.
  final int window;

  /// Fraction of the gap to the target pace closed per second.
  final double response;
  final double breatherSeconds;
  final double breatherPace;
  final double lastLifeCap;

  /// After a mistake the belt eases off for a while: up to [reliefSpeed]
  /// slower and [reliefGap] more time between objects, fading out over
  /// [reliefSeconds]. On the last life a [lastLifeRelief] share of it stays.
  final double reliefSeconds;
  final double reliefSpeed;
  final double reliefGap;
  final double lastLifeRelief;
}

/// Plays the difficulty clock forward for one round. Pure Dart, no timers.
class AdaptivePace {
  AdaptivePace(this.config)
    : pace = config.startPace,
      clock = config.headStartSeconds;

  final PaceConfig config;

  /// Current speed of the difficulty clock relative to real time.
  double pace;

  /// Seconds of schedule played so far, including the head start.
  double clock;

  final List<double> _recent = <double>[];
  double _breatherLeft = 0;
  double _realSeconds = 0;
  double _cleanSeconds = 0;

  /// Form that keeps the pace where it started.
  static const double neutral = 0.8;

  /// Average pace over the round so far, or the start pace before any time.
  double get averagePace => _realSeconds <= 0
      ? config.startPace
      : (clock - config.headStartSeconds) / _realSeconds;

  /// 0 (every recent event a mistake) to 1 (every recent sort perfect).
  /// A plain correct sort counts 0.8, which holds the pace steady. Until the
  /// window fills, a few neutral events are blended in so one early mistake
  /// does not swing it to the floor.
  double get form {
    const double prior = neutral;
    final int weight = (config.window - _recent.length).clamp(0, 4);
    var sum = prior * weight;
    for (final double value in _recent) {
      sum += value;
    }
    return sum / (_recent.length + weight);
  }

  bool get breathing => _breatherLeft > 0;

  /// 0 (no help) to 1 (right after a mistake). Always 0 when not adaptive.
  double relief = 0;

  /// Multiplier on belt speed from [relief].
  double get speedFactor => 1 - config.reliefSpeed * relief;

  /// Multiplier on the spawn gap from [relief].
  double get gapFactor => 1 + config.reliefGap * relief;

  void noteCorrect({required bool perfect}) => _push(perfect ? 1 : 0.8);

  void noteDodge() => _push(0.9);

  void noteMistake() {
    _push(0);
    _breatherLeft = config.breatherSeconds;
    _cleanSeconds = 0;
    if (config.adaptive) {
      relief = 1;
    }
  }

  /// The pace the clock is drifting toward.
  double target({required int lives, required int startingLives}) {
    if (!config.adaptive) {
      return config.startPace;
    }
    if (_breatherLeft > 0) {
      return config.breatherPace;
    }
    final double f = form;
    double value;
    if (f >= neutral) {
      value =
          config.startPace +
          (f - neutral) / (1 - neutral) * (config.maxPace - config.startPace);
    } else {
      value =
          config.startPace -
          (neutral - f) / 0.4 * (config.startPace - config.minPace);
    }
    // Time without a mistake also counts: up to +0.3 after 40 clean seconds.
    value += (_cleanSeconds / 40).clamp(0, 1) * 0.3;
    value = value.clamp(config.minPace, config.maxPace);
    if (startingLives > 1 && lives <= 1) {
      value = math.min(value, config.lastLifeCap);
    }
    return value;
  }

  /// Advances by [dt] real seconds and returns the new clock.
  double advance(double dt, {required int lives, required int startingLives}) {
    if (dt <= 0) {
      return clock;
    }
    _realSeconds += dt;
    _cleanSeconds += dt;
    if (config.adaptive) {
      final double floor = startingLives > 1 && lives <= 1
          ? config.lastLifeRelief
          : 0;
      final double fade = config.reliefSeconds <= 0
          ? 1
          : dt / config.reliefSeconds;
      relief = math.max(floor, relief - fade);
      if (_breatherLeft > 0) {
        // A breather is a pause in the ramp, applied at once.
        _breatherLeft -= dt;
        pace = config.breatherPace;
      } else {
        final double goal = target(lives: lives, startingLives: startingLives);
        final double blend = math.min(1, dt * config.response);
        pace += (goal - pace) * blend;
      }
    }
    clock += dt * pace;
    return clock;
  }

  void reset() {
    pace = config.startPace;
    clock = config.headStartSeconds;
    _recent.clear();
    _breatherLeft = 0;
    _realSeconds = 0;
    _cleanSeconds = 0;
    relief = 0;
  }

  void _push(double value) {
    _recent.add(value);
    if (_recent.length > config.window) {
      _recent.removeAt(0);
    }
  }
}
