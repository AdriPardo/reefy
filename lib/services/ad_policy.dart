/// When an ad is allowed. This is pure data. It does not show anything.
class AdPolicy {
  const AdPolicy({
    this.interstitialEveryRounds = 2,
    this.minSecondsBetweenInterstitials = 0,
    this.graceRounds = 0,
  }) : assert(
         interstitialEveryRounds > 0,
         'interstitialEveryRounds must be positive',
       );

  /// What the store build uses: at most one interstitial every 3 rounds and
  /// every 3 minutes, none in a new player's first 5 rounds, and none right
  /// after the player chose to watch a rewarded video.
  static const AdPolicy store = AdPolicy(
    interstitialEveryRounds: 3,
    minSecondsBetweenInterstitials: 180,
    graceRounds: 5,
  );

  /// Finished rounds required since the previous interstitial.
  final int interstitialEveryRounds;

  /// Seconds required since the previous interstitial. 0 turns it off.
  final int minSecondsBetweenInterstitials;

  /// Lifetime rounds a new player gets with no interstitial at all.
  final int graceRounds;

  /// Rewarded placements are opt-in and never run while a round is in progress.
  bool allowRewarded({required bool optedIn, required bool duringRound}) {
    return optedIn && !duringRound;
  }

  /// Interstitials only between rounds, never at cold start, never during a
  /// round, never twice in a row, and never inside the frequency cap.
  /// [adsRemoved] hides them. Rewarded placements stay optional.
  bool allowInterstitial({
    required bool duringRound,
    required bool betweenRounds,
    required bool coldStart,
    required bool previousWasInterstitial,
    required int roundsSinceInterstitial,
    required bool adsRemoved,
    double? secondsSinceInterstitial,
    int? lifetimeRounds,
    bool watchedRewarded = false,
  }) {
    if (adsRemoved || coldStart || duringRound || !betweenRounds) {
      return false;
    }
    if (watchedRewarded) {
      return false;
    }
    if (lifetimeRounds != null && lifetimeRounds < graceRounds) {
      return false;
    }
    if (secondsSinceInterstitial != null &&
        secondsSinceInterstitial < minSecondsBetweenInterstitials) {
      return false;
    }
    if (previousWasInterstitial) {
      return false;
    }
    if (roundsSinceInterstitial < interstitialEveryRounds) {
      return false;
    }
    return true;
  }
}

/// Counts the gaps the policy reads. The shell updates it. The round does not.
class AdSession {
  bool coldStart = true;
  bool duringRound = false;
  bool previousWasInterstitial = false;
  int roundsSinceInterstitial = 0;
  DateTime? lastInterstitialAt;

  /// Set when the player watched a rewarded video since the round ended.
  bool watchedRewardedThisBreak = false;

  void noteRoundStarted() {
    coldStart = false;
    duringRound = true;
    watchedRewardedThisBreak = false;
  }

  void noteRewardedWatched() {
    watchedRewardedThisBreak = true;
  }

  void noteRoundFinished() {
    duringRound = false;
    roundsSinceInterstitial += 1;
  }

  /// Asks the policy and, when allowed, records one interstitial.
  ///
  /// A denied between-rounds opportunity clears the back-to-back flag so the
  /// following gap can qualify. Cold start and mid-round calls do not.
  bool considerInterstitial({
    required AdPolicy policy,
    required bool adsRemoved,
    required void Function() record,
    int? lifetimeRounds,
    DateTime? now,
  }) {
    final bool betweenRounds = !duringRound;
    final DateTime? last = lastInterstitialAt;
    final double? sinceLast = now == null || last == null
        ? null
        : now.difference(last).inMilliseconds / 1000;
    final bool allowed = policy.allowInterstitial(
      duringRound: duringRound,
      betweenRounds: betweenRounds,
      coldStart: coldStart,
      previousWasInterstitial: previousWasInterstitial,
      roundsSinceInterstitial: roundsSinceInterstitial,
      adsRemoved: adsRemoved,
      secondsSinceInterstitial: sinceLast,
      lifetimeRounds: lifetimeRounds,
      watchedRewarded: watchedRewardedThisBreak,
    );
    if (!allowed) {
      if (!coldStart && betweenRounds) {
        previousWasInterstitial = false;
      }
      return false;
    }
    previousWasInterstitial = true;
    roundsSinceInterstitial = 0;
    lastInterstitialAt = now ?? lastInterstitialAt;
    record();
    return true;
  }
}
