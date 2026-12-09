import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/game/reefy_playfield.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/services/ad_gateway.dart';
import 'package:reefy/services/ad_policy.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/reefy_app.dart';

int _pointer = 1000;

void main() {
  Future<(ReefyServices, LocalAdGateway, ReefyPlayfield)> startRound(
    WidgetTester tester, {
    required bool rewarded,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final DebugAnalytics analytics = DebugAnalytics();
    final LocalAdGateway ads = LocalAdGateway(
      analytics: analytics,
      completeRewarded: rewarded,
    );
    final ReefyServices services = ReefyServices(
      analytics: analytics,
      ads: ads,
      adPolicy: const AdPolicy(interstitialEveryRounds: 1),
      trackSession: false,
    );
    await tester.pumpWidget(ReefyApp(services: services));
    await tester.pump();
    await tester.pump();
    services.progress.replaceSave(
      services.progress.save.copyWith(hintSeen: true),
    );
    await tester.pump();
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final ReefyPlayfield game = tester
        .widget<GameWidget<ReefyPlayfield>>(
          find.byType(GameWidget<ReefyPlayfield>),
        )
        .game!;
    return (services, ads, game);
  }

  Future<void> lose(WidgetTester tester, ReefyPlayfield game) async {
    game.round.objects.clear();
    for (var i = 0; i < 4; i++) {
      game.round.spawn(color: ObjectColor.blue, position: 0.3);
      game.pressContainer(_pointer++, ObjectColor.blue);
    }
    for (var i = 0; i < 10 && !game.round.isGameOver; i++) {
      game.round.spawn(color: ObjectColor.red, position: 0.3);
      game.pressContainer(_pointer++, ObjectColor.blue);
    }
    expect(game.round.isGameOver, isTrue);
    game.syncHud();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('a rewarded video continues the round once, after 3-2-1', (
    tester,
  ) async {
    final (ReefyServices services, LocalAdGateway ads, ReefyPlayfield game) =
        await startRound(tester, rewarded: true);
    await lose(tester, game);

    // The offer comes before the results, and nothing is settled yet.
    expect(find.text('One more life?'), findsOneWidget);
    expect(find.text('Round over'), findsNothing);
    final int gamesBefore = services.progress.save.totalGames;

    await tester.tap(find.text('Continue · watch ad'));
    await tester.pump();
    await tester.pump();
    expect(ads.shown, <String>['rewarded:continue']);
    expect(game.round.isGameOver, isFalse);
    expect(find.text('3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(game.round.isPaused, isFalse);
    expect(game.round.lives, 1);

    // Losing again goes straight to the results: one continue per round.
    await lose(tester, game);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('One more life?'), findsNothing);
    expect(find.text('Round over'), findsOneWidget);
    expect(services.progress.save.totalGames, gamesBefore + 1);

    // Double coins once, then the button goes away.
    final int coins = services.progress.save.coins;
    await tester.tap(find.text('Double coins · watch ad'));
    await tester.pump();
    await tester.pump();
    expect(services.progress.save.coins, greaterThan(coins));
    expect(find.text('Double coins · watch ad'), findsNothing);

    // A rewarded video in this break means no interstitial on the way out.
    await tester.tap(find.text('Play again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(ads.shown.where((String s) => s == 'interstitial'), isEmpty);
    expect(game.round.score, 0);
  });

  testWidgets('saying no settles the round; the break may show one ad', (
    tester,
  ) async {
    final (ReefyServices services, LocalAdGateway ads, ReefyPlayfield game) =
        await startRound(tester, rewarded: true);
    await lose(tester, game);
    await tester.tap(find.text('No, thanks'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Round over'), findsOneWidget);

    await tester.tap(find.text('Play again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(ads.shown, <String>['interstitial']);
    expect(services.adsRemoved, isFalse);
  });

  testWidgets('the offer times out into the results', (tester) async {
    final (_, _, ReefyPlayfield game) = await startRound(
      tester,
      rewarded: true,
    );
    await lose(tester, game);
    expect(find.text('One more life?'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('One more life?'), findsNothing);
    expect(find.text('Round over'), findsOneWidget);
  });

  testWidgets('with no video loaded there is no offer and no ad button', (
    tester,
  ) async {
    final (_, _, ReefyPlayfield game) = await startRound(
      tester,
      rewarded: false,
    );
    await lose(tester, game);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('One more life?'), findsNothing);
    expect(find.text('Round over'), findsOneWidget);
    expect(find.text('Double coins · watch ad'), findsNothing);
  });
}
