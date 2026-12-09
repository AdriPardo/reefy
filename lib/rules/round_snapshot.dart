import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round_event.dart';

/// Immutable view of the numbers the HUD, pause, and game-over panel read.
class RoundSnapshot {
  const RoundSnapshot({
    required this.score,
    required this.lives,
    required this.startingLives,
    required this.isGameOver,
    this.combo = 0,
    this.multiplier = 1,
    this.isPaused = false,
    this.milestonesReached = 0,
    this.eventSerial = 0,
    this.lastEvent = RoundEvent.none,
    this.lastEventMilestone = false,
    this.lastEventPerfect = false,
    this.slowMotion = false,
    this.difficultyStep = 0,
    this.fever = false,
    this.activeColors = 3,
    this.lanes = 1,
    this.unlockSerial = 0,
    this.lastUnlock = RoundUnlock.none,
    this.lastUnlockedKind,
    this.nextMilestone,
    this.swapSerial = 0,
    this.swapWarningSerial = 0,
    this.lastUnlockKey,
    this.lastUnlockAnnounced = false,
  });

  final int score;
  final int lives;
  final int startingLives;
  final bool isGameOver;
  final int combo;
  final int multiplier;
  final bool isPaused;

  /// How many combo milestones this round has crossed. The shell uses the
  /// increase to play feedback once, without waiting on an animation.
  final int milestonesReached;
  final int eventSerial;
  final RoundEvent lastEvent;
  final bool lastEventMilestone;
  final bool lastEventPerfect;
  final bool slowMotion;
  final int difficultyStep;
  final bool fever;
  final int activeColors;
  final int lanes;
  final int unlockSerial;
  final RoundUnlock lastUnlock;
  final ObjectKind? lastUnlockedKind;

  /// Combo length of the next multiplier step, or null at the top.
  final int? nextMilestone;

  /// Rises each time two containers trade places.
  final int swapSerial;

  /// Rises each time a swap is announced.
  final int swapWarningSerial;

  /// Name of the latest unlock, such as `color_4`.
  final String? lastUnlockKey;

  /// True when the latest unlock is new to the player and gets a banner.
  final bool lastUnlockAnnounced;

  @override
  bool operator ==(Object other) {
    return other is RoundSnapshot &&
        other.score == score &&
        other.lives == lives &&
        other.startingLives == startingLives &&
        other.isGameOver == isGameOver &&
        other.combo == combo &&
        other.multiplier == multiplier &&
        other.isPaused == isPaused &&
        other.milestonesReached == milestonesReached &&
        other.eventSerial == eventSerial &&
        other.lastEvent == lastEvent &&
        other.lastEventMilestone == lastEventMilestone &&
        other.lastEventPerfect == lastEventPerfect &&
        other.slowMotion == slowMotion &&
        other.difficultyStep == difficultyStep &&
        other.fever == fever &&
        other.activeColors == activeColors &&
        other.lanes == lanes &&
        other.unlockSerial == unlockSerial &&
        other.lastUnlock == lastUnlock &&
        other.lastUnlockedKind == lastUnlockedKind &&
        other.nextMilestone == nextMilestone &&
        other.swapSerial == swapSerial &&
        other.swapWarningSerial == swapWarningSerial &&
        other.lastUnlockKey == lastUnlockKey &&
        other.lastUnlockAnnounced == lastUnlockAnnounced;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    score,
    lives,
    startingLives,
    isGameOver,
    combo,
    multiplier,
    isPaused,
    milestonesReached,
    eventSerial,
    lastEvent,
    lastEventMilestone,
    lastEventPerfect,
    slowMotion,
    difficultyStep,
    fever,
    activeColors,
    lanes,
    unlockSerial,
    lastUnlock,
    lastUnlockedKind,
    nextMilestone,
    swapSerial,
    swapWarningSerial,
    lastUnlockKey,
    lastUnlockAnnounced,
  ]);
}
