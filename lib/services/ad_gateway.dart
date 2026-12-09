import 'package:flutter/foundation.dart';

import 'package:reefy/services/analytics.dart';

/// Shows ads. The shell listens to it so rewarded buttons appear only when a
/// video is actually loaded.
///
/// [LocalAdGateway] is the offline double: tests, desktop, and builds with
/// ads switched off. [completeRewarded] is false for normal play, so a
/// rewarded placement never completes on its own and no fake ad is shown.
abstract interface class AdGateway implements Listenable {
  /// True when a rewarded video can be shown right now.
  bool get offersRewardedPlacements;

  /// True when the ad consent rules say this player needs a way to change
  /// their choice (GDPR). Settings shows the privacy entry when it is true.
  bool get privacyOptionsRequired;

  /// Runs the consent flow (UMP form if needed, then ATT on iOS), starts the
  /// ads SDK and preloads ads. Safe to call many times; later calls wait for
  /// the first one.
  Future<void> start();

  /// True when starting would show a consent prompt: the UMP form is still
  /// required, or (iOS) the ATT question was never answered.
  Future<bool> consentUndecided();

  /// Opens the UMP privacy options form so the player can change consent.
  Future<void> showPrivacyOptions();

  /// Shows a rewarded video. True only when the player earned the reward.
  Future<bool> showRewarded({required String rewardType});

  /// Shows an interstitial and completes when it is closed. True if shown.
  Future<bool> showInterstitial();
}

class LocalAdGateway extends ChangeNotifier implements AdGateway {
  LocalAdGateway({Analytics? analytics, this.completeRewarded = false})
    : _analytics = analytics ?? const NoOpAnalytics();

  final Analytics _analytics;
  final bool completeRewarded;
  final List<String> shown = <String>[];
  int starts = 0;

  @override
  bool get offersRewardedPlacements => completeRewarded;

  @override
  bool get privacyOptionsRequired => false;

  @override
  Future<void> start() async {
    starts += 1;
  }

  @override
  Future<bool> consentUndecided() async => false;

  @override
  Future<void> showPrivacyOptions() async {}

  @override
  Future<bool> showRewarded({required String rewardType}) async {
    shown.add('rewarded:$rewardType');
    _analytics.track(
      AnalyticsEvent(name: AnalyticsEvent.adImpression, rewardType: rewardType),
    );
    if (!completeRewarded) {
      return false;
    }
    _analytics.track(
      AnalyticsEvent(
        name: AnalyticsEvent.adRewardCompleted,
        rewardType: rewardType,
      ),
    );
    return true;
  }

  @override
  Future<bool> showInterstitial() async {
    shown.add('interstitial');
    _analytics.track(const AnalyticsEvent(name: AnalyticsEvent.adImpression));
    return true;
  }
}
