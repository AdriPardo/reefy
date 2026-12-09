import 'dart:async';

/// One local notification to leave on the phone.
class LocalNote {
  const LocalNote({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    this.route,
  });

  final int id;

  /// Local time to show it.
  final DateTime at;
  final String title;
  final String body;

  /// Screen a tap opens (`rankings`, `missions`), or null for the menu.
  final String? route;
}

/// The phone's notification system: the permission, local reminders and
/// Firebase Cloud Messaging.
///
/// The game talks to this seam only. Tests and desktop builds use
/// [NoPushPlatform], which does nothing.
abstract class PushPlatform {
  /// True when this build can show notifications at all.
  bool get available;

  /// Starts the plugins. Never shows the system permission prompt.
  Future<void> start();

  /// Shows the system prompt (iOS, Android 13+). True when allowed.
  Future<bool> requestPermission();

  /// Replaces every reminder left earlier with [notes]. [channelName] is the
  /// Android channel's name in the player's language.
  Future<void> schedule(List<LocalNote> notes, {required String channelName});

  /// Removes reminders that have not fired yet.
  Future<void> cancelScheduled();

  /// This install's Cloud Messaging address (its Firebase Installation ID),
  /// or null without one.
  Future<String?> token();

  /// New tokens after the first. Cloud Messaging rotates them now and then.
  Stream<String> get tokenRefresh;

  /// Follows or leaves the broadcast topics: `all` and `lang_<language>`.
  /// The Firebase console can send news to them.
  Future<void> setTopics({required bool subscribed, required String language});

  /// Routes from notifications the player tapped, including the one that
  /// launched the app.
  Stream<String?> get opened;
}

/// Does nothing. Used in tests and where Firebase is not configured.
class NoPushPlatform implements PushPlatform {
  NoPushPlatform();

  final StreamController<String?> _opened =
      StreamController<String?>.broadcast();

  @override
  bool get available => false;

  @override
  Future<void> start() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule(
    List<LocalNote> notes, {
    required String channelName,
  }) async {}

  @override
  Future<void> cancelScheduled() async {}

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefresh => const Stream<String>.empty();

  @override
  Future<void> setTopics({
    required bool subscribed,
    required String language,
  }) async {}

  @override
  Stream<String?> get opened => _opened.stream;
}
