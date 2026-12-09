import 'package:firebase_core/firebase_core.dart';

/// Starts the default Firebase app once, however many services ask.
///
/// Analytics and the online features both need it, and may ask at the same
/// time, so they share one future instead of checking `Firebase.apps`.
abstract final class FirebaseBootstrap {
  static Future<FirebaseApp>? _starting;

  static Future<FirebaseApp> ensure(FirebaseOptions options) {
    return _starting ??= _start(options).catchError((Object error) {
      _starting = null;
      throw error;
    });
  }

  static Future<FirebaseApp> _start(FirebaseOptions options) async {
    if (Firebase.apps.isNotEmpty) {
      return Firebase.app();
    }
    return Firebase.initializeApp(options: options);
  }
}
