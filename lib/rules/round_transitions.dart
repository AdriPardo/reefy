/// Whether the player is sorting, the belt is frozen, or the run is over.
enum RoundStatus { playing, paused, gameOver }

/// The only status jumps a round may take.
///
/// Restart is a reset to a new playing round, not a jump. Continuing after
/// game over is the single return path, and only through the round method
/// that spends the one continue.
abstract final class RoundTransitions {
  static bool canPause(RoundStatus from) => from == RoundStatus.playing;

  static bool canResume(RoundStatus from) => from == RoundStatus.paused;

  static bool canEnd(RoundStatus from) => from == RoundStatus.playing;

  static bool canContinue(RoundStatus from) => from == RoundStatus.gameOver;
}
