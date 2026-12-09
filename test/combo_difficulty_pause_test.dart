import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/rules/belt_object.dart';
import 'package:reefy/rules/classification.dart';
import 'package:reefy/rules/combo.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_transitions.dart';

void main() {
  Round quiet({
    double beltSpeed = 1,
    double spawnInterval = 30,
    List<DifficultyStep> steps = const <DifficultyStep>[],
    List<ComboMilestone>? milestones,
    double slowMotionFactor = 0.5,
  }) {
    return Round(
      config: RoundConfig(
        beltSpeed: beltSpeed,
        spawnInterval: spawnInterval,
        difficultySteps: steps,
        slowMotionFactor: slowMotionFactor,
        speedGrowth: 0,
        gapGrowth: 0,
        combos: milestones == null ? defaultComboTable : ComboTable(milestones),
      ),
    );
  }

  test('a correct sort scores 10 times the current multiplier', () {
    final Round round = quiet();
    for (var i = 0; i < 4; i++) {
      round.spawn(color: ObjectColor.red, position: 0.2);
      final ClassificationResult result = round.classify(ObjectColor.red);
      expect(result.pointsAwarded, 10);
      expect(result.milestone, isFalse);
    }
    expect(round.combo, 4);
    expect(round.score, 40);

    round.spawn(color: ObjectColor.red, position: 0.2);
    final ClassificationResult fifth = round.classify(ObjectColor.red);
    expect(fifth.pointsAwarded, 20);
    expect(fifth.combo, 5);
    expect(fifth.multiplier, 2);
    expect(fifth.milestone, isTrue);
    expect(round.score, 60);

    round.spawn(color: ObjectColor.red, position: 0.2);
    expect(round.classify(ObjectColor.red).pointsAwarded, 20);
    expect(round.combo, 6);
  });

  test('extra milestones are config and do not need a new rule class', () {
    final Round round = quiet(
      milestones: const <ComboMilestone>[
        ComboMilestone(streak: 3, multiplier: 5),
      ],
    );
    for (var i = 0; i < 2; i++) {
      round.spawn(color: ObjectColor.blue, position: 0.2);
      expect(round.classify(ObjectColor.blue).pointsAwarded, 10);
    }
    round.spawn(color: ObjectColor.blue, position: 0.2);
    final ClassificationResult third = round.classify(ObjectColor.blue);
    expect(third.pointsAwarded, 50);
    expect(third.milestone, isTrue);
    expect(round.multiplier, 5);
  });

  test('a milestone does not block the next classification', () {
    final Round round = quiet();
    for (var i = 0; i < 5; i++) {
      round.spawn(color: ObjectColor.yellow, position: 0.3);
      round.classify(ObjectColor.yellow);
    }
    round.spawn(color: ObjectColor.yellow, position: 0.3);
    final ClassificationResult next = round.classify(ObjectColor.yellow);
    expect(next.verdict, ClassificationVerdict.correct);
    expect(next.pointsAwarded, 20);
    expect(round.combo, 6);
  });

  test(
    'a wrong color or a missed object resets the combo and spends a life',
    () {
      final Round round = quiet();
      round.spawn(color: ObjectColor.red, position: 0.2);
      round.classify(ObjectColor.red);
      round.spawn(color: ObjectColor.red, position: 0.2);
      round.classify(ObjectColor.red);
      expect(round.combo, 2);

      round.spawn(color: ObjectColor.blue, position: 0.4);
      final ClassificationResult wrong = round.classify(ObjectColor.yellow);
      expect(wrong.verdict, ClassificationVerdict.wrong);
      expect(wrong.pointsAwarded, 0);
      expect(round.combo, 0);
      expect(round.lives, 2);
      expect(round.score, 20);

      round.spawn(color: ObjectColor.red, position: 0.2);
      round.classify(ObjectColor.red);
      expect(round.combo, 1);
      round.spawn(color: ObjectColor.yellow, position: 0.5);
      round.tick(0.6);
      expect(round.objects, isEmpty);
      expect(round.combo, 0);
      expect(round.lives, 1);
      expect(round.score, 30);
    },
  );

  test('default difficulty steps change one family at each threshold', () {
    expect(defaultDifficultySteps.length, greaterThan(1));
    for (var i = 0; i < defaultDifficultySteps.length; i++) {
      final DifficultyStep step = defaultDifficultySteps[i];
      expect(step.changesBoth, isFalse, reason: 'step $i touches both knobs');
      if (i > 0) {
        expect(
          step.atSeconds,
          greaterThan(defaultDifficultySteps[i - 1].atSeconds),
        );
      }
    }

    // Speed and gap grow on their own, so the default steps only add things.
    for (final DifficultyStep step in defaultDifficultySteps) {
      expect(step.changesSpeed || step.changesInterval, isFalse);
    }

    final Round round = Round(
      config: const RoundConfig(
        beltLength: 1000,
        startingLives: 30,
        spawnInterval: 30,
        difficultySteps: defaultDifficultySteps,
      ),
    );
    round.begin();
    for (final DifficultyStep step in defaultDifficultySteps) {
      // A tick that lands in an announcement freeze does not move the clock.
      while (round.elapsed < step.atSeconds) {
        round.tick(step.atSeconds - round.elapsed);
      }
      expect(round.isGameOver, isFalse);
    }
    expect(round.activeColors, 5);
    expect(round.lanes, 4);
    expect(round.wave, 4);
    expect(round.difficultyStep, defaultDifficultySteps.length);
  });

  test('belt speed keeps rising with no ceiling', () {
    final Round round = Round(
      config: const RoundConfig(
        beltLength: 100000,
        startingLives: 30,
        spawnInterval: 1000,
        difficultySteps: <DifficultyStep>[],
      ),
    );
    round.begin();
    final double opening = round.beltSpeed;
    var previous = opening;
    for (var i = 0; i < 60; i++) {
      round.tick(10);
      expect(round.beltSpeed, greaterThan(previous));
      previous = round.beltSpeed;
    }
    // 600 s of schedule at 0.005 per second: four times the opening speed.
    expect(round.beltSpeed / opening, closeTo(4, 1e-6));
  });

  test('a step changes both families only when the config sets both', () {
    final Round round = quiet(
      steps: const <DifficultyStep>[
        DifficultyStep(atSeconds: 4, beltSpeed: 0.5, spawnInterval: 2),
      ],
    );
    round.tick(3.9);
    expect(round.beltSpeed, 1);
    expect(round.spawnInterval, 30);
    round.tick(0.1);
    expect(round.beltSpeed, 0.5);
    expect(round.spawnInterval, 2);
    expect(round.difficultyStep, 1);
  });

  test('pause freezes the belt and invalid jumps are refused', () {
    final Round round = quiet();
    round.spawn(color: ObjectColor.red, position: 0.2);
    round.tick(0.2);
    final double position = round.objects.single.position;
    final double elapsed = round.elapsed;
    final int score = round.score;

    expect(round.pause(), isTrue);
    expect(round.pause(), isFalse);
    expect(RoundTransitions.canResume(RoundStatus.playing), isFalse);
    round.tick(3);
    expect(
      round.classify(ObjectColor.red).verdict,
      ClassificationVerdict.ignored,
    );
    expect(round.objects.single.position, position);
    expect(round.elapsed, elapsed);
    expect(round.score, score);
    expect(round.lives, 3);
    expect(round.spawn(color: ObjectColor.blue), isNull);

    expect(round.resume(), isTrue);
    expect(round.resume(), isFalse);
    round.tick(0.1);
    expect(round.objects.single.position, greaterThan(position));

    round.classify(ObjectColor.blue);
    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.blue);
    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.blue);
    expect(round.isGameOver, isTrue);
    expect(round.pause(), isFalse);
    expect(round.resume(), isFalse);
    expect(RoundTransitions.canContinue(RoundStatus.gameOver), isTrue);
    expect(RoundTransitions.canEnd(RoundStatus.paused), isFalse);
  });

  test('a new color, belt, or wave freezes the belts and taps', () {
    final Round round = Round(
      config: const RoundConfig(
        beltSpeed: 0.1,
        spawnInterval: 1000,
        speedGrowth: 0,
        gapGrowth: 0,
        noveltyGap: 0,
        difficultySteps: <DifficultyStep>[
          DifficultyStep(atSeconds: 1, colors: 4),
          DifficultyStep(atSeconds: 5, unlock: ObjectKind.wild),
        ],
      ),
    );
    round.begin();
    round.tick(0.99);
    final BeltObject lead = round.lead!;
    final double before = lead.position;

    round.tick(0.02);
    expect(round.frozen, isTrue);
    expect(round.activeColors, 4);
    final double atFreeze = lead.position;
    expect(atFreeze, closeTo(before, 0.01));

    round.tick(1.5);
    expect(lead.position, atFreeze);
    expect(round.classify(lead.color).verdict, ClassificationVerdict.ignored);
    expect(round.lives, 3);

    round.tick(0.8);
    expect(round.frozen, isFalse);
    round.tick(0.1);
    expect(lead.position, greaterThan(atFreeze));

    // A special object only shows a banner; the belt keeps moving.
    round.tick(5);
    expect(round.unlockedKinds, contains(ObjectKind.wild));
    expect(round.frozen, isFalse);
  });

  test('objects escaping together cost one life, not the round', () {
    final Round round = Round(
      config: const RoundConfig(
        beltSpeed: 0.5,
        spawnInterval: 1000,
        speedGrowth: 0,
        gapGrowth: 0,
        openingLanes: 3,
        difficultySteps: <DifficultyStep>[],
      ),
    );
    for (var lane = 0; lane < 3; lane++) {
      round.spawn(color: ObjectColor.red, lane: lane, position: 0.9);
    }
    round.tick(0.5);
    expect(round.isGameOver, isFalse);
    expect(round.lives, 2);
    expect(round.livesLostToMisses, 1);
    expect(round.combo, 0);

    // Once the grace is over, the next escape costs a life again.
    round.tick(1.5);
    round.spawn(color: ObjectColor.red, position: 0.95);
    round.tick(0.2);
    expect(round.lives, 1);
    expect(round.livesLostToMisses, 2);
  });

  test('the result says why lives were lost', () {
    final Round round = Round(
      config: const RoundConfig(
        spawnInterval: 1000,
        difficultySteps: <DifficultyStep>[],
      ),
    );
    round.spawn(color: ObjectColor.red, position: 0.5);
    round.classify(ObjectColor.blue);
    round.spawn(color: ObjectColor.red, position: 0.5, kind: ObjectKind.bomb);
    round.classify(ObjectColor.red);
    final result = round.toResult();
    expect(result.livesLostToWrongTaps, 1);
    expect(result.livesLostToBombs, 1);
    expect(result.livesLostToMisses, 0);
  });
}
