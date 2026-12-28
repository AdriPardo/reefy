import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/notifications/push_platform.dart';
import 'package:reefy/notifications/reminder_plan.dart';
import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/strings.dart';

class FakePush implements PushPlatform {
  FakePush({this.allow = true});

  bool allow;
  int prompts = 0;
  List<LocalNote> scheduled = <LocalNote>[];
  bool? subscribed;
  final StreamController<String?> openedController =
      StreamController<String?>.broadcast();

  @override
  bool get available => true;

  @override
  Future<void> start() async {}

  @override
  Future<bool> requestPermission() async {
    prompts++;
    return allow;
  }

  @override
  Future<void> schedule(
    List<LocalNote> notes, {
    required String channelName,
  }) async {
    scheduled = notes;
  }

  @override
  Future<void> cancelScheduled() async {
    scheduled = <LocalNote>[];
  }

  @override
  Future<String?> token() async => 'cKx9-AbCdEfGhIjKlMnOpQ';

  @override
  Stream<String> get tokenRefresh => const Stream<String>.empty();

  @override
  Future<void> setTopics({
    required bool subscribed,
    required String language,
  }) async {
    this.subscribed = subscribed;
  }

  @override
  Stream<String?> get opened => openedController.stream;
}

void main() {
  group('reminder plan', () {
    // Wednesday afternoon.
    final DateTime wednesday = DateTime(2026, 12, 2, 15, 30);

    test('at most one a day, in waking hours, and stops after a week', () {
      final List<PlannedReminder> plan = planReminders(
        ReminderInputs(
          now: wednesday,
          dailyStreak: 4,
          dailyClaimedToday: true,
          inLeague: true,
        ),
      );
      final Set<String> days = <String>{};
      for (final PlannedReminder r in plan) {
        expect(days.add('${r.at.year}-${r.at.month}-${r.at.day}'), isTrue);
        expect(r.at.hour, inInclusiveRange(10, 20));
        expect(r.at.isAfter(wednesday.add(const Duration(hours: 2))), isTrue);
      }
      expect(plan.first.kind, ReminderKind.streak);
      expect(plan.first.at, DateTime(2026, 12, 3, 19));
      expect(plan.first.streak, 4);
      // The streak wins Thursday over "one more round?".
      expect(
        plan.map((PlannedReminder r) => r.kind),
        isNot(contains(ReminderKind.comeBack1)),
      );
      expect(
        plan.map((PlannedReminder r) => r.kind),
        contains(ReminderKind.comeBack3),
      );
      expect(
        plan.map((PlannedReminder r) => r.kind),
        contains(ReminderKind.weeklyMissions),
      );
      expect(
        plan.map((PlannedReminder r) => r.kind),
        contains(ReminderKind.comeBack7),
      );
      expect(
        plan.last.at.isBefore(wednesday.add(const Duration(days: 8))),
        isTrue,
      );
    });

    test('the league reminder comes before the week closes', () {
      final List<PlannedReminder> plan = planReminders(
        ReminderInputs(now: wednesday, inLeague: true),
      );
      final PlannedReminder league = plan.firstWhere(
        (PlannedReminder r) => r.kind == ReminderKind.leagueClosing,
      );
      final DateTime close = DateTime.utc(2026, 12, 7);
      expect(league.at.toUtc().isBefore(close), isTrue);
      expect(league.at.weekday, DateTime.sunday);
      expect(league.kind.route, 'rankings');
    });

    test('no league reminder outside the league, no streak below two days', () {
      final List<PlannedReminder> plan = planReminders(
        ReminderInputs(now: wednesday, dailyStreak: 1),
      );
      final Iterable<ReminderKind> kinds = plan.map(
        (PlannedReminder r) => r.kind,
      );
      expect(kinds, isNot(contains(ReminderKind.leagueClosing)));
      expect(kinds, isNot(contains(ReminderKind.streak)));
      expect(kinds.first, ReminderKind.comeBack1);
    });

    test('leaving late at night moves the nudges into the evening', () {
      final List<PlannedReminder> plan = planReminders(
        ReminderInputs(now: DateTime(2026, 12, 2, 23, 40)),
      );
      expect(plan.first.kind, ReminderKind.comeBack1);
      expect(plan.first.at, DateTime(2026, 12, 3, 20, 40));
    });

    test('a streak not claimed today is reminded tonight, unless too soon', () {
      final List<PlannedReminder> early = planReminders(
        ReminderInputs(now: DateTime(2026, 12, 2, 12), dailyStreak: 3),
      );
      expect(early.first.kind, ReminderKind.streak);
      expect(early.first.at, DateTime(2026, 12, 2, 19));

      final List<PlannedReminder> late = planReminders(
        ReminderInputs(now: DateTime(2026, 12, 2, 18), dailyStreak: 3),
      );
      expect(
        late.map((PlannedReminder r) => r.kind),
        isNot(contains(ReminderKind.streak)),
      );
    });
  });

  group('services', () {
    ReefyServices build(FakePush push, {PlayerSave? save}) {
      return ReefyServices(
        progress: PlayerProgress(
          initial: save,
          clock: FixedClock(DateTime(2026, 12, 2, 15, 30)),
        ),
        analytics: const NoOpAnalytics(),
        push: push,
        trackSession: false,
      );
    }

    test(
      'first launch asks; the answer is stored and starts reminders',
      () async {
        final FakePush push = FakePush();
        final ReefyServices services = build(push);
        expect(services.notificationsAvailable, isTrue);
        expect(services.shouldAskNotificationsAtLaunch, isTrue);
        expect(services.notificationPermissionUndecided, isTrue);

        expect(await services.requestNotificationPermission(), isTrue);
        expect(push.prompts, 1);
        expect(services.notificationsOn, isTrue);
        expect(services.notificationPermissionUndecided, isFalse);
        expect(push.subscribed, isTrue);

        // Nothing is scheduled without words for the reminders.
        await services.appPaused();
        expect(push.scheduled, isEmpty);
        services.reminderCopy = Strings.spanish;
        await services.appPaused();
        expect(push.scheduled, isNotEmpty);
        expect(push.scheduled.first.title, '¿Otra partida?');
        await services.appResumed();
        expect(push.scheduled, isEmpty);
      },
    );

    test('"not now" keeps it undecided but counts the offer', () {
      final ReefyServices services = build(FakePush());
      services.postponeNotifications();
      expect(services.notificationPermissionUndecided, isTrue);
      expect(services.shouldAskNotificationsAtLaunch, isFalse);
      expect(services.progress.save.notificationAsks, 1);
      expect(services.progress.save.notificationAskDate, '2026-12-02');
    });

    test('a refused system prompt is stored as no', () async {
      final FakePush push = FakePush(allow: false);
      final ReefyServices services = build(push);
      expect(await services.enableNotifications(), isFalse);
      expect(
        services.progress.save.notificationsConsent,
        NotificationsConsent.denied,
      );
      services.reminderCopy = Strings.english;
      await services.appPaused();
      expect(push.scheduled, isEmpty);
    });

    test('the settings switch turns everything off', () async {
      final FakePush push = FakePush();
      final ReefyServices services = build(push)
        ..reminderCopy = Strings.english;
      await services.setNotifications(true);
      await services.appPaused();
      expect(push.scheduled, isNotEmpty);
      await services.setNotifications(false);
      expect(push.scheduled, isEmpty);
      expect(push.subscribed, isFalse);
      expect(services.notificationsOn, isFalse);
    });

    test('a tapped notification asks the app for its screen', () async {
      final FakePush push = FakePush();
      final ReefyServices services = build(push);
      await services.attachPlatformSave();
      push.openedController.add('rankings');
      await Future<void>.delayed(Duration.zero);
      expect(services.openRoute.value, 'rankings');
    });

    test('the splash flow offers notifications through the services', () async {
      final FakePush push = FakePush();
      final ReefyServices services = build(push);
      final PermissionStep step = services.permissions.steps.firstWhere(
        (PermissionStep s) => s.kind == PermissionKind.notifications,
      );
      expect(await step.isPending(), isTrue);
      await step.postpone();
      expect(services.progress.save.notificationAsks, 1);
      await step.accept();
      expect(push.prompts, 1);
      expect(services.notificationsOn, isTrue);
      expect(await step.isPending(), isFalse);
    });

    test('tests and desktop get no notifications', () {
      final ReefyServices services = ReefyServices(trackSession: false);
      expect(services.notificationsAvailable, isFalse);
      expect(services.shouldAskNotificationsAtLaunch, isFalse);
    });
  });

  test('the answer survives a save round trip', () {
    final PlayerSave save = const PlayerSave.initial().copyWith(
      notificationsConsent: NotificationsConsent.granted,
      notificationAskDate: '2026-12-02',
      notificationAsks: 2,
    );
    final PlayerSave back = PlayerSave.decode(save.encode());
    expect(back.notificationsConsent, NotificationsConsent.granted);
    expect(back.notificationAskDate, '2026-12-02');
    expect(back.notificationAsks, 2);
    // Old saves read as never asked.
    expect(
      PlayerSave.decode(const PlayerSave.initial().encode())
          .notificationsConsent,
      NotificationsConsent.unasked,
    );
  });
}
