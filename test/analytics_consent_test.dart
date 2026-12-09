import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/firebase_analytics_sink.dart';
import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_app.dart';

class _FakeSink implements AnalyticsSink {
  final List<String> sent = <String>[];
  final List<bool> enabledCalls = <bool>[];
  bool failStart = false;

  @override
  Future<void> start() async {
    if (failStart) {
      throw StateError('bad config');
    }
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (enabled) {
      await start();
    }
    enabledCalls.add(enabled);
  }

  @override
  Future<void> send(String name, Map<String, Object> parameters) async {
    sent.add(name);
  }
}

void main() {
  test('nothing is sent before a yes or after a no', () async {
    final _FakeSink sink = _FakeSink();
    final ConsentedAnalytics analytics = ConsentedAnalytics(sink: sink);

    analytics.track(const AnalyticsEvent(name: AnalyticsEvent.gameStarted));
    expect(sink.sent, isEmpty);

    await analytics.setAllowed(true);
    analytics.track(const AnalyticsEvent(name: AnalyticsEvent.gameStarted));
    expect(sink.sent, <String>[AnalyticsEvent.gameStarted]);

    await analytics.setAllowed(false);
    analytics.track(const AnalyticsEvent(name: AnalyticsEvent.gameFinished));
    expect(sink.sent, hasLength(1));
    expect(sink.enabledCalls, <bool>[true, false]);
  });

  test('a broken Firebase config leaves the game local-only', () async {
    final _FakeSink sink = _FakeSink()..failStart = true;
    final ConsentedAnalytics analytics = ConsentedAnalytics(sink: sink);

    await analytics.setAllowed(true);
    analytics.track(const AnalyticsEvent(name: AnalyticsEvent.gameStarted));

    expect(analytics.allowed, isFalse);
    expect(sink.sent, isEmpty);
  });

  test('without a configured project there is nothing to ask', () {
    final ReefyServices services = ReefyServices(trackSession: false);
    expect(services.analyticsAvailable, isFalse);
  });

  test('event parameters use snake_case and skip empty fields', () {
    const AnalyticsEvent event = AnalyticsEvent(
      name: AnalyticsEvent.gameFinished,
      score: 120,
      durationSeconds: 42.36,
      mode: 'daily',
      level: 4,
    );
    expect(event.parameters, <String, Object>{
      'score': 120,
      'duration_seconds': 42.4,
      'mode': 'daily',
      'level': 4,
    });
  });

  test('the answer survives a save round trip', () {
    final PlayerSave save = const PlayerSave.initial().copyWith(
      analyticsConsent: AnalyticsConsent.granted,
    );
    final PlayerSave decoded = PlayerSave.decode(save.encode());
    expect(decoded.analyticsConsent, AnalyticsConsent.granted);
    expect(AnalyticsConsent.parse(null), AnalyticsConsent.unasked);
    expect(AnalyticsConsent.parse('maybe'), AnalyticsConsent.unasked);
  });

  Future<ReefyServices> openApp(WidgetTester tester, _FakeSink sink) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final ReefyServices services = ReefyServices(
      progress: PlayerProgress(),
      analytics: ConsentedAnalytics(sink: sink),
      trackSession: false,
    );
    await tester.pumpWidget(
      ReefyApp(services: services, locale: const Locale('en')),
    );
    await tester.pump();
    await tester.pump();
    return services;
  }

  testWidgets('the splash asks once and Yes turns sending on', (tester) async {
    final _FakeSink sink = _FakeSink();
    final ReefyServices services = await openApp(tester, sink);

    expect(find.text(Strings.english.analyticsPermissionTitle), findsOneWidget);
    expect(find.text(Strings.english.play), findsNothing);
    await tester.tap(find.text(Strings.english.consentYes));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.text(Strings.english.analyticsPermissionTitle), findsNothing);
    expect(find.text(Strings.english.play), findsOneWidget);
    expect(find.text(Strings.english.consentTitle), findsNothing);
    expect(services.progress.save.analyticsConsent, AnalyticsConsent.granted);
    expect(sink.enabledCalls, contains(true));
    expect(sink.sent, contains(AnalyticsEvent.analyticsAllowed));
  });

  testWidgets('Not now sends nothing and the menu asks again later', (
    tester,
  ) async {
    final _FakeSink sink = _FakeSink();
    final ReefyServices services = await openApp(tester, sink);

    await tester.tap(find.text(Strings.english.notNow));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    // Straight to the menu, with no second question at cold start.
    expect(find.text(Strings.english.play), findsOneWidget);
    expect(find.text(Strings.english.consentTitle), findsNothing);
    expect(services.progress.save.analyticsConsent, AnalyticsConsent.unasked);
    expect(sink.sent, isEmpty);

    // A few rounds later, back from a round, the menu asks again.
    final PermissionFlow flow = services.permissions;
    expect(await flow.laterQuestion(playedThisSession: true), isNull);
    services.progress.save = services.progress.save.copyWith(
      totalGames: PermissionFlow.laterMinGames,
    );
    expect(await flow.laterQuestion(playedThisSession: false), isNull);
    // Same day as the "not now": still too soon.
    expect(await flow.laterQuestion(playedThisSession: true), isNull);

    // The splash does not ask again on the next launch.
    expect(await flow.launchQueue(), isEmpty);
  });
}
