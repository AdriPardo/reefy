import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/game/reefy_playfield.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';

void main() {
  testWidgets('one pointer classifies the lead once and bins stay on screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final Round round = Round(
      config: const RoundConfig(spawnInterval: 30),
      scriptedColors: const <ObjectColor>[ObjectColor.red],
    );
    final ReefyPlayfield game = ReefyPlayfield(round: round);

    await tester.pumpWidget(GameWidget<ReefyPlayfield>(game: game));
    await tester.pump();
    await game.loaded;
    await tester.pump();

    expect(game.canvasSize.x, closeTo(390, 1));
    expect(game.canvasSize.y, closeTo(700, 1));
    expect(game.round.lead?.color, ObjectColor.red);
    expect(game.round.lives, 3);

    final Vector2 mapped = game.camera.localToGlobal(Vector2(12, 34));
    expect(mapped.x, closeTo(12, 1));
    expect(mapped.y, closeTo(34, 1));

    for (final frame in game.layout.frames) {
      expect(frame.left, greaterThanOrEqualTo(0));
      expect(frame.top, greaterThanOrEqualTo(0));
      expect(frame.right, lessThanOrEqualTo(game.canvasSize.x + 0.5));
      expect(frame.bottom, lessThanOrEqualTo(game.canvasSize.y + 0.5));
    }

    game.pressContainer(4, ObjectColor.red);
    expect(game.round.score, 10);
    expect(game.round.lives, 3);
    expect(game.hud.value.score, 10);

    game.pressContainer(4, ObjectColor.red);
    expect(game.round.score, 10);
    expect(game.round.lives, 3);

    game.releasePointer(4);
    game.pressContainer(5, ObjectColor.blue);
    expect(game.round.score, 10);
    expect(game.round.lives, 3);
    expect(game.round.isGameOver, isFalse);
  });
}
