import 'dart:async';
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:reefy/notifications/push_platform.dart';
import 'package:reefy/services/firebase_bootstrap.dart';

/// Android channel for reminders and league news. Cloud Messaging uses it
/// too (see `default_notification_channel_id` in AndroidManifest.xml).
const String reminderChannelId = 'reefy_reminders';

/// Local reminders through flutter_local_notifications, server pushes through
/// Firebase Cloud Messaging.
///
/// Nothing here asks for permission on its own. Cloud Messaging auto-init is
/// off in both native configs, so no token exists until the player says yes.
class FirebasePushPlatform implements PushPlatform {
  FirebasePushPlatform(this._options);

  final FirebaseOptions _options;

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  final StreamController<String?> _opened =
      StreamController<String?>.broadcast();

  Future<void>? _starting;

  @override
  bool get available => true;

  @override
  Stream<String?> get opened => _opened.stream;

  @override
  Future<void> start() => _starting ??= _start().catchError((Object error) {
    _starting = null;
    debugPrint('Notifications did not start: $error');
  });

  Future<void> _start() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _opened.add(response.payload);
      },
    );
    final NotificationAppLaunchDetails? launch = await _local
        .getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _opened.add(launch!.notificationResponse?.payload);
    }

    await FirebaseBootstrap.ensure(_options);
    final FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      sound: true,
    );
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _opened.add(message.data['route'] as String?);
    });
    final RemoteMessage? initial = await messaging.getInitialMessage();
    if (initial != null) {
      _opened.add(initial.data['route'] as String?);
    }
  }

  @override
  Future<bool> requestPermission() async {
    await start();
    try {
      final NotificationSettings settings = await FirebaseMessaging.instance
          .requestPermission();
      final bool allowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (allowed) {
        await FirebaseMessaging.instance.setAutoInitEnabled(true);
      }
      return allowed;
    } on Object catch (error) {
      debugPrint('Notification permission failed: $error');
      return false;
    }
  }

  @override
  Future<void> schedule(
    List<LocalNote> notes, {
    required String channelName,
  }) async {
    await start();
    try {
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            AndroidNotificationChannel(reminderChannelId, channelName),
          );
      await _local.cancelAllPendingNotifications();
      final NotificationDetails details = NotificationDetails(
        android: AndroidNotificationDetails(
          reminderChannelId,
          channelName,
          icon: 'ic_notification',
          color: Color(0xFFFFC83D),
        ),
        iOS: const DarwinNotificationDetails(),
      );
      for (final LocalNote note in notes) {
        // An absolute instant in UTC: the time zone database is not needed,
        // and the plan is rebuilt each time the player leaves anyway.
        await _local.zonedSchedule(
          id: note.id,
          scheduledDate: tz.TZDateTime.from(note.at.toUtc(), tz.UTC),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: note.title,
          body: note.body,
          payload: note.route,
        );
      }
    } on Object catch (error) {
      debugPrint('Reminders were not scheduled: $error');
    }
  }

  @override
  Future<void> cancelScheduled() async {
    await start();
    try {
      await _local.cancelAllPendingNotifications();
    } on Object catch (error) {
      debugPrint('Reminders were not cancelled: $error');
    }
  }

  @override
  Future<String?> token() async {
    await start();
    try {
      final FirebaseMessaging messaging = FirebaseMessaging.instance;
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          await messaging.getAPNSToken() == null) {
        // iOS hands out the APNs token a moment after the permission.
        await Future<void>.delayed(const Duration(seconds: 3));
        if (await messaging.getAPNSToken() == null) {
          return null;
        }
      }
      // Cloud Messaging now addresses an install by its Firebase
      // Installation ID, delivered through onRegistered after register().
      // An install that registered before may not announce it again, so
      // after a wait fall back to the classic token. The server takes both.
      final Future<String> registered = messaging.onRegistered.first;
      await messaging.register();
      try {
        return await registered.timeout(const Duration(seconds: 10));
      } on TimeoutException {
        // ignore: deprecated_member_use
        return await messaging.getToken();
      }
    } on Object catch (error) {
      debugPrint('No messaging token: $error');
      return null;
    }
  }

  @override
  Stream<String> get tokenRefresh => FirebaseMessaging.instance.onRegistered;

  @override
  Future<void> setTopics({
    required bool subscribed,
    required String language,
  }) async {
    await start();
    final FirebaseMessaging messaging = FirebaseMessaging.instance;
    final List<String> topics = <String>['all', 'lang_$language'];
    final List<String> otherLanguages = <String>[
      'lang_es',
      'lang_en',
    ].where((String topic) => topic != 'lang_$language').toList();
    try {
      for (final String topic in topics) {
        if (subscribed) {
          await messaging.subscribeToTopic(topic);
        } else {
          await messaging.unsubscribeFromTopic(topic);
        }
      }
      for (final String topic in otherLanguages) {
        await messaging.unsubscribeFromTopic(topic);
      }
      if (!subscribed) {
        await messaging.setAutoInitEnabled(false);
        await messaging.unregister();
      }
    } on Object catch (error) {
      debugPrint('Topics not updated: $error');
    }
  }
}
