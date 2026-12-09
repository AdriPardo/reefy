import 'package:flutter/foundation.dart';

/// One analytics event. Fields that do not apply to the event stay null.
class AnalyticsEvent {
  const AnalyticsEvent({
    required this.name,
    this.score,
    this.durationSeconds,
    this.difficultyStep,
    this.mistakes,
    this.mode,
    this.rewardType,
    this.level,
  });

  static const String sessionStarted = 'session_started';
  static const String gameStarted = 'game_started';
  static const String gameFinished = 'game_finished';
  static const String comboReached = 'combo_reached';
  static const String challengeCompleted = 'challenge_completed';
  static const String rewardClaimed = 'reward_claimed';
  static const String tutorialCompleted = 'tutorial_completed';
  static const String levelUp = 'level_up';
  static const String missionClaimed = 'mission_claimed';
  static const String boosterBought = 'booster_bought';
  static const String cosmeticBought = 'cosmetic_bought';
  static const String analyticsAllowed = 'analytics_allowed';
  static const String notificationsAllowed = 'notifications_allowed';
  static const String notificationsDenied = 'notifications_denied';
  static const String notificationOpened = 'notification_opened';
  // Firebase reserves `ad_impression`, so this one has its own name.
  static const String adImpression = 'ad_shown';
  static const String adRewardCompleted = 'ad_reward_completed';
  static const String purchaseStarted = 'purchase_started';
  static const String purchaseCompleted = 'purchase_completed';

  final String name;
  final int? score;
  final double? durationSeconds;
  final int? difficultyStep;
  final int? mistakes;
  final String? mode;
  final String? rewardType;
  final int? level;

  /// Fields that apply, by their snake_case name. No personal data.
  Map<String, Object> get parameters => <String, Object>{
    'score': ?score,
    if (durationSeconds != null)
      'duration_seconds': (durationSeconds! * 10).round() / 10,
    'difficulty_step': ?difficultyStep,
    'mistakes': ?mistakes,
    'mode': ?mode,
    'reward_type': ?rewardType,
    'level': ?level,
  };
}

/// Leaf interface. Game rules do not import this, and this file does not
/// import an analytics vendor.
abstract interface class Analytics {
  void track(AnalyticsEvent event);
}

class NoOpAnalytics implements Analytics {
  const NoOpAnalytics();

  @override
  void track(AnalyticsEvent event) {}
}

/// Records events in memory and prints the name. There is no network call.
class DebugAnalytics implements Analytics {
  final List<AnalyticsEvent> events = <AnalyticsEvent>[];

  @override
  void track(AnalyticsEvent event) {
    events.add(event);
    debugPrint('analytics ${event.name}');
  }
}

/// The local logger for this build mode. Nothing here leaves the device.
Analytics createLocalAnalytics() {
  if (kReleaseMode) {
    return const NoOpAnalytics();
  }
  return DebugAnalytics();
}
