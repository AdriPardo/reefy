import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/levels.dart';
import 'package:reefy/progression/missions.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/progression/shop.dart';
import 'package:reefy/rules/classification.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_event.dart';

Round quiet({List<DifficultyStep> steps = const <DifficultyStep>[]}) {
  return Round(
    config: RoundConfig(
      beltSpeed: 0.2,
      spawnInterval: 60,
      noveltyGap: 0,
      difficultySteps: steps,
    ),
  )..begin();
}

void main() {
  group('special objects', () {
    test('a wild object is correct in any container and scores double', () {
      final Round round = quiet();
      round.objects.clear();
      round.spawn(color: ObjectColor.red, kind: ObjectKind.wild, position: 0.2);
      final ClassificationResult result = round.classify(ObjectColor.yellow);
      expect(result.verdict, ClassificationVerdict.correct);
      expect(result.pointsAwarded, 20);
      expect(round.combo, 1);
    });

    test('tapping a bomb costs a life, letting it pass scores', () {
      final Round round = quiet();
      round.objects.clear();
      round.spawn(color: ObjectColor.red, kind: ObjectKind.bomb, position: 0.3);
      final ClassificationResult tapped = round.classify(ObjectColor.red);
      expect(tapped.verdict, ClassificationVerdict.wrong);
      expect(round.lives, 2);
      expect(round.lastEvent, RoundEvent.bomb);

      round.spawn(
        color: ObjectColor.blue,
        kind: ObjectKind.bomb,
        position: 0.95,
      );
      round.tick(1);
      expect(round.lives, 2);
      expect(round.bombsDodged, 1);
      expect(round.score, round.config.dodgePoints);
      expect(round.lastEvent, RoundEvent.dodged);
    });

    test('a chameleon switches color halfway down the belt', () {
      final Round round = quiet();
      round.objects.clear();
      final chameleon = round.spawn(
        color: ObjectColor.red,
        kind: ObjectKind.chameleon,
        position: 0.3,
      )!;
      final ObjectColor next = chameleon.alternateColor!;
      expect(next, isNot(ObjectColor.red));
      round.tick(0.5);
      expect(chameleon.color, ObjectColor.red);
      round.tick(0.6);
      expect(chameleon.switched, isTrue);
      expect(chameleon.color, next);
      expect(round.classify(next).verdict, ClassificationVerdict.correct);
    });

    test('a coin object adds a collected coin', () {
      final Round round = quiet();
      round.objects.clear();
      round.spawn(
        color: ObjectColor.blue,
        kind: ObjectKind.coin,
        position: 0.2,
      );
      round.classify(ObjectColor.blue);
      expect(round.coinsCollected, 1);
    });
  });

  group('perfect and fever', () {
    test('a late sort is perfect and scores the bonus', () {
      final Round round = quiet();
      round.objects.clear();
      round.spawn(color: ObjectColor.red, position: 0.5);
      expect(round.classify(ObjectColor.red).perfect, isFalse);
      round.spawn(color: ObjectColor.red, position: 0.8);
      final ClassificationResult late = round.classify(ObjectColor.red);
      expect(late.perfect, isTrue);
      expect(late.pointsAwarded, 15);
      expect(round.perfectSorts, 1);
    });

    test(
      'fever starts every 15 in a row, doubles points, and a mistake ends it',
      () {
        final Round round = quiet();
        round.objects.clear();
        for (var i = 0; i < 15; i++) {
          round.spawn(color: ObjectColor.red, position: 0.2);
          round.classify(ObjectColor.red);
        }
        expect(round.feverActive, isTrue);
        expect(round.feversReached, 1);
        round.spawn(color: ObjectColor.red, position: 0.2);
        // Combo 16 is x3, then fever doubles it.
        expect(round.classify(ObjectColor.red).pointsAwarded, 10 * 3 * 2);
        round.spawn(color: ObjectColor.red, position: 0.2);
        round.classify(ObjectColor.blue);
        expect(round.feverActive, isFalse);
      },
    );
  });

  group('rising difficulty', () {
    test('steps add a color, a second faster belt, and special kinds', () {
      final Round round = quiet(
        steps: const <DifficultyStep>[
          DifficultyStep(atSeconds: 1, colors: 4),
          DifficultyStep(atSeconds: 2, lanes: 2),
          DifficultyStep(atSeconds: 3, unlock: ObjectKind.bomb),
        ],
      );
      expect(round.activeColors, 3);
      expect(round.lanes, 1);
      round.tick(1);
      expect(round.activeColors, 4);
      expect(round.lastUnlock, RoundUnlock.color);
      expect(round.unlockSerial, 1);
      // The next spawn introduces the new color.
      expect(round.spawn()!.color, ObjectColor.green);
      // The belts stand still while the new color is announced.
      expect(round.frozen, isTrue);
      round.tick(2.2);
      expect(round.frozen, isFalse);
      round.tick(1);
      expect(round.lanes, 2);
      expect(round.lastUnlock, RoundUnlock.lane);
      expect(round.laneSpeed(1), greaterThan(round.laneSpeed(0)));
      round.tick(2.2);
      round.tick(1);
      expect(round.unlockedKinds, contains(ObjectKind.bomb));
      expect(round.lastUnlockedKind, ObjectKind.bomb);
      expect(round.spawn()!.kind, ObjectKind.bomb);
    });

    test('an object on the faster belt can overtake and become the lead', () {
      final Round round = Round(
        config: const RoundConfig(
          spawnInterval: 60,
          openingLanes: 2,
          difficultySteps: <DifficultyStep>[],
        ),
      );
      final slow = round.spawn(color: ObjectColor.red, lane: 0, position: 0.4)!;
      final fast = round.spawn(
        color: ObjectColor.blue,
        lane: 1,
        position: 0.35,
      )!;
      expect(round.lead, same(slow));
      round.tick(1);
      expect(fast.position, greaterThan(slow.position));
      expect(round.lead, same(fast));
    });

    test('new colors only spawn once unlocked', () {
      final Round round = Round(
        random: Random(3),
        config: const RoundConfig(difficultySteps: <DifficultyStep>[]),
      );
      for (var i = 0; i < 200; i++) {
        expect(round.spawn()!.color.index, lessThan(3));
        round.objects.clear();
      }
    });
  });

  group('levels and missions', () {
    test('experience raises the level and grants each reward once', () {
      const LevelCurve curve = LevelCurve();
      expect(curve.levelFor(0), 1);
      expect(curve.levelFor(curve.costOf(1)), 2);
      expect(curve.xpIntoLevel(curve.costOf(1) + 5), 5);
      expect(rewardForLevel(3).cosmetics, contains(CosmeticIds.themeNoir));

      final PlayerProgress progress = PlayerProgress(
        clock: FixedClock(DateTime(2026, 12, 2, 10)),
      );
      final Round round = quiet();
      round.objects.clear();
      for (var i = 0; i < 40; i++) {
        round.spawn(color: ObjectColor.red, position: 0.2);
        round.classify(ObjectColor.red);
      }
      for (var i = 0; i < 3; i++) {
        round.spawn(color: ObjectColor.red, position: 0.2);
        round.classify(ObjectColor.blue);
      }
      final RoundSettlement settlement = progress.finish(round);
      expect(settlement.xpGained, greaterThan(0));
      expect(
        settlement.levelAfter,
        greaterThanOrEqualTo(settlement.levelBefore),
      );
      expect(progress.save.levelRewardsClaimed, progress.level);
      if (progress.level >= 3) {
        expect(progress.save.owns(CosmeticIds.themeNoir), isTrue);
      }
    });

    test('daily missions are the same for a date and track progress', () {
      expect(missionsFor('2026-12-02').length, 3);
      expect(
        missionsFor('2026-12-02').map((MissionDefinition m) => m.kind),
        missionsFor('2026-12-02').map((MissionDefinition m) => m.kind),
      );
      final FixedClock clock = FixedClock(DateTime(2026, 12, 2, 10));
      final PlayerProgress progress = PlayerProgress(clock: clock);
      expect(
        progress.missions().every((MissionStatus m) => m.progress == 0),
        isTrue,
      );
      for (var r = 0; r < 6; r++) {
        final Round round = quiet();
        round.objects.clear();
        for (var i = 0; i < 30; i++) {
          round.spawn(color: ObjectColor.values[i % 3], position: 0.8);
          round.classify(ObjectColor.values[i % 3]);
        }
        for (var i = 0; i < 3; i++) {
          round.spawn(color: ObjectColor.red, position: 0.2);
          round.classify(ObjectColor.blue);
        }
        progress.finish(round);
      }
      final MissionStatus easy = progress.missions().first;
      expect(easy.complete, isTrue);
      final int before = progress.save.coins;
      expect(progress.claimMission(0), easy.definition.rewardCoins);
      expect(progress.save.coins, before + easy.definition.rewardCoins);
      expect(progress.claimMission(0), 0);

      clock.instant = DateTime(2026, 12, 3, 10);
      expect(progress.missions().first.progress, 0);
    });

    test('boosters can be bought with coins', () {
      final PlayerSave save = const PlayerSave.initial().copyWith(coins: 250);
      final ShopResult life = buyBooster(save, BoosterItem.secondChance);
      expect(life.purchased, isTrue);
      expect(life.save.secondChanceCharges, 2);
      expect(life.save.coins, 250 - boosterPrice(BoosterItem.secondChance));
      expect(
        buyBooster(life.save, BoosterItem.secondChance).purchased,
        isFalse,
      );
    });

    test('the seventh streak day grants boosters', () {
      final FixedClock clock = FixedClock(DateTime(2026, 12, 1, 9));
      final PlayerProgress progress = PlayerProgress(clock: clock);
      for (var d = 0; d < 7; d++) {
        clock.instant = DateTime(2026, 12, 1 + d, 9);
        progress.claimDaily();
      }
      expect(progress.save.dailyStreak, 7);
      expect(progress.lastDailyGaveBoosters, isTrue);
      expect(progress.save.secondChanceCharges, 2);
    });

    test('version 2 saves migrate to version 3 defaults', () {
      final PlayerSave save = PlayerSave.decode(
        '{"saveVersion": 2, "coins": 12, "bestScore": 300}',
      );
      expect(save.migrated, isTrue);
      expect(save.coins, 12);
      expect(save.xp, 0);
      expect(save.hapticsOn, isTrue);
      expect(PlayerSave.decode(save.encode()).bestScore, 300);
    });
  });

  test('each in-round explanation shows only the first time, across saves', () {
    final PlayerProgress progress = PlayerProgress();
    expect(progress.firstTimeTip('kind_bomb'), isTrue);
    expect(progress.firstTimeTip('kind_bomb'), isFalse);
    expect(progress.firstTimeTip('kind_wild'), isTrue);

    final PlayerSave reloaded = PlayerSave.decode(progress.save.encode());
    expect(reloaded.seenTips, <String>['kind_bomb', 'kind_wild']);
    final PlayerProgress later = PlayerProgress(initial: reloaded);
    expect(later.firstTimeTip('kind_bomb'), isFalse);
    expect(later.firstTimeTip('kind_coin'), isTrue);
  });
}
