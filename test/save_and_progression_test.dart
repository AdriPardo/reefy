import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/core/product_info.dart';
import 'package:reefy/game/presentation.dart';
import 'package:reefy/progression/boosters.dart';
import 'package:reefy/progression/challenges.dart';
import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/daily_rewards.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/progression/save_store.dart';
import 'package:reefy/progression/shop.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_result.dart';

void main() {
  test('first launch uses defaults', () async {
    final Directory dir = await Directory.systemTemp.createTemp('reefy_new');
    addTearDown(() => dir.delete(recursive: true));
    final SaveRepository repository = SaveRepository(FileSaveStore(dir));

    final PlayerSave save = await repository.load();

    expect(save.saveVersion, ProductInfo.saveVersion);
    expect(save.coins, 0);
    expect(save.bestScore, 0);
    expect(save.totalGames, 0);
    expect(save.hintSeen, isFalse);
    expect(save.secondChanceCharges, 1);
    expect(save.owns(CosmeticIds.themeInk), isTrue);
    expect(await File('${dir.path}/player_save.json').exists(), isFalse);
  });

  test('version 1 migrates and keeps the fields it had', () async {
    final Directory dir = await Directory.systemTemp.createTemp('reefy_v1');
    addTearDown(() => dir.delete(recursive: true));
    final File primary = File('${dir.path}/player_save.json');
    await primary.writeAsString('''
{
  "saveVersion": 1,
  "coins": 18,
  "bestScore": 40,
  "totalGames": 2,
  "totalPoints": 80,
  "unlockedCosmetics": ["theme.ink"],
  "completedChallenges": ["score.50"],
  "selectedTheme": "theme.ink",
  "selectedObjectSkin": "skin.classic",
  "adsRemoved": false,
  "lastDailyRewardDate": "2026-11-30"
}
''');
    final SaveRepository repository = SaveRepository(FileSaveStore(dir));

    final PlayerSave save = await repository.load();

    expect(save.saveVersion, ProductInfo.saveVersion);
    expect(save.migrated, isTrue);
    expect(save.coins, 18);
    expect(save.bestScore, 40);
    expect(save.totalPoints, 80);
    expect(save.completedChallenges, <String>['score.50']);
    expect(save.lastDailyRewardDate, '2026-11-30');
    expect(save.musicVolume, 0.7);
    expect(save.effectsVolume, 1);
    expect(save.hintSeen, isFalse);
    expect(save.selectedContainer, CosmeticIds.containerClassic);
    final PlayerSave reread = PlayerSave.decode(await primary.readAsString());
    expect(reread.saveVersion, ProductInfo.saveVersion);
    expect(reread.coins, 18);
  });

  test(
    'corrupt primary falls back to the backup and does not replace it',
    () async {
      final Directory dir = await Directory.systemTemp.createTemp('reefy_bak');
      addTearDown(() => dir.delete(recursive: true));
      final SaveRepository repository = SaveRepository(FileSaveStore(dir));
      await repository.save(
        const PlayerSave.initial().copyWith(coins: 7, bestScore: 15),
      );
      await repository.save(
        const PlayerSave.initial().copyWith(coins: 11, bestScore: 15),
      );
      final File primary = File('${dir.path}/player_save.json');
      final File backup = File('${dir.path}/player_save.json.bak');
      final String backupBefore = await backup.readAsString();
      await primary.writeAsString('{not json');

      final PlayerSave loaded = await repository.load();

      expect(loaded.coins, 7);
      expect(loaded.bestScore, 15);
      expect(await backup.readAsString(), backupBefore);
      expect(PlayerSave.decode(await primary.readAsString()).coins, 7);
    },
  );

  test(
    'corrupt primary with no backup keeps defaults and the bad file',
    () async {
      final Directory dir = await Directory.systemTemp.createTemp('reefy_bad');
      addTearDown(() => dir.delete(recursive: true));
      final File primary = File('${dir.path}/player_save.json');
      await primary.writeAsString('CORRUPT');
      final SaveRepository repository = SaveRepository(FileSaveStore(dir));

      final PlayerSave loaded = await repository.load();

      expect(loaded.coins, 0);
      expect(loaded.bestScore, 0);
      expect(await primary.readAsString(), 'CORRUPT');
      expect(await File('${dir.path}/player_save.json.bak').exists(), isFalse);
    },
  );

  test('personal best updates only when the score is higher', () {
    final PlayerProgress progress = PlayerProgress(
      initial: const PlayerSave.initial().copyWith(bestScore: 30),
    );
    expect(progress.noteScore(30), isFalse);
    expect(progress.save.bestScore, 30);
    expect(progress.noteScore(31), isTrue);
    expect(progress.save.bestScore, 31);
  });

  test('a finished round pays coins once and a challenge pays once', () {
    final PlayerProgress progress = PlayerProgress();
    final Round round = Round(
      config: const RoundConfig(
        spawnInterval: 30,
        difficultySteps: <DifficultyStep>[],
      ),
    );
    for (var i = 0; i < 5; i++) {
      round.spawn(color: ObjectColor.red, position: 0.2);
      round.classify(ObjectColor.red);
    }
    expect(round.score, 60);
    // Round challenges are hard now: a 60-point start completes none.
    expect(progress.observe(round), isEmpty);
    expect(progress.save.coins, 0);

    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.blue);
    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.blue);
    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.blue);
    expect(round.isGameOver, isTrue);

    final RoundSettlement settlement = progress.finish(round);
    expect(settlement.roundCoins, progress.economy.coinsForRound(60));
    expect(settlement.challengeIds, contains('games.1'));
    expect(
      progress.save.completedChallenges.where((String id) => id == 'games.1'),
      hasLength(1),
    );
    expect(progress.save.totalGames, 1);
    final int coins =
        progress.economy.coinsForRound(60) +
        challengeById('games.1')!.rewardCoins;
    expect(progress.save.coins, coins);
    expect(progress.observe(round), isEmpty);
    expect(progress.save.coins, coins);
  });

  test(
    'the evaluator reads a round result and ignores how it was produced',
    () {
      const RoundResult result = RoundResult(
        score: 25000,
        bestCombo: 30,
        bestCleanStreak: 30,
        mistakes: 0,
        objectsSorted: 100,
        durationSeconds: 150,
        difficultyStep: 2,
        scoreMarks: <ScoreMark>[ScoreMark(score: 3000, elapsedSeconds: 50)],
        gameOver: true,
      );
      expect(
        challengeMet(challengeById('score.20000')!, result, totalGames: 0),
        isTrue,
      );
      expect(
        challengeMet(challengeById('combo.25')!, result, totalGames: 0),
        isTrue,
      );
      expect(
        challengeMet(challengeById('clean.30')!, result, totalGames: 0),
        isTrue,
      );
      expect(
        challengeMet(challengeById('objects.100')!, result, totalGames: 0),
        isTrue,
      );
      expect(
        challengeMet(challengeById('timed.3000')!, result, totalGames: 0),
        isTrue,
      );
      expect(
        challengeMet(challengeById('games.1')!, result, totalGames: 0),
        isFalse,
      );
      expect(
        challengeMet(challengeById('games.1')!, result, totalGames: 1),
        isTrue,
      );
      expect(challengeCatalog.length, greaterThanOrEqualTo(30));
    },
  );

  test('daily claim follows the local date and never requires a round', () {
    final FixedClock clock = FixedClock(DateTime(2026, 12, 1, 9));
    final PlayerProgress progress = PlayerProgress(clock: clock);
    expect(progress.dailyAvailable(), isTrue);
    expect(progress.claimDaily(), 15);
    expect(progress.claimDaily(), 0);
    expect(progress.dailyAvailable(), isFalse);
    expect(progress.save.coins, 15);
    expect(progress.save.dailyStreak, 1);

    clock.instant = DateTime(2026, 12, 2, 0, 5);
    expect(progress.dailyAvailable(), isTrue);
    expect(progress.claimDaily(), 20);
    expect(progress.save.lastDailyRewardDate, '2026-12-02');
    expect(progress.save.dailyStreak, 2);

    // Missing a day starts the calendar again from day 1.
    clock.instant = DateTime(2026, 12, 4, 10);
    expect(progress.claimDaily(), 15);
    expect(progress.save.dailyStreak, 1);

    final DailyRewardTrack track = const DailyRewardTrack(coins: <int>[4, 6]);
    final DailyClaim extra = track.claimExtra(
      const PlayerSave.initial().copyWith(lastDailyRewardDate: '2026-12-02'),
    );
    expect(extra.coins, 4);
    expect(extra.save.lastDailyRewardDate, '2026-12-02');
    expect(extra.save.dailyRewardIndex, 1);
  });

  test('a cosmetic does not change points or lives', () {
    final PlayerSave bought = const PlayerSave.initial().copyWith(
      coins: 1000,
      selectedTheme: CosmeticIds.themeInk,
    );
    final ShopResult tide = buyCosmetic(bought, CosmeticIds.themeTide);
    expect(tide.purchased, isTrue);
    expect(tide.save.coins, 750);
    final ShopResult diamond = buyCosmetic(tide.save, CosmeticIds.skinDiamond);
    expect(diamond.purchased, isTrue);
    final PlayerSave selected = selectCosmetic(
      selectCosmetic(diamond.save, CosmeticIds.themeTide),
      CosmeticIds.skinDiamond,
    );
    expect(selected.selectedTheme, CosmeticIds.themeTide);
    expect(selected.selectedObjectSkin, CosmeticIds.skinDiamond);

    final Presentation look = resolvePresentation(
      themeId: selected.selectedTheme,
      objectSkinId: selected.selectedObjectSkin,
      containerId: selected.selectedContainer,
      backgroundId: selected.selectedBackground,
    );
    expect(look.objectShape, ObjectShape.diamond);
    expect(look.background, isNot(Presentation.classic.background));

    const RoundConfig config = RoundConfig(difficultySteps: <DifficultyStep>[]);
    final Round round = Round(config: config);
    round.spawn(color: ObjectColor.red, position: 0.4);
    round.classify(ObjectColor.red);
    expect(round.score, config.pointsPerCorrect);
    expect(round.lives, config.startingLives);
    expect(round.beltSpeed, config.beltSpeed);

    expect(
      buyCosmetic(const PlayerSave.initial(), CosmeticIds.themeTide).denial,
      ShopDenial.cannotAfford,
    );
    expect(
      buyCosmetic(tide.save, CosmeticIds.themeNoir).denial,
      ShopDenial.notForCoins,
    );
  });

  test('second chance restores one life once and slow motion wears off', () {
    const RoundConfig config = RoundConfig(
      beltSpeed: 1,
      spawnInterval: 30,
      difficultySteps: <DifficultyStep>[],
      slowMotionFactor: 0.5,
      slowMotionSeconds: 1,
      speedGrowth: 0,
      gapGrowth: 0,
    );
    final Round round = Round(config: config);
    PlayerSave save = const PlayerSave.initial().copyWith(
      secondChanceCharges: 2,
      slowMotionCharges: 1,
    );
    const SecondChanceBooster chance = SecondChanceBooster();
    const SlowMotionBooster slow = SlowMotionBooster();
    expect(chance.canUse(round, save), isFalse);

    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.blue);
    expect(round.lives, 2);
    save = chance.use(round, save)!;
    expect(round.lives, 3);
    expect(round.secondChanceUsed, isTrue);
    expect(save.secondChanceCharges, 1);
    expect(chance.use(round, save), isNull);

    round.spawn(color: ObjectColor.red, position: 0);
    expect(slow.use(round, save), isNotNull);
    round.tick(0.4);
    expect(round.beltSpeed, 0.5);
    expect(round.spawnInterval, 30);
    expect(round.objects.last.position, closeTo(0.2, 0.000001));
    round.tick(0.4);
    expect(round.elapsed, closeTo(0.8, 0.000001));
    expect(round.beltSpeed, 0.5);
    round.tick(0.4);
    expect(round.beltSpeed, 1);
    expect(round.score, 0);
    expect(round.lives, 3);
  });
}
