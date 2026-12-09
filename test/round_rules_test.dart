import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/rules/classification.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/tap_guard.dart';

void main() {
  Round timedRound({double beltSpeed = 1, double spawnInterval = 30}) {
    return Round(
      config: RoundConfig(beltSpeed: beltSpeed, spawnInterval: spawnInterval),
    );
  }

  test('container order is red, blue, yellow, then the unlockable colors', () {
    expect(ObjectColor.values, <ObjectColor>[
      ObjectColor.red,
      ObjectColor.blue,
      ObjectColor.yellow,
      ObjectColor.green,
      ObjectColor.purple,
    ]);
    expect(Round().activeColors, 3);
  });

  test('default config scores 10, starts with 3 lives, and stays readable', () {
    const RoundConfig config = RoundConfig();
    expect(config.pointsPerCorrect, 10);
    expect(config.startingLives, 3);
    expect(config.secondsToCross, inInclusiveRange(3.5, 6));
    expect(config.spawnInterval, inInclusiveRange(1.2, 2.4));
    expect(config.spawnInterval, lessThan(config.secondsToCross));
  });

  test('correct classification adds 10 and does not change lives', () {
    final Round round = Round();
    expect(round.lives, 3);
    round.spawn(color: ObjectColor.red, position: 0.4);

    final ClassificationResult result = round.classify(ObjectColor.red);

    expect(result.verdict, ClassificationVerdict.correct);
    expect(result.pointsAwarded, 10);
    expect(round.score, 10);
    expect(round.lives, 3);
    expect(round.isGameOver, isFalse);
    expect(round.objects, isEmpty);
  });

  test('wrong classification adds 0 and spends one life', () {
    final Round round = Round();
    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.red);
    expect(round.score, 10);

    round.spawn(color: ObjectColor.blue, position: 0.5);
    final ClassificationResult result = round.classify(ObjectColor.yellow);

    expect(result.verdict, ClassificationVerdict.wrong);
    expect(result.pointsAwarded, 0);
    expect(round.score, 10);
    expect(round.lives, 2);
    expect(round.isGameOver, isFalse);
    expect(round.objects, isEmpty);
  });

  test('a third mistake ends the round', () {
    final Round round = Round();
    for (var i = 0; i < 2; i++) {
      round.spawn(color: ObjectColor.red, position: 0.5);
      final ClassificationResult early = round.classify(ObjectColor.blue);
      expect(early.roundEnded, isFalse);
      expect(round.isGameOver, isFalse);
    }

    round.spawn(color: ObjectColor.red, position: 0.5);
    final ClassificationResult last = round.classify(ObjectColor.blue);

    expect(last.verdict, ClassificationVerdict.wrong);
    expect(last.pointsAwarded, 0);
    expect(last.roundEnded, isTrue);
    expect(round.lives, 0);
    expect(round.score, 0);
    expect(round.isGameOver, isTrue);
    expect(round.spawn(color: ObjectColor.yellow), isNull);
    expect(
      round.classify(ObjectColor.yellow).verdict,
      ClassificationVerdict.ignored,
    );
    round.tick(5);
    expect(round.lives, 0);
    expect(round.score, 0);
  });

  test('only the lead object is classified', () {
    final Round round = Round();
    round.spawn(color: ObjectColor.red, position: 0.25);
    round.spawn(color: ObjectColor.blue, position: 0.8);
    expect(round.lead?.color, ObjectColor.blue);

    final ClassificationResult matchedTrailing = round.classify(
      ObjectColor.red,
    );

    expect(matchedTrailing.verdict, ClassificationVerdict.wrong);
    expect(round.score, 0);
    expect(round.lives, 2);
    expect(round.objects, hasLength(1));
    expect(round.objects.single.color, ObjectColor.red);

    round.spawn(color: ObjectColor.yellow, position: 0.9);
    final ClassificationResult matchedLead = round.classify(ObjectColor.yellow);

    // 0.9 is inside the perfect zone: 10 plus the 5-point perfect bonus.
    expect(matchedLead.verdict, ClassificationVerdict.correct);
    expect(matchedLead.perfect, isTrue);
    expect(matchedLead.pointsAwarded, 15);
    expect(round.score, 15);
    expect(round.lives, 2);
    expect(round.objects, hasLength(1));
    expect(round.objects.single.color, ObjectColor.red);
  });

  test('an object that exits the belt unresolved spends a life', () {
    final Round round = timedRound();
    round.spawn(color: ObjectColor.yellow, position: 0.2);

    round.tick(0.5);

    expect(round.lives, 3);
    expect(round.score, 0);
    expect(round.objects, hasLength(1));
    expect(round.objects.single.position, lessThan(1));

    round.tick(0.5);

    expect(round.objects, isEmpty);
    expect(round.lives, 2);
    expect(round.score, 0);
    expect(round.isGameOver, isFalse);
  });

  test('three objects leaving together cost one life', () {
    final Round round = timedRound();
    round.spawn(color: ObjectColor.red, position: 0.5);
    round.spawn(color: ObjectColor.blue, position: 0.6);
    round.spawn(color: ObjectColor.yellow, position: 0.7);

    round.tick(0.5);

    expect(round.lives, 2);
    expect(round.isGameOver, isFalse);
    expect(round.score, 0);
    expect(round.objects, isEmpty);
  });

  test('a second classification is ignored when there is no lead object', () {
    final Round round = Round();
    expect(round.lead, isNull);

    final ClassificationResult empty = round.classify(ObjectColor.red);
    expect(empty.verdict, ClassificationVerdict.ignored);
    expect(empty.pointsAwarded, 0);
    expect(round.score, 0);
    expect(round.lives, 3);

    round.spawn(color: ObjectColor.blue, position: 0.4);
    round.classify(ObjectColor.blue);
    final ClassificationResult again = round.classify(ObjectColor.blue);

    expect(again.verdict, ClassificationVerdict.ignored);
    expect(round.score, 10);
    expect(round.lives, 3);
    expect(round.objects, isEmpty);
  });

  test('spawns stay on the configured interval after the opening object', () {
    final Round round = Round(
      config: const RoundConfig(beltSpeed: 0.05, spawnInterval: 1.5),
      scriptedColors: const <ObjectColor>[
        ObjectColor.red,
        ObjectColor.blue,
        ObjectColor.yellow,
      ],
    );
    round.begin();

    expect(round.objects, hasLength(1));
    expect(round.objects.single.color, ObjectColor.red);

    round.tick(1.5);

    expect(round.objects, hasLength(2));
    expect(round.objects.first.color, ObjectColor.red);
    expect(round.objects.first.position, greaterThan(0));
    expect(round.objects.last.color, ObjectColor.blue);
    expect(round.objects.last.position, 0);
    expect(round.lead?.color, ObjectColor.red);

    round.tick(1.5);

    expect(round.objects, hasLength(3));
    expect(round.objects.last.color, ObjectColor.yellow);
    expect(round.lead?.color, ObjectColor.red);
  });

  test('restart clears the score and restores 3 lives', () {
    final Round round = Round(
      scriptedColors: const <ObjectColor>[ObjectColor.red, ObjectColor.blue],
    );
    round.begin();
    round.classify(ObjectColor.red);
    round.spawn(color: ObjectColor.yellow, position: 0.4);
    round.classify(ObjectColor.red);
    expect(round.score, 10);
    expect(round.lives, 2);

    round.restart();

    expect(round.score, 0);
    expect(round.lives, 3);
    expect(round.isGameOver, isFalse);
    expect(round.objects, hasLength(1));
    expect(round.objects.single.color, ObjectColor.red);
  });

  test('a second down for the same pointer is ignored', () {
    final TapGuard guard = TapGuard();
    expect(guard.accept(7), isTrue);
    expect(guard.accept(7), isFalse);
    expect(guard.accept(8), isTrue);
    guard.release(7);
    expect(guard.accept(7), isTrue);
    guard.clear();
    expect(guard.accept(8), isTrue);
  });
}
