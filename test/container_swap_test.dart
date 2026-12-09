import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/game/playfield_layout.dart';
import 'package:reefy/game/reefy_playfield.dart';
import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/classification.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_event.dart';

/// A round where nothing spawns on its own and swaps start at 1 s.
Round swapping({double warning = 2, double gap = 10, int colors = 3}) {
  return Round(
    random: Random(7),
    config: RoundConfig(
      beltSpeed: 0.01,
      spawnInterval: 600,
      openingColors: colors,
      noveltyGap: 0,
      firstSwapDelay: 1,
      swapGap: gap,
      swapGapShrink: 0,
      minSwapGap: 1,
      swapWarningSeconds: warning,
      unlockFreezeSeconds: 1,
      difficultySteps: const <DifficultyStep>[
        DifficultyStep(atSeconds: 1, swaps: true),
      ],
    ),
  )..begin();
}

/// Ticks in small steps, like frames.
void run(Round round, double seconds) {
  const double frame = 0.05;
  var left = seconds;
  while (left > 1e-9) {
    final double step = min(frame, left);
    round.tick(step);
    left -= step;
  }
}

void main() {
  group('container swaps', () {
    test('the default schedule turns swaps on late in the round', () {
      final DifficultyStep step = defaultDifficultySteps.firstWhere(
        (DifficultyStep s) => s.swaps,
      );
      expect(step.atSeconds, greaterThanOrEqualTo(120));
    });

    test('no swaps happen before the step', () {
      final Round round = Round(
        config: const RoundConfig(
          spawnInterval: 600,
          beltSpeed: 0.01,
          difficultySteps: <DifficultyStep>[],
        ),
      )..begin();
      run(round, 120);
      expect(round.swapsActive, isFalse);
      expect(round.pendingSwap, isNull);
      expect(round.binOrder, ObjectColor.values.sublist(0, 3));
    });

    test('the unlock is announced, then each swap is warned before it '
        'happens', () {
      final Round round = swapping();
      expect(round.binOrder, <ObjectColor>[
        ObjectColor.red,
        ObjectColor.blue,
        ObjectColor.yellow,
      ]);
      run(round, 1);
      expect(round.swapsActive, isTrue);
      expect(round.lastUnlock, RoundUnlock.swap);
      expect(round.frozen, isTrue);
      // Banner freeze, then the first-swap delay, before any warning.
      run(round, 1);
      expect(round.pendingSwap, isNull);
      run(round, 1.05);
      final (ObjectColor, ObjectColor)? pending = round.pendingSwap;
      expect(pending, isNotNull);
      expect(round.swapWarningSerial, 1);
      expect(round.swapSerial, 0);
      final List<ObjectColor> before = round.binOrder;

      // During the warning nothing has moved yet.
      run(round, 1.5);
      expect(round.binOrder, before);
      expect(round.swapWarningLeft, closeTo(0.5, 0.06));

      run(round, 0.6);
      expect(round.swapSerial, 1);
      expect(round.pendingSwap, isNull);
      final List<ObjectColor> after = round.binOrder;
      expect(after.toSet(), before.toSet());
      expect(
        after.indexOf(pending!.$1),
        before.indexOf(pending.$2),
        reason: 'the two colors trade places',
      );
      expect(after.indexOf(pending.$2), before.indexOf(pending.$1));
      var unchanged = 0;
      for (var i = 0; i < after.length; i++) {
        if (after[i] == before[i]) {
          unchanged += 1;
        }
      }
      expect(unchanged, after.length - 2);
    });

    test('swaps keep coming, one gap after another', () {
      final Round round = swapping(gap: 5, warning: 1);
      run(round, 3 + 60);
      // About one swap every 6 s (5 s gap + 1 s warning) after the first.
      expect(round.swapSerial, inInclusiveRange(9, 11));
    });

    test('classification follows the color, not the place', () {
      final Round round = swapping(warning: 0.5);
      run(round, 3.6);
      expect(round.swapSerial, 1);
      round.objects.clear();
      round.spawn(color: ObjectColor.blue, position: 0.5);
      final ClassificationResult result = round.classify(ObjectColor.blue);
      expect(result.verdict, ClassificationVerdict.correct);
    });

    test('pause holds the warning; restart puts the containers back', () {
      final Round round = swapping();
      run(round, 3.05);
      expect(round.pendingSwap, isNotNull);
      final double left = round.swapWarningLeft;
      round.pause();
      run(round, 10);
      expect(round.swapWarningLeft, left);
      round.resume();
      run(round, 3);
      expect(round.swapSerial, 1);

      round.restart();
      expect(round.swapsActive, isFalse);
      expect(round.swapSerial, 0);
      expect(round.pendingSwap, isNull);
      expect(round.binOrder, ObjectColor.values.sublist(0, 3));
    });

    test('the first swaps only trade neighbors', () {
      final Round round = swapping(gap: 2, warning: 0.5, colors: 5);
      var checked = 0;
      while (round.swapSerial < 3) {
        final List<ObjectColor> before = round.binOrder;
        final int serial = round.swapSerial;
        run(round, 0.05);
        if (round.swapSerial != serial) {
          final List<int> moved = <int>[
            for (var i = 0; i < before.length; i++)
              if (before[i] != round.binOrder[i]) i,
          ];
          expect(moved, hasLength(2));
          expect(moved[1] - moved[0], 1);
          checked += 1;
        }
      }
      expect(checked, 3);
    });

    test('a color unlocked after swaps joins on the right', () {
      final Round round = Round(
        random: Random(3),
        config: const RoundConfig(
          beltSpeed: 0.01,
          spawnInterval: 600,
          noveltyGap: 0,
          firstSwapDelay: 0.5,
          swapWarningSeconds: 0.5,
          swapGap: 100,
          unlockFreezeSeconds: 0.5,
          difficultySteps: <DifficultyStep>[
            DifficultyStep(atSeconds: 1, swaps: true),
            DifficultyStep(atSeconds: 4, colors: 4),
          ],
        ),
      )..begin();
      run(round, 3);
      expect(round.swapSerial, 1);
      run(round, 1.6);
      expect(round.activeColors, 4);
      expect(round.binOrder.last, ObjectColor.green);
      expect(round.binOrder.toSet(), ObjectColor.values.sublist(0, 4).toSet());
    });
  });

  testWidgets('containers are drawn and tapped at their swapped places', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final Round round = swapping(warning: 0.5);
    final ReefyPlayfield game = ReefyPlayfield(round: round);
    await tester.pumpWidget(GameWidget<ReefyPlayfield>(game: game));
    await tester.pump();
    await game.loaded;
    await tester.pump();

    for (var i = 0; i < 90 && round.swapSerial == 0; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(round.swapSerial, 1);
    expect(game.hud.value.swapSerial, 1);
    // Let the slide finish.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    for (final ObjectColor color in round.binOrder) {
      final BinFrame frame = game.binFrameFor(color);
      final BinFrame slot = game.layout.frames[round.slotOf(color)];
      expect(frame.left, closeTo(slot.left, 0.5));
      expect(frame.top, closeTo(slot.top, 0.5));
    }
  });

  testWidgets('with reduced motion the containers jump without sliding', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final Round round = swapping(warning: 0.5);
    final ReefyPlayfield game = ReefyPlayfield(round: round)
      ..reduceMotion = true;
    await tester.pumpWidget(GameWidget<ReefyPlayfield>(game: game));
    await tester.pump();
    await game.loaded;
    await tester.pump();

    for (var i = 0; i < 90 && round.swapSerial == 0; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(round.swapSerial, 1);
    for (final ObjectColor color in round.binOrder) {
      expect(
        game.binFrameFor(color).left,
        closeTo(game.layout.frames[round.slotOf(color)].left, 0.5),
      );
    }
  });

  group('one novelty at a time', () {
    test('steps that come due together arrive one by one', () {
      final Round round = Round(
        config: const RoundConfig(
          beltSpeed: 0.01,
          spawnInterval: 600,
          unlockFreezeSeconds: 1,
          noveltyGap: 8,
          difficultySteps: <DifficultyStep>[
            DifficultyStep(atSeconds: 5, colors: 4),
            DifficultyStep(atSeconds: 5, lanes: 2),
            DifficultyStep(atSeconds: 6, unlock: ObjectKind.bomb),
          ],
        ),
      )..begin();
      run(round, 5.05);
      expect(round.activeColors, 4);
      expect(round.lanes, 1);
      expect(round.difficultyStep, 1);
      // The freeze, then 8 s of play before the belt arrives.
      run(round, 1 + 7.5);
      expect(round.lanes, 1);
      run(round, 1);
      expect(round.lanes, 2);
      expect(round.unlockedKinds, isEmpty);
      run(round, 1 + 8.5);
      expect(round.unlockedKinds, contains(ObjectKind.bomb));
    });

    test('only something never seen before stops the belts', () {
      Round make(Set<String> known) => Round(
        knownNovelties: known,
        config: const RoundConfig(
          beltSpeed: 0.01,
          spawnInterval: 600,
          difficultySteps: <DifficultyStep>[
            DifficultyStep(atSeconds: 1, colors: 4),
          ],
        ),
      )..begin();
      final Round fresh = make(<String>{});
      run(fresh, 1.05);
      expect(fresh.lastUnlockAnnounced, isTrue);
      expect(fresh.frozen, isTrue);
      expect(fresh.knownNovelties, contains('color_4'));

      final Round known = make(<String>{'color_4'});
      run(known, 1.05);
      expect(known.activeColors, 4);
      expect(known.lastUnlockAnnounced, isFalse);
      expect(known.frozen, isFalse);
    });

    test('a head start does not unlock several things at once', () {
      final Round round = Round(
        config: const RoundConfig(
          beltSpeed: 0.01,
          spawnInterval: 600,
          pace: PaceConfig(headStartSeconds: 60),
        ),
      )..begin();
      round.tick(0.02);
      expect(round.difficultyStep, 1);
      expect(round.unlockSerial, 1);
    });

    test('the default schedule spaces swaps away from other novelties', () {
      final int index = defaultDifficultySteps.indexWhere(
        (DifficultyStep s) => s.swaps,
      );
      final double at = defaultDifficultySteps[index].atSeconds;
      expect(at - defaultDifficultySteps[index - 1].atSeconds, greaterThan(20));
      expect(defaultDifficultySteps[index + 1].atSeconds - at, greaterThan(20));
    });
  });
}
