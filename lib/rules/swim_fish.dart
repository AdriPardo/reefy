import 'package:reefy/rules/object_color.dart';

/// One fish in the reef.
///
/// [x] is a fraction of the screen width, [y] a fraction of the screen
/// height (0 at the top, 1 at the bottom). Fish drift down as the player
/// swims forward. [size] uses the same scale as the player's size, so a fish
/// is edible when its size is below the player's.
class SwimFish {
  SwimFish({
    required this.id,
    required this.color,
    required this.kind,
    required this.x,
    required this.y,
    required this.size,
    this.vx = 0,
    this.speedFactor = 1,
    this.puffedSize,
  });

  final int id;
  final ObjectColor color;
  final ObjectKind kind;
  double x;
  double y;
  double size;
  double vx;

  /// Own speed relative to the scroll: some fish dawdle, some dart.
  final double speedFactor;

  /// Pufferfish only: the size it reaches once it puffs up.
  final double? puffedSize;

  /// True once a pufferfish has puffed up.
  bool puffed = false;

  /// Size relative to a player of [playerSize].
  double ratio(double playerSize) => size / playerSize;
}

/// What touching a fish did.
enum BiteVerdict { ate, hurt }

/// One contact between the player and a fish.
class BiteResult {
  const BiteResult({
    required this.verdict,
    required this.fish,
    this.pointsAwarded = 0,
    this.combo = 0,
    this.multiplier = 1,
    this.perfect = false,
    this.milestone = false,
    this.feverStarted = false,
    this.grew = false,
  });

  final BiteVerdict verdict;
  final SwimFish fish;
  final int pointsAwarded;
  final int combo;
  final int multiplier;

  /// A big bite: the fish was nearly the player's size.
  final bool perfect;
  final bool milestone;
  final bool feverStarted;

  /// The bite pushed the player into the next growth stage.
  final bool grew;
}
