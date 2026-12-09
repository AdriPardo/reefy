import 'package:reefy/rules/object_color.dart';

/// What a container press did to the lead object.
enum ClassificationVerdict {
  /// The lead object matched the container (or was wild).
  correct,

  /// The lead object did not match, or it was a bomb. It still leaves the belt.
  wrong,

  /// No lead object, or the round is already over.
  ignored,
}

/// Outcome of one classification attempt.
class ClassificationResult {
  const ClassificationResult({
    required this.verdict,
    required this.pointsAwarded,
    required this.score,
    required this.lives,
    required this.roundEnded,
    this.combo = 0,
    this.multiplier = 1,
    this.milestone = false,
    this.perfect = false,
    this.kind = ObjectKind.normal,
    this.feverStarted = false,
    this.lane = 0,
    this.position = 0,
  });

  const ClassificationResult.ignored({
    required this.score,
    required this.lives,
    required this.roundEnded,
  }) : verdict = ClassificationVerdict.ignored,
       pointsAwarded = 0,
       combo = 0,
       multiplier = 1,
       milestone = false,
       perfect = false,
       kind = ObjectKind.normal,
       feverStarted = false,
       lane = 0,
       position = 0;

  final ClassificationVerdict verdict;
  final int pointsAwarded;
  final int score;
  final int lives;
  final bool roundEnded;
  final int combo;
  final int multiplier;

  /// True when this correct sort landed on a configured combo milestone.
  final bool milestone;

  /// True when the sort happened in the last stretch of the belt.
  final bool perfect;

  /// The kind of object that was classified.
  final ObjectKind kind;

  /// True when this sort started a fever.
  final bool feverStarted;

  /// Where the object was when it left the belt, for presentation.
  final int lane;
  final double position;
}
