import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'swim_helpers.dart';

import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/levels.dart';
import 'package:reefy/progression/missions.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/progression/shop.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_event.dart';
import 'package:reefy/rules/swim_fish.dart';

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
  group('eating and dodging', () {
    test('a smaller fish is eaten, a bigger one costs a life', () {
      final Round round = quiet();
      round.objects.clear();
      final BiteResult? bite = eat(round, ObjectColor.blue);
      expect(bite?.verdict, BiteVerdict.ate);
      expect(bite?.pointsAwarded, 10);
      expect(round.combo, 1);
      expect(round.sortedOf(ObjectColor.blue), 1);
      expect(round.playerSize, greaterThan(1));
      final BiteResult? ouch = hurt(round);
      expect(ouch?.verdict, BiteVerdict.hurt);
      expect(round.lives, 2);
      expect(round.combo, 0);
      expect(round.lastEvent, RoundEvent.wrong);
    });

    test('right after a hit the player blinks and cannot be hurt', () {
      final Round round = quiet();
      round.objects.clear();
      hurt(round);
      expect(round.invulnerable, isTrue);
      final SwimFish big = round.spawnAtPlayer(sizeFactor: 2)!;
      expect(round.touch(big), isNull);
      expect(round.lives, 2);
      round.objects.clear();
      round.tick(2);
      expect(round.invulnerable, isFalse);
    });

    test('moving the finger moves the fish, never off screen', () {
      final Round round = quiet();
      round.objects.clear();
      final double startX = round.playerX;
      round.steerBy(0.2, 0);
      round.tick(1);
      expect(round.playerX, closeTo(startX + 0.2, 1e-6));
      round.steerBy(5, 5);
      round.tick(2);
      expect(round.playerX, lessThanOrEqualTo(1 - Round.playerRadius));
      expect(round.playerY, lessThanOrEqualTo(Round.maxPlayerY));
    });

    test('fish drift down and leave the screen', () {
      final Round round = quiet();
      round.objects.clear();
      final SwimFish fish = round.spawn(x: 0.1, y: 0.1, sizeFactor: 0.5)!;
      round.tick(1);
      expect(fish.y, greaterThan(0.1));
      round.tick(10);
      expect(round.objects, isNot(contains(fish)));
    });

    test('a golden fish is always edible and scores double', () {
      final Round round = quiet();
      round.objects.clear();
      final BiteResult? bite = eat(
        round,
        ObjectColor.red,
        ObjectKind.wild,
        1.5,
      );
      expect(bite?.verdict, BiteVerdict.ate);
      expect(bite!.pointsAwarded, greaterThanOrEqualTo(20));
    });

    test('a jellyfish stings, letting it pass scores', () {
      final Round round = quiet();
      round.objects.clear();
      final SwimFish jelly = round.spawnAtPlayer(
        kind: ObjectKind.bomb,
        sizeFactor: 0.3,
      )!;
      expect(round.edible(jelly), isFalse);
      expect(round.touch(jelly)?.verdict, BiteVerdict.hurt);
      expect(round.lives, 2);
      expect(round.lastEvent, RoundEvent.bomb);

      round.objects.clear();
      round.tick(2);
      round.spawn(kind: ObjectKind.bomb, x: 0.05, y: 1.05);
      round.tick(1);
      expect(round.bombsDodged, 1);
      expect(round.score, round.config.dodgePoints);
      expect(round.lastEvent, RoundEvent.dodged);
    });

    test('a pufferfish puffs up halfway down and is no longer edible', () {
      final Round round = quiet();
      round.objects.clear();
      final SwimFish puffer = round.spawn(
        kind: ObjectKind.chameleon,
        x: 0.1,
        y: 0.1,
      )!;
      expect(round.edible(puffer), isTrue);
      round.tick(3);
      expect(puffer.puffed, isTrue);
      expect(round.edible(puffer), isFalse);
    });

    test('a pearl fish adds a collected coin', () {
      final Round round = quiet();
      round.objects.clear();
      eat(round, ObjectColor.blue, ObjectKind.coin);
      expect(round.coinsCollected, 1);
    });

    test('an empty belly costs a life and refills', () {
      final Round round = Round(
        config: const RoundConfig(
          spawnInterval: 60,
          hungerSeconds: 2,
          safeOpeningSeconds: 0,
          difficultySteps: <DifficultyStep>[],
        ),
      )..begin();
      round.objects.clear();
      for (var i = 0; i < 25; i++) {
        round.tick(0.1);
      }
      expect(round.lives, 2);
      expect(round.livesLostToMisses, 1);
      expect(round.lastEvent, RoundEvent.miss);
      expect(round.hunger, greaterThan(0.5));
    });

    test('eating keeps the belly up', () {
      final Round round = quiet();
      round.objects.clear();
      round.hunger = 0.2;
      eat(round, ObjectColor.red);
      expect(round.hunger, greaterThan(0.4));
    });
  });

  group('big bites and frenzy', () {
    test('a fish nearly your size is a big bite with a bonus', () {
      final Round round = quiet();
      round.objects.clear();
      expect(eat(round, ObjectColor.red)!.perfect, isFalse);
      final BiteResult big = eat(
        round,
        ObjectColor.red,
        ObjectKind.normal,
        0.95,
      )!;
      expect(big.perfect, isTrue);
      expect(big.pointsAwarded, 15);
      expect(round.perfectSorts, 1);
    });

    test('frenzy starts every 15 in a row, lets you eat anything, and a hit ends it', () {
      final Round round = quiet();
      round.objects.clear();
      for (var i = 0; i < 15; i++) {
        eat(round, ObjectColor.red);
      }
      expect(round.feverActive, isTrue);
      expect(round.feversReached, 1);
      // Combo 16 is x3, then frenzy doubles it.
      expect(eat(round, ObjectColor.red)!.pointsAwarded, 10 * 3 * 2);
      final SwimFish big = round.spawnAtPlayer(sizeFactor: 2)!;
      expect(round.edible(big), isTrue);
      expect(round.touch(big)?.verdict, BiteVerdict.ate);
      final SwimFish jelly = round.spawnAtPlayer(kind: ObjectKind.bomb)!;
      expect(round.edible(jelly), isFalse);
      round.touch(jelly);
      expect(round.feverActive, isFalse);
    });

    test('growing doubles into a new stage', () {
      final Round round = quiet();
      round.objects.clear();
      var grew = false;
      for (var i = 0; i < 200 && !grew; i++) {
        grew = eat(round, ObjectColor.red, ObjectKind.normal, 0.9)!.grew;
      }
      expect(grew, isTrue);
      expect(round.growthStage, 1);
      expect(round.playerSize, greaterThanOrEqualTo(2));
    });
  });

  group('rising difficulty', () {
    test('steps add a species, shoals and special fish, one at a time', () {
      final Round round = quiet(
        steps: const <DifficultyStep>[
          DifficultyStep(atSeconds: 1, colors: 4),
          DifficultyStep(atSeconds: 2, wave: 2),
          DifficultyStep(atSeconds: 3, unlock: ObjectKind.bomb),
        ],
      );
      round.objects.clear();
      expect(round.activeColors, 3);
      round.tick(1);
      expect(round.activeColors, 4);
      expect(round.lastUnlock, RoundUnlock.color);
      expect(round.unlockSerial, 1);
      // The next spawn introduces the new species.
      expect(round.spawn()!.color, ObjectColor.green);
      // The reef stands still while the new species is announced.
      expect(round.frozen, isTrue);
      round.tick(2.2);
      expect(round.frozen, isFalse);
      round.tick(1);
      expect(round.wave, 2);
      expect(round.lastUnlock, RoundUnlock.wave);
      round.tick(2.2);
      round.tick(1);
      expect(round.unlockedKinds, contains(ObjectKind.bomb));
      expect(round.lastUnlockedKind, ObjectKind.bomb);
      expect(round.spawn()!.kind, ObjectKind.bomb);
    });

    test('speed keeps growing with no ceiling', () {
      final Round round = quiet();
      round.objects.clear();
      final double start = round.beltSpeed;
      for (var i = 0; i < 600; i++) {
        round.objects.clear();
        round.hunger = 1;
        round.tick(1);
      }
      expect(round.beltSpeed, greaterThan(start * 3.5));
    });

    test('currents are announced before they push', () {
      final Round round = quiet(
        steps: const <DifficultyStep>[
          DifficultyStep(atSeconds: 0.5, swaps: true),
        ],
      );
      var warned = false;
      var pushed = false;
      for (var i = 0; i < 400 && !pushed; i++) {
        round.objects.clear();
        round.hunger = 1;
        round.tick(0.1);
        if (round.currentWarning != 0) {
          warned = true;
          expect(round.currentDirection, 0);
        }
        if (round.currentDirection != 0) {
          pushed = true;
        }
      }
      expect(warned, isTrue);
      expect(pushed, isTrue);
      expect(round.swapSerial, 1);
    });

    test('new species only spawn once unlocked', () {
      final Round round = Round(
        random: Random(3),
        config: const RoundConfig(difficultySteps: <DifficultyStep>[]),
      );
      for (var i = 0; i < 200; i++) {
        expect(round.spawn()!.color.index, lessThan(3));
        round.objects.clear();
      }
    });

    test('the opening seconds only bring fish you can eat', () {
      final Round round = Round(
        random: Random(5),
        config: const RoundConfig(difficultySteps: <DifficultyStep>[]),
      )..begin();
      for (var i = 0; i < 50; i++) {
        final SwimFish fish = round.spawn()!;
        expect(round.edible(fish), isTrue);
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
        eat(round, ObjectColor.red);
      }
      for (var i = 0; i < 3; i++) {
        hurt(round);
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
          eat(round, ObjectColor.values[i % 3]);
        }
        for (var i = 0; i < 3; i++) {
          hurt(round);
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
