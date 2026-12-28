import 'dart:async';
import 'dart:io';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'package:reefy/core/ad_config.dart';
import 'package:reefy/services/ad_gateway.dart';
import 'package:reefy/services/analytics.dart';

/// AdMob on Android and iOS: one rewarded video and one interstitial kept
/// preloaded, behind Google's UMP consent and Apple's ATT prompt.
///
/// Nothing is requested before [start] finishes the consent flow. A failed
/// load retries later with a growing delay, so a phone with no network just
/// shows no ad buttons.
class AdMobGateway extends ChangeNotifier implements AdGateway {
  AdMobGateway({Analytics? analytics, this.onFullScreenChanged})
    : _analytics = analytics ?? const NoOpAnalytics();

  final Analytics _analytics;

  /// Called with true while an ad covers the game and false when it closes,
  /// so the shell can mute music.
  final void Function(bool showing)? onFullScreenChanged;

  Future<void>? _starting;
  bool _canRequest = false;
  bool _privacyRequired = false;
  bool _disposed = false;

  RewardedAd? _rewarded;
  bool _loadingRewarded = false;
  int _rewardedFailures = 0;
  Timer? _rewardedRetry;

  InterstitialAd? _interstitial;
  bool _loadingInterstitial = false;
  int _interstitialFailures = 0;
  Timer? _interstitialRetry;

  @override
  bool get offersRewardedPlacements => _rewarded != null;

  @override
  bool get privacyOptionsRequired => _privacyRequired;

  @override
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    if (!AdConfig.ready) {
      return;
    }
    try {
      await _gatherConsent();
      await _requestTracking();
      _canRequest = await ConsentInformation.instance.canRequestAds();
      _privacyRequired =
          await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
      if (!_canRequest) {
        _notify();
        return;
      }
      await MobileAds.instance.initialize();
      await MobileAds.instance.updateRequestConfiguration(
        // A casual game rated for everyone. Keep the creatives family safe.
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg),
      );
      _loadRewarded();
      _loadInterstitial();
      _notify();
    } on Object catch (error) {
      debugPrint('Ads unavailable: $error');
    }
  }

  @override
  Future<bool> consentUndecided() async {
    if (!AdConfig.ready) {
      return false;
    }
    try {
      await _updateConsentInfo();
      final ConsentStatus status = await ConsentInformation.instance
          .getConsentStatus();
      if (status == ConsentStatus.required) {
        return true;
      }
      if (Platform.isIOS) {
        return await AppTrackingTransparency.trackingAuthorizationStatus ==
            TrackingStatus.notDetermined;
      }
      return false;
    } on Object catch (error) {
      debugPrint('Consent status unavailable: $error');
      return false;
    }
  }

  Future<void> _updateConsentInfo() {
    final Completer<void> updated = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => updated.complete(),
      (FormError error) {
        debugPrint('UMP update failed: ${error.message}');
        updated.complete();
      },
    );
    return updated.future;
  }

  /// Refreshes consent info and shows the GDPR form only where it is
  /// required (EEA, UK, Switzerland) and not answered yet.
  Future<void> _gatherConsent() async {
    await _updateConsentInfo();
    final Completer<void> shown = Completer<void>();
    await ConsentForm.loadAndShowConsentFormIfRequired((FormError? error) {
      if (error != null) {
        debugPrint('UMP form failed: ${error.message}');
      }
      shown.complete();
    });
    await shown.future;
  }

  /// Asks Apple's tracking question once. If the UMP form already showed it
  /// (IDFA message set up in AdMob), the status is decided and this is a
  /// no-op.
  Future<void> _requestTracking() async {
    if (!Platform.isIOS) {
      return;
    }
    try {
      final TrackingStatus status =
          await AppTrackingTransparency.trackingAuthorizationStatus;
      if (status == TrackingStatus.notDetermined) {
        // Apple asks to wait until the app is active before prompting.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await AppTrackingTransparency.requestTrackingAuthorization();
      }
    } on Object catch (error) {
      debugPrint('ATT unavailable: $error');
    }
  }

  @override
  Future<void> showPrivacyOptions() async {
    final Completer<void> done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((FormError? error) {
      if (error != null) {
        debugPrint('UMP privacy form failed: ${error.message}');
      }
      done.complete();
    });
    await done.future;
    _canRequest = await ConsentInformation.instance.canRequestAds();
    if (_canRequest) {
      _loadRewarded();
      _loadInterstitial();
    }
    _notify();
  }

  void _loadRewarded() {
    if (!_canRequest || _rewarded != null || _loadingRewarded || _disposed) {
      return;
    }
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: AdConfig.rewardedUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (RewardedAd ad) {
          _loadingRewarded = false;
          _rewardedFailures = 0;
          if (_disposed) {
            ad.dispose();
            return;
          }
          _rewarded = ad;
          _notify();
        },
        onAdFailedToLoad: (LoadAdError error) {
          _loadingRewarded = false;
          _rewardedFailures += 1;
          debugPrint('Rewarded load failed: ${error.message}');
          _rewardedRetry?.cancel();
          _rewardedRetry = Timer(_backoff(_rewardedFailures), _loadRewarded);
        },
      ),
    );
  }

  void _loadInterstitial() {
    if (!_canRequest ||
        _interstitial != null ||
        _loadingInterstitial ||
        _disposed) {
      return;
    }
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (InterstitialAd ad) {
          _loadingInterstitial = false;
          _interstitialFailures = 0;
          if (_disposed) {
            ad.dispose();
            return;
          }
          _interstitial = ad;
        },
        onAdFailedToLoad: (LoadAdError error) {
          _loadingInterstitial = false;
          _interstitialFailures += 1;
          debugPrint('Interstitial load failed: ${error.message}');
          _interstitialRetry?.cancel();
          _interstitialRetry = Timer(
            _backoff(_interstitialFailures),
            _loadInterstitial,
          );
        },
      ),
    );
  }

  /// 30 s, 60 s, 120 s ... capped at 10 minutes.
  static Duration _backoff(int failures) {
    final int seconds = 30 * (1 << (failures - 1).clamp(0, 5));
    return Duration(seconds: seconds.clamp(30, 600));
  }

  @override
  Future<bool> showRewarded({required String rewardType}) async {
    final RewardedAd? ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return false;
    }
    _rewarded = null;
    _notify();
    bool earned = false;
    final Completer<bool> closed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (RewardedAd ad) {
        onFullScreenChanged?.call(true);
        _analytics.track(
          AnalyticsEvent(
            name: AnalyticsEvent.adImpression,
            rewardType: rewardType,
          ),
        );
      },
      onAdDismissedFullScreenContent: (RewardedAd ad) {
        onFullScreenChanged?.call(false);
        ad.dispose();
        _loadRewarded();
        if (!closed.isCompleted) {
          closed.complete(earned);
        }
      },
      onAdFailedToShowFullScreenContent: (RewardedAd ad, AdError error) {
        debugPrint('Rewarded show failed: ${error.message}');
        onFullScreenChanged?.call(false);
        ad.dispose();
        _loadRewarded();
        if (!closed.isCompleted) {
          closed.complete(false);
        }
      },
    );
    await ad.show(
      onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
        earned = true;
      },
    );
    final bool result = await closed.future;
    if (result) {
      _analytics.track(
        AnalyticsEvent(
          name: AnalyticsEvent.adRewardCompleted,
          rewardType: rewardType,
        ),
      );
    }
    return result;
  }

  @override
  Future<bool> showInterstitial() async {
    final InterstitialAd? ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return false;
    }
    _interstitial = null;
    final Completer<bool> closed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (InterstitialAd ad) {
        onFullScreenChanged?.call(true);
        _analytics.track(
          const AnalyticsEvent(name: AnalyticsEvent.adImpression),
        );
      },
      onAdDismissedFullScreenContent: (InterstitialAd ad) {
        onFullScreenChanged?.call(false);
        ad.dispose();
        _loadInterstitial();
        if (!closed.isCompleted) {
          closed.complete(true);
        }
      },
      onAdFailedToShowFullScreenContent: (InterstitialAd ad, AdError error) {
        debugPrint('Interstitial show failed: ${error.message}');
        onFullScreenChanged?.call(false);
        ad.dispose();
        _loadInterstitial();
        if (!closed.isCompleted) {
          closed.complete(false);
        }
      },
    );
    await ad.show();
    return closed.future;
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _rewardedRetry?.cancel();
    _interstitialRetry?.cancel();
    _rewarded?.dispose();
    _interstitial?.dispose();
    super.dispose();
  }
}
