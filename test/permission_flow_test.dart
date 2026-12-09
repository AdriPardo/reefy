import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_app.dart';

/// A step whose answers are recorded and whose failures can be forced.
class _FakeStep implements PermissionStep {
  _FakeStep(this.kind, {this.canPostpone = true});

  @override
  final PermissionKind kind;

  @override
  final bool canPostpone;

  bool pending = true;
  bool failAccept = false;
  bool failCheck = false;
  final List<String> calls = <String>[];

  @override
  Future<bool> isPending() async {
    if (failCheck) {
      throw StateError('no platform');
    }
    return pending;
  }

  @override
  Future<void> accept() async {
    calls.add('accept');
    if (failAccept) {
      throw StateError('alert failed');
    }
    pending = false;
  }

  @override
  Future<void> postpone() async {
    calls.add('later');
  }
}

void main() {
  test('the splash asks pending steps in a fixed order', () async {
    final PermissionFlow flow = PermissionFlow(progress: PlayerProgress());
    final _FakeStep ads = _FakeStep(PermissionKind.ads, canPostpone: false);
    final _FakeStep stats = _FakeStep(PermissionKind.analytics);
    final _FakeStep push = _FakeStep(PermissionKind.notifications);
    flow
      ..register(ads)
      ..register(stats)
      ..register(push);

    final List<PermissionStep> queue = await flow.launchQueue();
    expect(queue.map((PermissionStep s) => s.kind), <PermissionKind>[
      PermissionKind.analytics,
      PermissionKind.notifications,
      PermissionKind.ads,
    ]);
  });

  test('each kind is asked on the splash once, answered or not', () async {
    final PermissionFlow flow = PermissionFlow(progress: PlayerProgress());
    final _FakeStep stats = _FakeStep(PermissionKind.analytics);
    final _FakeStep push = _FakeStep(PermissionKind.notifications);
    flow
      ..register(stats)
      ..register(push);

    expect(await flow.answer(stats, accepted: true), isTrue);
    expect(await flow.answer(push, accepted: false), isTrue);
    expect(push.calls, <String>['later']);
    expect(await flow.launchQueue(), isEmpty);
  });

  test('a failed step comes back on the next launch', () async {
    final PermissionFlow flow = PermissionFlow(progress: PlayerProgress());
    final _FakeStep push = _FakeStep(PermissionKind.notifications)
      ..failAccept = true;
    flow.register(push);

    expect(await flow.answer(push, accepted: true), isFalse);
    expect(await flow.launchQueue(), <PermissionStep>[push]);

    push.failAccept = false;
    push.failCheck = true;
    expect(await flow.launchQueue(), isEmpty);
    push.failCheck = false;
    expect(await flow.launchQueue(), <PermissionStep>[push]);
  });

  test('a step already answered elsewhere never shows on the splash', () async {
    final PermissionFlow flow = PermissionFlow(progress: PlayerProgress());
    final _FakeStep push = _FakeStep(PermissionKind.notifications)
      ..pending = false;
    flow.register(push);

    expect(await flow.launchQueue(), isEmpty);
    push.pending = true;
    expect(await flow.launchQueue(), isEmpty);
  });

  test('registering a kind twice keeps the newest', () {
    final PermissionFlow flow = PermissionFlow(progress: PlayerProgress());
    final _FakeStep first = _FakeStep(PermissionKind.ads);
    final _FakeStep second = _FakeStep(PermissionKind.ads);
    flow
      ..register(first)
      ..register(second);
    expect(flow.steps, <PermissionStep>[second]);
  });

  test(
    'a postponed question comes back at a good moment, three times at most',
    () async {
      final FixedClock clock = FixedClock(DateTime(2026, 12, 4, 10));
      final PlayerProgress progress = PlayerProgress(clock: clock);
      final PermissionFlow flow = PermissionFlow(progress: progress);
      final _FakeStep push = _FakeStep(PermissionKind.notifications);
      final _FakeStep ads = _FakeStep(PermissionKind.ads, canPostpone: false);
      flow
        ..register(push)
        ..register(ads);

      await flow.answer(push, accepted: false);
      await flow.answer(ads, accepted: true);
      progress.save = progress.save.copyWith(
        totalGames: PermissionFlow.laterMinGames,
      );

      // Too soon, or not back from a round.
      expect(await flow.laterQuestion(playedThisSession: true), isNull);
      clock.instant = DateTime(2026, 12, 6, 10);
      expect(await flow.laterQuestion(playedThisSession: false), isNull);
      expect(await flow.laterQuestion(playedThisSession: true), push);

      // Second "not now", then the third offer is the last.
      await flow.answer(push, accepted: false);
      expect(await flow.laterQuestion(playedThisSession: true), isNull);
      clock.instant = DateTime(2026, 12, 8, 10);
      expect(await flow.laterQuestion(playedThisSession: true), push);
      await flow.answer(push, accepted: false);
      clock.instant = DateTime(2026, 12, 30, 10);
      expect(await flow.laterQuestion(playedThisSession: true), isNull);
      expect(flow.postponedOn(PermissionKind.notifications), hasLength(3));
    },
  );

  test('a yes later ends the question for good', () async {
    final FixedClock clock = FixedClock(DateTime(2026, 12, 4, 10));
    final PlayerProgress progress = PlayerProgress(clock: clock);
    final PermissionFlow flow = PermissionFlow(progress: progress);
    final _FakeStep push = _FakeStep(PermissionKind.notifications);
    flow.register(push);
    await flow.answer(push, accepted: false);
    progress.save = progress.save.copyWith(totalGames: 10);
    clock.instant = DateTime(2026, 12, 9, 10);
    expect(await flow.laterQuestion(playedThisSession: true), push);
    await flow.answer(push, accepted: true);
    expect(await flow.laterQuestion(playedThisSession: true), isNull);
  });

  testWidgets('the splash walks the cards, then opens the menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ReefyServices services = ReefyServices(trackSession: false);
    final _FakeStep push = _FakeStep(PermissionKind.notifications);
    final _FakeStep ads = _FakeStep(PermissionKind.ads, canPostpone: false);
    services.permissions
      ..register(push)
      ..register(ads);

    await tester.pumpWidget(
      ReefyApp(services: services, locale: const Locale('en')),
    );
    await tester.pump();
    await tester.pump();

    final Strings s = Strings.english;
    expect(find.text(s.notificationsPermissionTitle), findsOneWidget);
    await tester.tap(find.text(s.notNow));
    await tester.pump();
    await tester.pump();

    // Ad consent has a single button that leads to the system alert.
    expect(find.text(s.adsPermissionTitle), findsOneWidget);
    expect(find.text(s.notNow), findsNothing);
    await tester.tap(find.text(s.permissionContinue));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(push.calls, <String>['later']);
    expect(ads.calls, <String>['accept']);
    expect(find.text(s.play), findsOneWidget);
  });

  testWidgets('with nothing to ask the splash goes straight to the menu', (
    tester,
  ) async {
    await tester.pumpWidget(const ReefyApp(locale: Locale('en')));
    await tester.pump();
    await tester.pump();
    expect(find.text(Strings.english.play), findsOneWidget);
  });
}
