import 'dart:math';

import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_event.dart';
import 'package:reefy/rules/round_result.dart';
import 'package:reefy/rules/round_transitions.dart';
import 'package:reefy/rules/spawn_schedule.dart';
import 'package:reefy/rules/swim_fish.dart';

export 'package:reefy/rules/round_transitions.dart' show RoundStatus;

/// One endless swim.
///
/// The player's fish follows the finger. Fish drift down the screen; touching
/// one smaller than you eats it (points, combo, growth, a fuller belly).
/// Touching a bigger one, or a jellyfish, costs a life and clears the combo.
/// An empty belly also costs a life, so hiding in a corner is not a plan.
/// At zero lives the swim ends.
///
/// Speed grows with no ceiling. Species, shoals, jellyfish, golden fish,
/// pufferfish and currents arrive through [RoundConfig.difficultySteps], one
/// at a time. Paused time moves nothing.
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
       ),
       _pace = AdaptivePace(config.pace),
       score = 0,
       lives = config.startingLives,
       _status = RoundStatus.playing;

  /// Player's resting place: centered, low on the screen.
  static const double startX = 0.5;
  static const double startY = 0.78;

  /// Highest and lowest the player may swim, as screen-height fractions.
  static const double minPlayerY = 0.3;
  static const double maxPlayerY = 0.92;

  /// Player radius as a share of the screen width. Fish radii scale from it
  /// by size, so the player always looks the same and the world zooms out
  /// as it grows.
  static const double playerRadius = 0.065;

  final RoundConfig config;
  final Random _random;
  final Set<String> knownNovelties;
  final List<ObjectColor>? _scriptedColors;
  final SpawnSchedule _schedule;
  final DifficultyCursor _difficulty;
  AdaptivePace _pace;
  final List<SwimFish> _fish = <SwimFish>[];
  final List<ScoreMark> _scoreMarks = <ScoreMark>[];

  /// Screen height divided by width. The playfield sets it so contact
  /// distances are round on screen.
  double aspect = 1.9;

  int score;
  int lives;
  RoundStatus _status;
  int _nextId = 1;
  int _scriptIndex = 0;
  bool _started = false;

  double playerX = startX;
  double playerY = startY;
  double _targetX = startX;
  double _targetY = startY;

  /// Player size. Starts at 1 and only grows.
  double playerSize = 1;

  /// Growth stage: each doubling of [playerSize] is one stage.
  int growthStage = 0;

  /// Belly from 0 (starving) to 1 (full).
  double hunger = 1;

  int combo = 0;
  int bestCombo = 0;
  int cleanStreak = 0;
  int bestCleanStreak = 0;
  int mistakes = 0;

  /// Fish eaten. Named like the shared result field.
  int objectsSorted = 0;

  /// Big bites.
  int perfectSorts = 0;

  /// Jellyfish that swam past untouched.
  int bombsDodged = 0;

  /// Pearls eaten.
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

  /// Bumped when a current starts pushing.
  int swapSerial = 0;

  /// Bumped when a current is announced.
  int swapWarningSerial = 0;

  int unlockSerial = 0;
  RoundUnlock lastUnlock = RoundUnlock.none;
  ObjectKind? lastUnlockedKind;
  String? lastUnlockKey;
  bool lastUnlockAnnounced = false;

  int livesLostToMisses = 0;
  int livesLostToWrongTaps = 0;
  int livesLostToBombs = 0;

  /// Bites since the last frame, for the playfield's effects.
  final List<BiteResult> bites = <BiteResult>[];

  final List<int> _sortedByColor = List<int>.filled(
    ObjectColor.values.length,
    0,
  );

  double _slowUntil = -1;
  double _feverUntil = -1;
  double _freezeLeft = 0;
  double _hurtUntil = -1;
  double _calmUntil = -1;
  ObjectColor? _forcedColor;
  ObjectKind? _forcedKind;
  int _bigInARow = 0;

  double _nextSwapAt = double.infinity;
  double _swapsStartedAt = 0;
  double _warnUntil = -1;
  double _currentUntil = -1;
  int _pendingDirection = 0;
  int _currentDirection = 0;

  RoundStatus get status => _status;
  bool get isGameOver => _status == RoundStatus.gameOver;
  bool get isPaused => _status == RoundStatus.paused;
  bool get slowMotionActive => elapsed < _slowUntil;
  bool get frozen => _freezeLeft > 0;
  double get freezeLeft => _freezeLeft;
  bool get feverActive => elapsed < _feverUntil;
  double get feverLeft => feverActive ? _feverUntil - elapsed : 0;

  /// True for a moment after a hit: the player blinks and cannot be hurt.
  bool get invulnerable => elapsed < _hurtUntil;

  /// Scroll speed in screen heights per second.
  double get beltSpeed {
    final double base =
        _difficulty.beltSpeed *
        speedMultiplier *
        _pace.config.startSpeed *
        _pace.speedFactor;
    return slowMotionActive ? base * config.slowMotionFactor : base;
  }

  double get scheduledBeltSpeed => _difficulty.beltSpeed;

  /// Grows with the difficulty clock, with no cap.
  double get speedMultiplier => 1 + config.speedGrowth * _pace.clock;

  /// Fastest speed reached, relative to the opening speed.
  double get topSpeed => _pace.config.startSpeed * speedMultiplier;

  /// Gap between spawns now, including any relief after a hit.
  double get spawnInterval {
    final double shrunk =
        _difficulty.spawnInterval / (1 + config.gapGrowth * _pace.clock);
    final double floor = min(
      config.minSpawnInterval,
      _difficulty.spawnInterval,
    );
    return max(floor, shrunk) * _pace.gapFactor;
  }

  int get wave => _difficulty.wave;
  int get activeColors => _difficulty.colors;
  List<ObjectColor> get colors => ObjectColor.values.sublist(0, activeColors);

  /// Reefy has one open sea; kept for the shared snapshot.
  int get lanes => 1;
  bool get swapsActive => _difficulty.swaps;
  Set<ObjectKind> get unlockedKinds => _difficulty.unlocked;
  double get difficultyClock => _pace.clock;
  double get pace => _pace.pace;
  int get difficultyStep => _difficulty.applied;
  int get multiplier => config.combos.multiplierFor(combo);
  int sortedOf(ObjectColor color) => _sortedByColor[color.index];

  /// Fish on screen.
  List<SwimFish> get objects => _fish;

  /// -1 or 1 while a current is announced but not yet pushing, else 0.
  int get currentWarning => elapsed < _warnUntil ? _pendingDirection : 0;

  /// -1 or 1 while a current pushes, else 0.
  int get currentDirection => elapsed < _currentUntil ? _currentDirection : 0;

  double get swapWarningLeft => currentWarning != 0 ? _warnUntil - elapsed : 0;

  /// True when [fish] can be eaten right now.
  bool edible(SwimFish fish) {
    if (fish.kind == ObjectKind.bomb) {
      return false;
    }
    if (fish.kind == ObjectKind.wild || feverActive) {
      return true;
    }
    return fish.size < playerSize;
  }

  /// Fish radius as a share of the screen width.
  double radiusOf(SwimFish fish) =>
      playerRadius * (fish.size / playerSize).clamp(0.25, 3.0);

  /// The finger asks the player to swim toward ([x], [y]), in screen
  /// fractions. The player gets there at [RoundConfig.playerSpeed].
  void steer(double x, double y) {
    _targetX = x.clamp(playerRadius, 1 - playerRadius);
    _targetY = y.clamp(minPlayerY, maxPlayerY);
  }

  /// Moves the swim target by ([dx], [dy]) screen fractions: the finger
  /// drags the fish relative to where it is, so it never hides under the
  /// thumb.
  void steerBy(double dx, double dy) => steer(_targetX + dx, _targetY + dy);

  void begin() {
    if (_started || isGameOver) {
      return;
    }
    _started = true;
    spawn(x: 0.5, y: 0.05, sizeFactor: 0.5);
  }

  void restart({PaceConfig? pace}) {
    if (pace != null) {
      _pace = AdaptivePace(pace);
    }
    score = 0;
    lives = config.startingLives;
    _status = RoundStatus.playing;
    _freezeLeft = 0;
    _hurtUntil = -1;
    _calmUntil = -1;
    livesLostToMisses = 0;
    livesLostToWrongTaps = 0;
    livesLostToBombs = 0;
    _fish.clear();
    bites.clear();
    _scoreMarks.clear();
    _schedule.reset(interval: config.spawnInterval);
    _pace.reset();
    _difficulty.reset(
      beltSpeed: config.beltSpeed,
      spawnInterval: config.spawnInterval,
    );
    playerX = startX;
    playerY = startY;
    _targetX = startX;
    _targetY = startY;
    playerSize = 1;
    growthStage = 0;
    hunger = 1;
    _nextSwapAt = double.infinity;
    _swapsStartedAt = 0;
    _warnUntil = -1;
    _currentUntil = -1;
    _pendingDirection = 0;
    _currentDirection = 0;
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
    _bigInARow = 0;
    begin();
  }

  bool pause() {
    if (!RoundTransitions.canPause(_status)) {
      return false;
    }
    _status = RoundStatus.paused;
    return true;
  }

  bool resume() {
    if (!RoundTransitions.canResume(_status)) {
      return false;
    }
    _status = RoundStatus.playing;
    return true;
  }

  /// Restores one life, once, while the swim is still on.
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

  /// Slows the reef for [seconds] of playing time. Does not stack.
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

  /// Back from game over with one life, once. The danger near the player is
  /// cleared and the belly refilled, so the second chance is a real one.
  bool continueOnce() {
    if (!RoundTransitions.canContinue(_status) || continueUsed) {
      return false;
    }
    continueUsed = true;
    lives = 1;
    hunger = 1;
    _fish.removeWhere((SwimFish fish) => !edible(fish) && fish.y > 0.2);
    _hurtUntil = elapsed + config.hurtGraceSeconds * 1.5;
    _status = RoundStatus.playing;
    return true;
  }

  /// Puts one fish at the top. Null when the swim is over or paused.
  ///
  /// [sizeFactor] is the size relative to the player. With none, the size is
  /// rolled: mostly smaller, sometimes bigger, more often bigger with time.
  SwimFish? spawn({
    ObjectColor? color,
    ObjectKind? kind,
    double? x,
    double y = -0.08,
    double? sizeFactor,
  }) {
    if (_status != RoundStatus.playing) {
      return null;
    }
    final ObjectKind resolvedKind = kind ?? _nextKind();
    final double factor = sizeFactor ?? _sizeFactor(resolvedKind);
    final double size = playerSize * factor;
    final double radius = playerRadius * factor.clamp(0.25, 3.0);
    final double drift = (_random.nextDouble() - 0.5) * 0.12;
    final SwimFish fish = SwimFish(
      id: _nextId,
      color: color ?? _nextColor(),
      kind: resolvedKind,
      x:
          x ??
          radius + _random.nextDouble() * max(0.0, 1 - 2 * radius).toDouble(),
      y: y,
      size: size,
      vx: resolvedKind == ObjectKind.bomb ? 0 : drift,
      speedFactor: resolvedKind == ObjectKind.bomb
          ? 0.75
          : 0.85 + _random.nextDouble() * 0.35,
      puffedSize: resolvedKind == ObjectKind.chameleon
          ? playerSize * 1.6
          : null,
    );
    _nextId += 1;
    _fish.add(fish);
    return fish;
  }

  /// Advances the swim by [dt] seconds.
  void tick(double dt) {
    bites.clear();
    if (_status != RoundStatus.playing || dt <= 0) {
      return;
    }
    if (_freezeLeft > 0) {
      _freezeLeft = max(0, _freezeLeft - dt);
      return;
    }
    elapsed += dt;
    final double intervalBefore = spawnInterval;
    final bool calm = elapsed >= _calmUntil && currentWarning == 0;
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
    _advanceCurrents();
    _movePlayer(dt);
    _moveFish(dt);
    _resolveContacts();
    if (isGameOver) {
      return;
    }
    _resolveExits();
    _digest(dt);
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

  /// Distance at which the player touches [fish], in screen widths.
  double contactDistance(SwimFish fish) =>
      (playerRadius + radiusOf(fish)) * 0.78;

  double _distanceTo(SwimFish fish) {
    final double dx = fish.x - playerX;
    final double dy = (fish.y - playerY) * aspect;
    return sqrt(dx * dx + dy * dy);
  }

  void _movePlayer(double dt) {
    final double push = currentDirection * config.currentStrength * dt;
    _targetX = (_targetX + push).clamp(playerRadius, 1 - playerRadius);
    final double dx = _targetX - playerX;
    final double dy = (_targetY - playerY) * aspect;
    final double distance = sqrt(dx * dx + dy * dy);
    final double reach = config.playerSpeed * dt;
    if (distance <= reach || distance == 0) {
      playerX = _targetX;
      playerY = _targetY;
    } else {
      playerX += dx / distance * reach;
      playerY += dy / distance * reach / aspect;
    }
    playerX = playerX.clamp(playerRadius, 1 - playerRadius);
  }

  void _moveFish(double dt) {
    final double scroll = beltSpeed;
    final double push = currentDirection * config.currentStrength;
    for (final SwimFish fish in _fish) {
      fish.y += scroll * fish.speedFactor * dt;
      fish.x += (fish.vx * speedMultiplier + push) * dt;
      if (fish.kind == ObjectKind.bomb) {
        // Jellyfish pulse side to side.
        fish.x += sin(elapsed * 2.2 + fish.id) * 0.05 * dt;
      }
      final double r = radiusOf(fish);
      if (fish.x < r && fish.vx < 0 || fish.x > 1 - r && fish.vx > 0) {
        fish.vx = -fish.vx;
      }
      fish.x = fish.x.clamp(r * 0.5, 1 - r * 0.5);
      final double? puffed = fish.puffedSize;
      if (puffed != null &&
          !fish.puffed &&
          fish.y >= config.chameleonSwitchAt) {
        fish.puffed = true;
        fish.size = max(puffed, playerSize * 1.4);
      }
    }
  }

  void _resolveContacts() {
    for (final SwimFish fish in List<SwimFish>.of(_fish)) {
      if (isGameOver) {
        return;
      }
      if (_distanceTo(fish) > contactDistance(fish)) {
        continue;
      }
      final BiteResult? bite = touch(fish);
      if (bite != null) {
        bites.add(bite);
      }
    }
  }

  /// Puts a fish right on the player, for the tutorial and for tests. The
  /// next [touch] or [tick] resolves it.
  SwimFish? spawnAtPlayer({
    ObjectColor? color,
    ObjectKind kind = ObjectKind.normal,
    double sizeFactor = 0.5,
  }) {
    return spawn(
      color: color,
      kind: kind,
      x: playerX,
      y: playerY,
      sizeFactor: sizeFactor,
    );
  }

  /// Resolves the player touching [fish]: eats it if it is edible, otherwise
  /// costs a life unless the player is still blinking from the last hit
  /// ([ignoreGrace] skips that check). Null when nothing happened.
  BiteResult? touch(SwimFish fish, {bool ignoreGrace = false}) {
    if (_status != RoundStatus.playing || !_fish.contains(fish)) {
      return null;
    }
    if (edible(fish)) {
      _fish.remove(fish);
      return _eat(fish);
    }
    if (invulnerable && !ignoreGrace) {
      return null;
    }
    _fish.remove(fish);
    _registerMistake(
      event: fish.kind == ObjectKind.bomb ? RoundEvent.bomb : null,
    );
    return BiteResult(verdict: BiteVerdict.hurt, fish: fish);
  }

  BiteResult _eat(SwimFish fish) {
    combo += 1;
    if (combo > bestCombo) {
      bestCombo = combo;
    }
    cleanStreak += 1;
    if (cleanStreak > bestCleanStreak) {
      bestCleanStreak = cleanStreak;
    }
    objectsSorted += 1;
    _sortedByColor[fish.color.index] += 1;
    var feverStarted = false;
    if (config.feverEvery > 0 && combo % config.feverEvery == 0) {
      _feverUntil = elapsed + config.feverSeconds;
      feversReached += 1;
      feverStarted = true;
    }
    final double ratio = fish.size / playerSize;
    final bool perfect = ratio >= config.perfectRatio;
    if (perfect) {
      perfectSorts += 1;
    }
    _pace.noteCorrect(perfect: perfect);
    if (fish.kind == ObjectKind.coin) {
      coinsCollected += 1;
    }
    hunger = min(1, hunger + config.hungerPerBite * (0.6 + ratio.clamp(0, 1)));
    final int stageBefore = growthStage;
    playerSize += fish.size * config.growthPerBite;
    growthStage = (log(playerSize) / ln2).floor();
    final int nextMultiplier = config.combos.multiplierFor(combo);
    var base = config.pointsPerCorrect + (perfect ? config.perfectBonus : 0);
    if (fish.kind == ObjectKind.wild) {
      base *= config.wildMultiplier;
    }
    if (ratio >= 1) {
      // A frenzy bite of something bigger than you.
      base *= 2;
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
    return BiteResult(
      verdict: BiteVerdict.ate,
      fish: fish,
      pointsAwarded: points,
      combo: combo,
      multiplier: nextMultiplier,
      perfect: perfect,
      milestone: milestone,
      feverStarted: feverStarted,
      grew: growthStage > stageBefore,
    );
  }

  void _resolveExits() {
    final List<SwimFish> gone = _fish
        .where((SwimFish fish) => fish.y > 1 + radiusOf(fish) * 2)
        .toList();
    for (final SwimFish fish in gone) {
      _fish.remove(fish);
      if (fish.kind == ObjectKind.bomb) {
        bombsDodged += 1;
        _pace.noteDodge();
        score += config.dodgePoints;
        lastEvent = RoundEvent.dodged;
        lastEventMilestone = false;
        lastEventPerfect = false;
        eventSerial += 1;
      }
    }
  }

  void _digest(double dt) {
    if (elapsed < config.safeOpeningSeconds) {
      return;
    }
    hunger -= dt / config.hungerSeconds;
    if (hunger <= 0) {
      hunger = 1;
      _registerMistake(starved: true);
    }
  }

  void _registerMistake({bool starved = false, RoundEvent? event}) {
    if (_status != RoundStatus.playing) {
      return;
    }
    combo = 0;
    cleanStreak = 0;
    lastEventMilestone = false;
    lastEventPerfect = false;
    _feverUntil = -1;
    mistakes += 1;
    _pace.noteMistake();
    if (starved) {
      livesLostToMisses += 1;
    } else if (event == RoundEvent.bomb) {
      livesLostToBombs += 1;
    } else {
      livesLostToWrongTaps += 1;
    }
    _hurtUntil = elapsed + config.hurtGraceSeconds;
    lives -= 1;
    if (lives <= 0) {
      lives = 0;
      _status = RoundStatus.gameOver;
      lastEvent = RoundEvent.gameOver;
    } else {
      lastEvent = event ?? (starved ? RoundEvent.miss : RoundEvent.wrong);
    }
    eventSerial += 1;
  }

  void _advanceCurrents() {
    if (!swapsActive) {
      return;
    }
    if (_pendingDirection != 0) {
      if (elapsed < _warnUntil) {
        return;
      }
      _currentDirection = _pendingDirection;
      _pendingDirection = 0;
      _currentUntil = elapsed + config.currentSeconds;
      swapSerial += 1;
      final double since = _pace.clock - _swapsStartedAt;
      _nextSwapAt =
          _pace.clock +
          max(config.minSwapGap, config.swapGap - config.swapGapShrink * since);
      return;
    }
    if (_pace.clock < _nextSwapAt ||
        elapsed < _calmUntil ||
        elapsed < _currentUntil) {
      return;
    }
    _pendingDirection = _random.nextBool() ? 1 : -1;
    _warnUntil = elapsed + config.swapWarningSeconds;
    swapWarningSerial += 1;
  }

  void _noteUnlocks() {
    for (final DifficultyStep step in _difficulty.fresh) {
      final String? key = noveltyKey(step);
      if (key != null) {
        lastUnlockKey = key;
        lastUnlockAnnounced = knownNovelties.add(key);
      }
      if (lastUnlockAnnounced &&
          (step.colors != null || step.wave != null || step.swaps)) {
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
        lastUnlock = RoundUnlock.swap;
        lastUnlockedKind = null;
        unlockSerial += 1;
        _swapsStartedAt = _pace.clock;
        _nextSwapAt = _pace.clock + config.firstSwapDelay;
      }
    }
  }

  /// Stable name of what [step] adds, such as `color_4` or `kind_bomb`, or
  /// null for a step that only changes speed or spawn gap.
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

  /// One fish, or a shoal of small fish of one species side by side.
  void _spawnWave() {
    final int most = wave;
    if (most <= 1 || _random.nextDouble() >= config.waveChance) {
      spawn();
      return;
    }
    final int count = 2 + _random.nextInt(most);
    final ObjectColor color = _nextColor();
    final double factor = 0.35 + _random.nextDouble() * 0.2;
    final double radius = playerRadius * factor;
    final double span = min(0.8, count * radius * 2.6);
    final double left =
        radius + _random.nextDouble() * max(0.0, 1 - 2 * radius - span);
    for (var i = 0; i < count; i++) {
      spawn(
        color: color,
        kind: ObjectKind.normal,
        x: left + (count == 1 ? 0 : span * i / (count - 1)),
        y: -0.08 - (i.isEven ? 0 : 0.04),
        sizeFactor: factor,
      );
    }
  }

  double _sizeFactor(ObjectKind kind) {
    switch (kind) {
      case ObjectKind.bomb:
        return 0.9;
      case ObjectKind.wild:
        return 0.7;
      case ObjectKind.coin:
        return 0.5 + _random.nextDouble() * 0.2;
      case ObjectKind.chameleon:
        return 0.5;
      case ObjectKind.normal:
        break;
    }
    final double chance = elapsed < config.safeOpeningSeconds
        ? 0
        : min(
                config.maxBigFishChance,
                config.bigFishChance + config.bigFishGrowth * _pace.clock,
              ) *
              // A struggling swimmer meets fewer big fish, most of all
              // right after a hit.
              min(1.0, _pace.pace) *
              (1 - 0.6 * _pace.relief);
    final bool big = _bigInARow < 2 && _random.nextDouble() < chance;
    if (big) {
      _bigInARow += 1;
      return 1.2 + _random.nextDouble() * 1.1;
    }
    _bigInARow = 0;
    return 0.35 + _random.nextDouble() * 0.55;
  }

  ObjectKind _nextKind() {
    final ObjectKind? forced = _forcedKind;
    if (forced != null) {
      _forcedKind = null;
      return forced;
    }
    if (_difficulty.unlocked.isEmpty) {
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
}
