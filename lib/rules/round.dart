import 'dart:math';

import 'package:reefy/rules/belt_object.dart';
import 'package:reefy/rules/classification.dart';
import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_event.dart';
import 'package:reefy/rules/round_result.dart';
import 'package:reefy/rules/round_transitions.dart';
import 'package:reefy/rules/spawn_schedule.dart';

export 'package:reefy/rules/round_transitions.dart' show RoundStatus;

/// One endless round.
///
/// The lead object is the one closest to the classification end, measured as
/// a fraction of the belt, across every lane. A container press classifies
/// only that object. Reaching the end unresolved spends a life, the same as a
/// wrong color, except for a bomb, which is supposed to leave. Either mistake
/// clears the combo. At zero lives the round stops.
///
/// Speed, spawn gap, active colors, lanes, special objects, and container
/// swaps follow [RoundConfig.difficultySteps]. Paused time does not move
/// objects, spawn, or change lives and score.
///
/// Containers are pressed by color, not by place. [binOrder] says where each
/// color sits; once swaps are on, two containers trade places every so often
/// after a warning of [RoundConfig.swapWarningSeconds].
class Round {
  Round({
    this.config = const RoundConfig(),
    Random? random,
    List<ObjectColor>? scriptedColors,
    Set<String>? knownNovelties,
  }) : _random = random ?? Random(),
       knownNovelties = knownNovelties ?? <String>{},
       _scriptedColors = scriptedColors == null
           ? null
           : List<ObjectColor>.of(scriptedColors),
       _schedule = SpawnSchedule(interval: config.spawnInterval),
       _difficulty = DifficultyCursor(
         beltSpeed: config.beltSpeed,
         spawnInterval: config.spawnInterval,
         steps: config.difficultySteps,
         colors: config.openingColors.clamp(2, ObjectColor.values.length),
         lanes: config.openingLanes.clamp(1, maxLanes),
       ),
       _pace = AdaptivePace(config.pace),
       _order = ObjectColor.values.sublist(
         0,
         config.openingColors.clamp(2, ObjectColor.values.length),
       ),
       score = 0,
       lives = config.startingLives,
       _status = RoundStatus.playing;

  final RoundConfig config;
  final Random _random;

  /// Novelties the player has already been shown a banner for, by
  /// [noveltyKey]. Those arrive without stopping the belts; only the first
  /// time ever gets the freeze and the banner. The round adds each key it
  /// announces.
  final Set<String> knownNovelties;
  final List<ObjectColor>? _scriptedColors;
  final SpawnSchedule _schedule;
  final DifficultyCursor _difficulty;
  AdaptivePace _pace;
  final List<BeltObject> _objects = <BeltObject>[];
  final List<ScoreMark> _scoreMarks = <ScoreMark>[];

  /// Active colors in container order, left to right.
  final List<ObjectColor> _order;
  double _nextSwapAt = double.infinity;
  double _swapsStartedAt = 0;
  double _swapWarnUntil = -1;
  (ObjectColor, ObjectColor)? _pendingSwap;

  /// Real playing time before which nothing new may arrive.
  double _calmUntil = -1;

  int score;
  int lives;
  RoundStatus _status;
  int _nextId = 1;
  int _scriptIndex = 0;
  bool _started = false;

  int combo = 0;
  int bestCombo = 0;
  int cleanStreak = 0;
  int bestCleanStreak = 0;
  int mistakes = 0;
  int objectsSorted = 0;
  int perfectSorts = 0;
  int bombsDodged = 0;
  int coinsCollected = 0;
  int feversReached = 0;
  double elapsed = 0;
  int eventSerial = 0;
  int milestonesReached = 0;
  RoundEvent lastEvent = RoundEvent.none;
  bool lastEventMilestone = false;
  bool lastEventPerfect = false;
  bool secondChanceUsed = false;
  bool continueUsed = false;

  /// Increments each time two containers trade places.
  int swapSerial = 0;

  /// Increments each time a swap is announced.
  int swapWarningSerial = 0;

  /// Increments each time the schedule adds a color, a lane, or a kind.
  int unlockSerial = 0;
  RoundUnlock lastUnlock = RoundUnlock.none;
  ObjectKind? lastUnlockedKind;

  /// [noveltyKey] of the latest unlock, or null.
  String? lastUnlockKey;

  /// True when the latest unlock was new to the player and deserves a
  /// banner; false when it arrived quietly.
  bool lastUnlockAnnounced = false;

  final List<int> _sortedByColor = List<int>.filled(
    ObjectColor.values.length,
    0,
  );

  double _slowUntil = -1;
  double _feverUntil = -1;
  ObjectColor? _forcedColor;
  ObjectKind? _forcedKind;
  int _lastLane = 0;

  RoundStatus get status => _status;

  bool get isGameOver => _status == RoundStatus.gameOver;

  bool get isPaused => _status == RoundStatus.paused;

  bool get slowMotionActive => elapsed < _slowUntil;

  double _freezeLeft = 0;
  double _graceUntil = -1;

  /// Lives lost so far, by cause.
  int livesLostToMisses = 0;
  int livesLostToWrongTaps = 0;
  int livesLostToBombs = 0;

  /// True while the belts stand still for a new color, belt, or wave.
  bool get frozen => _freezeLeft > 0;

  /// Seconds of the current freeze left, or 0.
  double get freezeLeft => _freezeLeft;

  bool get feverActive => elapsed < _feverUntil;

  /// Seconds of fever left, or 0.
  double get feverLeft => feverActive ? _feverUntil - elapsed : 0;

  /// Speed of lane 0 right now, including slow motion.
  double get beltSpeed {
    final double scheduled =
        _difficulty.beltSpeed *
        speedMultiplier *
        _pace.config.startSpeed *
        _pace.speedFactor;
    if (!slowMotionActive) {
      return scheduled;
    }
    return scheduled * config.slowMotionFactor;
  }

  /// Speed of [lane] right now, including slow motion.
  double laneSpeed(int lane) => beltSpeed * config.laneFactor(lane);

  /// Scheduled speed, before the slow-motion factor.
  double get scheduledBeltSpeed => _difficulty.beltSpeed;

  /// How much faster than the opening the belts run now, from the endless
  /// speed growth alone. 1 at the start, 2 after 200 s of schedule.
  double get speedMultiplier => 1 + config.speedGrowth * _pace.clock;

  /// Belt speed now as a multiple of a new player's opening speed: the
  /// faster start times the endless growth, without slow motion or relief.
  double get topSpeed => _pace.config.startSpeed * speedMultiplier;

  /// Gap between spawns right now, including any relief after a mistake.
  double get spawnInterval {
    final double grown =
        _difficulty.spawnInterval / (1 + config.gapGrowth * _pace.clock);
    final double floor = min(
      config.minSpawnInterval,
      _difficulty.spawnInterval,
    );
    return max(floor, grown) * _pace.gapFactor;
  }

  /// Most objects that can arrive together, one per belt.
  int get wave => min(_difficulty.wave, lanes);

  /// How many colors (and containers) are active.
  int get activeColors => _difficulty.colors;

  /// The active colors, in declaration order.
  List<ObjectColor> get colors =>
      ObjectColor.values.sublist(0, _difficulty.colors);

  /// The active colors in the order their containers stand, left to right.
  /// Equal to [colors] until the first swap.
  List<ObjectColor> get binOrder => List<ObjectColor>.unmodifiable(_order);

  /// Place of [color]'s container, from 0 on the left, or -1 when inactive.
  int slotOf(ObjectColor color) => _order.indexOf(color);

  /// True once the schedule has turned container swaps on.
  bool get swapsActive => _difficulty.swaps;

  /// The two containers about to trade places, or null.
  (ObjectColor, ObjectColor)? get pendingSwap => _pendingSwap;

  /// Seconds left before the announced swap, or 0.
  double get swapWarningLeft =>
      _pendingSwap == null ? 0 : max(0, _swapWarnUntil - elapsed);

  /// How many belts are running.
  int get lanes => _difficulty.lanes;

  /// Special kinds that may spawn now.
  Set<ObjectKind> get unlockedKinds => _difficulty.unlocked;

  /// Seconds of the difficulty schedule played, including any head start.
  /// Equal to [elapsed] when the pace is fixed.
  double get difficultyClock => _pace.clock;

  /// How fast the schedule is playing right now, relative to real time.
  double get pace => _pace.pace;

  /// How many difficulty steps have been applied. Zero at the opening values.
  int get difficultyStep => _difficulty.applied;

  int get multiplier => config.combos.multiplierFor(combo);

  /// Correct sorts of [color] this round.
  int sortedOf(ObjectColor color) => _sortedByColor[color.index];

  /// Objects currently on the belts, oldest spawn first.
  ///
  /// The list is live. Do not add, remove, or reorder it.
  List<BeltObject> get objects => _objects;

  /// The object closest to the classification end, or null when empty.
  ///
  /// Equal positions defer to the older object (the smaller id).
  BeltObject? get lead {
    BeltObject? best;
    for (final BeltObject object in _objects) {
      if (best == null ||
          object.position > best.position ||
          (object.position == best.position && object.id < best.id)) {
        best = object;
      }
    }
    return best;
  }

  /// Places the opening object and arms the spawn clock.
  void begin() {
    if (_started || isGameOver) {
      return;
    }
    _started = true;
    spawn();
  }

  /// Starts a fresh round: 0 points, full lives, combo cleared, opening speed.
  /// [pace] replaces the pace settings, so a new round can follow the player's
  /// latest results.
  void restart({PaceConfig? pace}) {
    if (pace != null) {
      _pace = AdaptivePace(pace);
    }
    score = 0;
    lives = config.startingLives;
    _status = RoundStatus.playing;
    _freezeLeft = 0;
    _graceUntil = -1;
    livesLostToMisses = 0;
    livesLostToWrongTaps = 0;
    livesLostToBombs = 0;
    _objects.clear();
    _scoreMarks.clear();
    _schedule.reset(interval: config.spawnInterval);
    _pace.reset();
    _difficulty.reset(
      beltSpeed: config.beltSpeed,
      spawnInterval: config.spawnInterval,
    );
    _order
      ..clear()
      ..addAll(ObjectColor.values.sublist(0, _difficulty.colors));
    _nextSwapAt = double.infinity;
    _swapsStartedAt = 0;
    _swapWarnUntil = -1;
    _pendingSwap = null;
    _calmUntil = -1;
    swapSerial = 0;
    swapWarningSerial = 0;
    _scriptIndex = 0;
    _started = false;
    combo = 0;
    bestCombo = 0;
    cleanStreak = 0;
    bestCleanStreak = 0;
    mistakes = 0;
    objectsSorted = 0;
    perfectSorts = 0;
    bombsDodged = 0;
    coinsCollected = 0;
    feversReached = 0;
    elapsed = 0;
    eventSerial = 0;
    milestonesReached = 0;
    lastEvent = RoundEvent.none;
    lastEventMilestone = false;
    lastEventPerfect = false;
    secondChanceUsed = false;
    continueUsed = false;
    unlockSerial = 0;
    lastUnlock = RoundUnlock.none;
    lastUnlockedKind = null;
    lastUnlockKey = null;
    lastUnlockAnnounced = false;
    _sortedByColor.fillRange(0, _sortedByColor.length, 0);
    _slowUntil = -1;
    _feverUntil = -1;
    _forcedColor = null;
    _forcedKind = null;
    _lastLane = 0;
    begin();
  }

  /// Freezes belt time. False when the round is not playing.
  bool pause() {
    if (!RoundTransitions.canPause(_status)) {
      return false;
    }
    _status = RoundStatus.paused;
    return true;
  }

  /// Continues a paused round. False from playing or game over.
  bool resume() {
    if (!RoundTransitions.canResume(_status)) {
      return false;
    }
    _status = RoundStatus.playing;
    return true;
  }

  /// Restores one life, once, while the round is still playing.
  bool restoreOneLife() {
    if (_status != RoundStatus.playing || secondChanceUsed) {
      return false;
    }
    if (lives <= 0 || lives >= config.startingLives) {
      return false;
    }
    secondChanceUsed = true;
    lives += 1;
    return true;
  }

  /// Slows the scheduled belt speed until [seconds] of playing time pass.
  ///
  /// Pausing freezes the timer. A second call while it is already running
  /// does nothing, so one charge cannot stack.
  bool startSlowMotion({double? seconds}) {
    if (_status != RoundStatus.playing || slowMotionActive) {
      return false;
    }
    final double duration = seconds ?? config.slowMotionSeconds;
    if (duration <= 0) {
      return false;
    }
    _slowUntil = elapsed + duration;
    return true;
  }

  /// Returns from game over with one life, once. Score and combo stay as they
  /// were. This is the only jump out of game over besides [restart].
  bool continueOnce() {
    if (!RoundTransitions.canContinue(_status) || continueUsed) {
      return false;
    }
    continueUsed = true;
    lives = 1;
    _status = RoundStatus.playing;
    return true;
  }

  /// Puts one object on a belt. Returns null when the round is over or paused.
  ///
  /// With no [kind], a special kind may be rolled when the schedule has
  /// unlocked one. With no [lane], the lane alternates at random between the
  /// running belts.
  BeltObject? spawn({
    ObjectColor? color,
    double position = 0,
    ObjectKind? kind,
    int? lane,
  }) {
    if (_status != RoundStatus.playing) {
      return null;
    }
    final ObjectKind resolvedKind = kind ?? _nextKind();
    final ObjectColor resolvedColor = color ?? _nextColor();
    final BeltObject object = BeltObject(
      id: _nextId,
      color: resolvedColor,
      kind: resolvedKind,
      lane: lane ?? _nextLane(),
      position: position < 0 ? 0 : position,
      alternateColor: resolvedKind == ObjectKind.chameleon
          ? _otherColor(resolvedColor)
          : null,
    );
    _nextId += 1;
    _objects.add(object);
    return object;
  }

  /// Classifies the lead object into [container].
  ///
  /// A correct color scores [RoundConfig.pointsPerCorrect] times the current
  /// combo multiplier (and the wild, perfect, and fever bonuses) and removes
  /// the object. A wrong color or a tapped bomb removes the object, spends one
  /// life, and clears the combo. A call with no lead object, a call while
  /// paused, and any call after game over, is ignored.
  ClassificationResult classify(ObjectColor container) {
    if (_status != RoundStatus.playing || frozen) {
      return _ignored();
    }
    final BeltObject? current = lead;
    if (current == null) {
      return _ignored();
    }
    _objects.remove(current);
    final bool matches =
        current.kind == ObjectKind.wild ||
        (current.kind != ObjectKind.bomb && current.color == container);
    if (matches) {
      return _scoreCorrect(current);
    }
    _registerMistake(
      exited: false,
      event: current.kind == ObjectKind.bomb ? RoundEvent.bomb : null,
    );
    return ClassificationResult(
      verdict: ClassificationVerdict.wrong,
      pointsAwarded: 0,
      score: score,
      lives: lives,
      roundEnded: isGameOver,
      combo: combo,
      multiplier: multiplier,
      kind: current.kind,
      lane: current.lane,
      position: current.position,
    );
  }

  /// Moves the belts, resolves objects that fell off the end, then spawns.
  ///
  /// New objects appear at the spawn end, so they cannot leave on the same
  /// step. A round that is paused or over does not move or spawn.
  void tick(double dt) {
    if (_status != RoundStatus.playing || dt <= 0) {
      return;
    }
    if (_freezeLeft > 0) {
      // Nothing moves, spawns, or counts down while an unlock is shown.
      _freezeLeft = max(0, _freezeLeft - dt);
      return;
    }
    elapsed += dt;
    final double intervalBefore = spawnInterval;
    // One new thing at a time: nothing new during a swap warning or while
    // the last novelty is still settling in.
    final bool calm = elapsed >= _calmUntil && _pendingSwap == null;
    _difficulty.catchUp(
      _pace.advance(dt, lives: lives, startingLives: config.startingLives),
      maxNovelties: calm ? 1 : 0,
    );
    if (_difficulty.fresh.any((DifficultyStep step) => step.isNovelty)) {
      _calmUntil = elapsed + config.noveltyGap;
    }
    if (spawnInterval != intervalBefore) {
      _schedule.retarget(spawnInterval);
    }
    _noteUnlocks();
    if (frozen) {
      return;
    }
    _advanceSwaps();
    for (final BeltObject object in _objects) {
      object.position += laneSpeed(object.lane) * dt;
      if (object.kind == ObjectKind.chameleon &&
          !object.switched &&
          object.position >= config.beltLength * config.chameleonSwitchAt) {
        object.switched = true;
        object.color = object.alternateColor ?? object.color;
      }
    }
    _resolveExits();
    if (isGameOver) {
      return;
    }
    final int due = _schedule.advance(dt);
    for (var i = 0; i < due; i++) {
      _spawnWave();
    }
  }

  RoundResult toResult({String mode = 'endless'}) {
    return RoundResult(
      score: score,
      bestCombo: bestCombo,
      bestCleanStreak: bestCleanStreak,
      mistakes: mistakes,
      objectsSorted: objectsSorted,
      durationSeconds: elapsed,
      difficultyStep: difficultyStep,
      difficultyClock: _pace.clock,
      averagePace: _pace.averagePace,
      topSpeed: topSpeed,
      livesLostToMisses: livesLostToMisses,
      livesLostToWrongTaps: livesLostToWrongTaps,
      livesLostToBombs: livesLostToBombs,
      scoreMarks: List<ScoreMark>.of(_scoreMarks),
      gameOver: isGameOver,
      perfectSorts: perfectSorts,
      bombsDodged: bombsDodged,
      coinsCollected: coinsCollected,
      feversReached: feversReached,
      sortedByColor: List<int>.unmodifiable(_sortedByColor),
      mode: mode,
    );
  }

  ClassificationResult _scoreCorrect(BeltObject object) {
    combo += 1;
    if (combo > bestCombo) {
      bestCombo = combo;
    }
    cleanStreak += 1;
    if (cleanStreak > bestCleanStreak) {
      bestCleanStreak = cleanStreak;
    }
    objectsSorted += 1;
    _sortedByColor[object.color.index] += 1;
    var feverStarted = false;
    if (config.feverEvery > 0 && combo % config.feverEvery == 0) {
      _feverUntil = elapsed + config.feverSeconds;
      feversReached += 1;
      feverStarted = true;
    }
    final bool perfect =
        object.position >= config.beltLength * config.perfectFrom;
    if (perfect) {
      perfectSorts += 1;
    }
    _pace.noteCorrect(perfect: perfect);
    if (object.kind == ObjectKind.coin) {
      coinsCollected += 1;
    }
    final int nextMultiplier = config.combos.multiplierFor(combo);
    var base = config.pointsPerCorrect + (perfect ? config.perfectBonus : 0);
    if (object.kind == ObjectKind.wild) {
      base *= config.wildMultiplier;
    }
    var points = base * nextMultiplier;
    if (feverActive) {
      points *= config.feverMultiplier;
    }
    final bool milestone = config.combos.isMilestone(combo);
    score += points;
    if (milestone) {
      milestonesReached += 1;
    }
    _scoreMarks.add(ScoreMark(score: score, elapsedSeconds: elapsed));
    lastEvent = RoundEvent.correct;
    lastEventMilestone = milestone;
    lastEventPerfect = perfect;
    eventSerial += 1;
    return ClassificationResult(
      verdict: ClassificationVerdict.correct,
      pointsAwarded: points,
      score: score,
      lives: lives,
      roundEnded: false,
      combo: combo,
      multiplier: nextMultiplier,
      milestone: milestone,
      perfect: perfect,
      kind: object.kind,
      feverStarted: feverStarted,
      lane: object.lane,
      position: object.position,
    );
  }

  /// Announces a swap when one is due, and makes it when the warning ends.
  void _advanceSwaps() {
    if (!swapsActive || activeColors < 2) {
      return;
    }
    final (ObjectColor, ObjectColor)? pending = _pendingSwap;
    if (pending != null) {
      if (elapsed < _swapWarnUntil) {
        return;
      }
      final int a = _order.indexOf(pending.$1);
      final int b = _order.indexOf(pending.$2);
      if (a >= 0 && b >= 0) {
        _order[a] = pending.$2;
        _order[b] = pending.$1;
        swapSerial += 1;
      }
      _pendingSwap = null;
      final double since = _pace.clock - _swapsStartedAt;
      _nextSwapAt =
          _pace.clock +
          max(config.minSwapGap, config.swapGap - config.swapGapShrink * since);
      return;
    }
    if (_pace.clock < _nextSwapAt || elapsed < _calmUntil) {
      return;
    }
    final int first;
    final int second;
    if (swapSerial < config.gentleSwaps) {
      // Neighbors first: the shortest move to follow.
      first = _random.nextInt(_order.length - 1);
      second = first + 1;
    } else {
      first = _random.nextInt(_order.length);
      second = (first + 1 + _random.nextInt(_order.length - 1)) % _order.length;
    }
    _pendingSwap = (_order[first], _order[second]);
    _swapWarnUntil = elapsed + config.swapWarningSeconds;
    swapWarningSerial += 1;
  }

  void _noteUnlocks() {
    for (final ObjectColor color in colors) {
      if (!_order.contains(color)) {
        // A new color always arrives on the right.
        _order.add(color);
      }
    }
    for (final DifficultyStep step in _difficulty.fresh) {
      final String? key = noveltyKey(step);
      if (key != null) {
        lastUnlockKey = key;
        lastUnlockAnnounced = knownNovelties.add(key);
      }
      if (lastUnlockAnnounced &&
          (step.colors != null ||
              step.lanes != null ||
              step.wave != null ||
              step.swaps)) {
        // Only something never seen before stops the belts for a banner.
        _freezeLeft = config.unlockFreezeSeconds;
      }
      if (step.colors != null) {
        lastUnlock = RoundUnlock.color;
        lastUnlockedKind = null;
        _forcedColor = ObjectColor.values[activeColors - 1];
        unlockSerial += 1;
      } else if (step.lanes != null) {
        lastUnlock = RoundUnlock.lane;
        lastUnlockedKind = null;
        unlockSerial += 1;
      } else if (step.wave != null) {
        lastUnlock = RoundUnlock.wave;
        lastUnlockedKind = null;
        unlockSerial += 1;
      } else if (step.unlock != null) {
        lastUnlock = RoundUnlock.kind;
        lastUnlockedKind = step.unlock;
        _forcedKind = step.unlock;
        unlockSerial += 1;
      } else if (step.swaps) {
        // A few seconds pass before the first swap is even announced.
        lastUnlock = RoundUnlock.swap;
        lastUnlockedKind = null;
        unlockSerial += 1;
        _swapsStartedAt = _pace.clock;
        _nextSwapAt = _pace.clock + config.firstSwapDelay;
      }
    }
  }

  /// Stable name of what [step] adds, such as `color_4` or `lane_2`, or null
  /// for a step that only changes speed or spawn gap.
  String? noveltyKey(DifficultyStep step) {
    final int? colors = step.colors;
    final int? lanes = step.lanes;
    final int? wave = step.wave;
    final ObjectKind? kind = step.unlock;
    if (colors != null) {
      return 'color_$colors';
    }
    if (lanes != null) {
      return 'lane_$lanes';
    }
    if (wave != null) {
      return 'wave_$wave';
    }
    if (kind != null) {
      return 'kind_${kind.name}';
    }
    if (step.swaps) {
      return 'swaps';
    }
    return null;
  }

  void _resolveExits() {
    while (!isGameOver) {
      final BeltObject? current = lead;
      if (current == null || current.position < config.beltLength) {
        break;
      }
      _objects.remove(current);
      if (current.kind == ObjectKind.bomb) {
        bombsDodged += 1;
        _pace.noteDodge();
        score += config.dodgePoints;
        lastEvent = RoundEvent.dodged;
        lastEventMilestone = false;
        lastEventPerfect = false;
        eventSerial += 1;
        continue;
      }
      _registerMistake(exited: true);
    }
    if (isGameOver) {
      _objects.removeWhere(
        (BeltObject object) => object.position >= config.beltLength,
      );
    }
  }

  void _registerMistake({required bool exited, RoundEvent? event}) {
    if (_status != RoundStatus.playing) {
      return;
    }
    combo = 0;
    cleanStreak = 0;
    lastEventMilestone = false;
    lastEventPerfect = false;
    _feverUntil = -1;
    if (exited && elapsed < _graceUntil) {
      // Part of the same slip: the combo is gone, the life is not.
      lastEvent = RoundEvent.miss;
      eventSerial += 1;
      return;
    }
    mistakes += 1;
    _pace.noteMistake();
    if (exited) {
      livesLostToMisses += 1;
      _graceUntil = elapsed + config.missGraceSeconds;
    } else if (event == RoundEvent.bomb) {
      livesLostToBombs += 1;
    } else {
      livesLostToWrongTaps += 1;
    }
    lives -= 1;
    if (lives <= 0) {
      lives = 0;
      _status = RoundStatus.gameOver;
      lastEvent = RoundEvent.gameOver;
    } else {
      lastEvent = event ?? (exited ? RoundEvent.miss : RoundEvent.wrong);
    }
    eventSerial += 1;
  }

  ClassificationResult _ignored() {
    return ClassificationResult.ignored(
      score: score,
      lives: lives,
      roundEnded: isGameOver,
    );
  }

  int _nextLane() {
    if (lanes <= 1) {
      return 0;
    }
    // Lean toward switching so every belt is busy, but not strictly.
    var lane = _random.nextInt(lanes);
    if (lane == _lastLane && _random.nextDouble() < 0.65) {
      lane = (lane + 1 + _random.nextInt(lanes - 1)) % lanes;
    }
    _lastLane = lane;
    return lane;
  }

  /// One spawn, or a wave of several on different belts at the same moment.
  void _spawnWave() {
    final int most = wave;
    if (most <= 1 || _random.nextDouble() >= config.waveChance) {
      spawn();
      return;
    }
    final int count = 2 + _random.nextInt(most - 1);
    final List<int> free = List<int>.generate(lanes, (int i) => i)
      ..shuffle(_random);
    for (var i = 0; i < count && i < free.length; i++) {
      spawn(lane: free[i]);
    }
  }

  ObjectKind _nextKind() {
    final ObjectKind? forced = _forcedKind;
    if (forced != null) {
      _forcedKind = null;
      return forced;
    }
    if (_difficulty.unlocked.isEmpty || _objects.isEmpty) {
      return ObjectKind.normal;
    }
    final double roll = _random.nextDouble();
    var edge = 0.0;
    for (final ObjectKind kind in ObjectKind.values) {
      if (!_difficulty.unlocked.contains(kind)) {
        continue;
      }
      edge += config.specialChances[kind] ?? 0;
      if (roll < edge) {
        return kind;
      }
    }
    return ObjectKind.normal;
  }

  ObjectColor _nextColor() {
    final ObjectColor? forced = _forcedColor;
    if (forced != null) {
      _forcedColor = null;
      return forced;
    }
    final List<ObjectColor>? scripted = _scriptedColors;
    if (scripted != null && _scriptIndex < scripted.length) {
      final ObjectColor color = scripted[_scriptIndex];
      _scriptIndex += 1;
      return color;
    }
    return ObjectColor.values[_random.nextInt(activeColors)];
  }

  ObjectColor _otherColor(ObjectColor from) {
    final int count = activeColors;
    final int shift = 1 + _random.nextInt(count - 1);
    return ObjectColor.values[(from.index + shift) % count];
  }
}
