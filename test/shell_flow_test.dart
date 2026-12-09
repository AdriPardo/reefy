import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/game/reefy_playfield.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round_snapshot.dart';
import 'package:reefy/shell/play_hud.dart';
import 'package:reefy/shell/reefy_app.dart';

void main() {
  Future<void> usePortraitSurface(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> openRoute(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
  }

  testWidgets('hud shows the combo and multiplier once the streak runs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayHud(
            snapshot: const RoundSnapshot(
              score: 60,
              lives: 3,
              startingLives: 3,
              isGameOver: false,
              combo: 6,
              multiplier: 2,
              nextMilestone: 10,
            ),
            bestScore: 40,
            onPause: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Combo 6'), findsOneWidget);
    expect(find.text('x2'), findsOneWidget);
    expect(find.text('Best 40'), findsOneWidget);
    expect(find.text('60'), findsOneWidget);
  });

  testWidgets(
    'menu reaches meta screens, daily claim, pause, and the tutorial',
    (tester) async {
      await usePortraitSurface(tester);
      await tester.pumpWidget(const ReefyApp());
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('Claim'), findsOneWidget);
      await tester.tap(find.textContaining('Claim'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Daily reward claimed'), findsOneWidget);
      expect(find.text('Play'), findsOneWidget);

      await openRoute(tester, 'Achievements');
      expect(find.text('Sorting machine'), findsOneWidget);
      await tester.tap(find.text('Round challenges'));
      await tester.pumpAndSettle();
      expect(find.text('Reach 2000 points'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Reach a combo of 100'),
        400,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Reach a combo of 100'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Sort 100 objects in one round'),
        400,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Sort 100 objects in one round'), findsOneWidget);
      await goBack(tester);

      await openRoute(tester, 'Shop');
      expect(find.text('Extra life'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Tide').last, 300);
      expect(find.text('Tide'), findsWidgets);
      expect(find.text('250'), findsWidgets);
      // The test store is offline, so no real-money product is listed.
      expect(find.text('Coin packs'), findsNothing);
      expect(find.textContaining('Remove ads'), findsNothing);
      await goBack(tester);

      await openRoute(tester, 'Looks');
      expect(find.text('Ink'), findsOneWidget);
      expect(find.text('Selected'), findsWidgets);
      await goBack(tester);

      await openRoute(tester, 'Missions');
      expect(find.textContaining('New missions every day'), findsOneWidget);
      await goBack(tester);

      await tester.tap(find.bySemanticsLabel('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('Effects'), findsOneWidget);
      expect(find.text('Vibration'), findsOneWidget);
      expect(find.textContaining('Interstitial'), findsNothing);
      expect(find.text('Restore purchases'), findsNothing);
      await goBack(tester);

      await tester.tap(find.text('Play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // First round: the tutorial notice shows and can be dismissed.
      expect(find.textContaining('glowing object'), findsOneWidget);
      expect(find.text('Best 0'), findsOneWidget);
      final ReefyPlayfield game = tester
          .widget<GameWidget<ReefyPlayfield>>(
            find.byType(GameWidget<ReefyPlayfield>),
          )
          .game!;
      expect(game.guide, isTrue);
      expect(game.round.lead?.color, ObjectColor.red);

      await tester.tap(find.text('Got it'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('glowing object'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Pause'));
      await tester.pump();
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('The belt is frozen.'), findsOneWidget);

      await tester.tap(find.text('Resume'));
      await tester.pump();
      expect(find.text('Resume'), findsNothing);
      expect(find.text('Menu'), findsNothing);
    },
  );

  testWidgets('a lost round shows the result screen with rewards', (
    tester,
  ) async {
    await usePortraitSurface(tester);
    await tester.pumpWidget(const ReefyApp());
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final ReefyPlayfield game = tester
        .widget<GameWidget<ReefyPlayfield>>(
          find.byType(GameWidget<ReefyPlayfield>),
        )
        .game!;
    game.round.objects.clear();
    for (var i = 0; i < 6; i++) {
      game.round.spawn(color: ObjectColor.blue, position: 0.3);
      game.pressContainer(100 + i, ObjectColor.blue);
    }
    for (var i = 0; i < 3; i++) {
      game.round.spawn(color: ObjectColor.red, position: 0.3);
      game.pressContainer(200 + i, ObjectColor.blue);
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Round over'), findsOneWidget);
    expect(find.text('NEW BEST!'), findsOneWidget);
    expect(find.text('Coins'), findsOneWidget);
    expect(find.text('Challenge complete'), findsWidgets);
    expect(find.text('Play again'), findsOneWidget);

    await tester.tap(find.text('Play again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Round over'), findsNothing);
    expect(game.round.score, 0);
  });
}
