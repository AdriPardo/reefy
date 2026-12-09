import 'dart:async';
import 'dart:io';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'package:reefy/core/firebase_config.dart';
import 'package:reefy/services/firebase_bootstrap.dart';
import 'package:reefy/services/analytics.dart';

/// Where consented events go. A seam so tests do not touch Firebase.
abstract interface class AnalyticsSink {
  Future<void> start();
  Future<void> setEnabled(bool enabled);
  Future<void> send(String name, Map<String, Object> parameters);
}

/// Firebase Analytics, started only after the player says yes.
///
/// Collection is off by default in Info.plist and AndroidManifest.xml, so
/// Firebase sends nothing before [setEnabled] turns it on. Ad storage, ad user
/// data, and ad personalization stay denied: the game has no ads.
class FirebaseAnalyticsSink implements AnalyticsSink {
  FirebaseAnalyticsSink(this.options);

  final FirebaseOptions options;
  FirebaseAnalytics? _analytics;
  Future<void>? _starting;

  /// The options for this platform, or null when Firebase is not configured
  /// or the platform is not iOS or Android.
  static FirebaseOptions? optionsForPlatform() {
    if (kIsWeb) {
      return null;
    }
    if (Platform.isIOS) {
      return FirebaseConfig.ios.options;
    }
    if (Platform.isAndroid) {
      return FirebaseConfig.android.options;
    }
    return null;
  }

  @override
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    await FirebaseBootstrap.ensure(options);
    final FirebaseAnalytics analytics = FirebaseAnalytics.instance;
    await analytics.setConsent(
      analyticsStorageConsentGranted: true,
      adStorageConsentGranted: false,
      adUserDataConsentGranted: false,
      adPersonalizationSignalsConsentGranted: false,
    );
    _analytics = analytics;
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (enabled) {
      await start();
    }
    await _analytics?.setAnalyticsCollectionEnabled(enabled);
  }

  @override
  Future<void> send(String name, Map<String, Object> parameters) async {
    await _analytics?.logEvent(name: name, parameters: parameters);
  }
}

/// Sends events to a sink only while the player has allowed it.
///
/// Every event still reaches [local] (the debug logger in debug builds).
/// Before the answer is known, and after a no, nothing leaves the device.
class ConsentedAnalytics implements Analytics {
  ConsentedAnalytics({Analytics? local, this.sink})
    : local = local ?? const NoOpAnalytics();

  final Analytics local;
  final AnalyticsSink? sink;
  bool _allowed = false;

  /// True when there is somewhere to send events, so asking makes sense.
  bool get available => sink != null;

  bool get allowed => _allowed;

  /// Applies the player's answer. Safe to call more than once.
  Future<void> setAllowed(bool allowed) async {
    _allowed = allowed;
    final AnalyticsSink? target = sink;
    if (target == null) {
      return;
    }
    try {
      await target.setEnabled(allowed);
    } on Object catch (error) {
      // A broken config must not break the game. Stay local-only.
      _allowed = false;
      debugPrint('analytics disabled: $error');
    }
  }

  @override
  void track(AnalyticsEvent event) {
    local.track(event);
    final AnalyticsSink? target = sink;
    if (!_allowed || target == null) {
      return;
    }
    unawaited(
      target.send(event.name, event.parameters).catchError((Object error) {
        debugPrint('analytics send failed: $error');
      }),
    );
  }
}
