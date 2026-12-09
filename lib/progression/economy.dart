import 'dart:math' as math;

/// Coins earned from a finished round. Challenges pay their own amounts.
///
/// Scores grow faster than linearly in a long round (multiplier and fever),
/// so coins follow the square root of the score: a longer round still pays
/// more, but not quadratically more. A capped maximum keeps the shop prices
/// meaningful.
///
/// | score   | coins |
/// |---------|-------|
/// | 100     | 3     |
/// | 1,000   | 5     |
/// | 6,000   | 11    |
/// | 20,000  | 19    |
/// | 50,000  | 29    |
/// | 150,000 | 50    |
///
/// Coins never change belt speed, points, or lives.
class EconomyConfig {
  const EconomyConfig({
    this.finishedRoundCoins = 2,
    this.sqrtDivisor = 8,
    this.maxRoundCoins = 50,
  });

  final int finishedRoundCoins;

  /// Extra coins equal `sqrt(score) ~/ sqrtDivisor`. Zero disables the extra.
  final int sqrtDivisor;

  /// Most coins one round can pay, before coin objects and rewards.
  final int maxRoundCoins;

  int coinsForRound(int score) {
    final int safeScore = score < 0 ? 0 : score;
    final int extra = sqrtDivisor <= 0
        ? 0
        : (math.sqrt(safeScore) / sqrtDivisor).floor();
    return math.min(finishedRoundCoins + extra, maxRoundCoins);
  }
}
