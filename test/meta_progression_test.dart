import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/game/presentation.dart';
import 'package:reefy/progression/achievements.dart';
import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/missions.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/progression/shop.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/shell/strings.dart';

Round sortedRound(int count) {
  final Round round = Round(
    config: const RoundConfig(beltSpeed: 0.2, spawnInterval: 60),
  )..begin();
  round.objects.clear();
  for (var i = 0; i < count; i++) {
    round.spawn(color: ObjectColor.red, position: 0.2);
    round.classify(ObjectColor.red);
  }
  return round;
}

void main() {
  group('catalog', () {
    test('every theme has colors and every look a Spanish name', () {
      for (final Cosmetic c in cosmeticCatalog) {
        if (c.slot == CosmeticSlot.theme) {
          expect(themeColors[c.id], isNotNull, reason: c.id);
        }
        if (c.slot == CosmeticSlot.title || c.id.startsWith('skin.')) {
          expect(Strings.spanish.cosmeticName(c), isNot(c.name), reason: c.id);
        }
      }
    });

    test('ids are unique and every look has a way to get it', () {
      final Set<String> ids = <String>{};
      for (final Cosmetic c in cosmeticCatalog) {
        expect(ids.add(c.id), isTrue, reason: c.id);
        final int sources = <bool>[
          c.ownedByDefault,
          c.coinPrice != null,
          c.unlockLevel != null,
          c.achievementId != null,
        ].where((bool b) => b).length;
        expect(sources, greaterThanOrEqualTo(1), reason: c.id);
      }
    });

    test('achievement titles point at real achievements and tiers', () {
      for (final Cosmetic c in cosmeticCatalog) {
        final String? id = c.achievementId;
        if (id == null) {
          continue;
        }
        final AchievementDefinition? a = achievementById(id);
        expect(a, isNotNull, reason: c.id);
        expect(c.achievementTier, inInclusiveRange(1, a!.tierCount));
        expect(a.titleAt(c.achievementTier!), c.id);
      }
      for (final AchievementDefinition a in achievementCatalog) {
        for (var i = 1; i < a.targets.length; i++) {
          expect(a.targets[i], greaterThan(a.targets[i - 1]), reason: a.id);
        }
      }
    });

    test('the shop has long-term goals', () {
      final int total = cosmeticCatalog
          .where((Cosmetic c) => c.soldForCoins)
          .fold<int>(0, (int sum, Cosmetic c) => sum + c.coinPrice!);
      expect(total, greaterThan(40000));
      expect(
        cosmeticCatalog.where((Cosmetic c) => (c.coinPrice ?? 0) >= 2000),
        hasLength(greaterThanOrEqualTo(5)),
      );
    });
  });

  group('achievements', () {
    test('a finished round counts lifetime stats and reaches tiers', () {
      final PlayerProgress progress = PlayerProgress(
        clock: FixedClock(DateTime(2026, 12, 2, 10)),
      );
      progress.replaceSave(
        progress.save.copyWith(
          stats: <String, int>{LifetimeStat.sorted.name: 995},
        ),
      );
      final RoundSettlement done = progress.finish(sortedRound(10));
      expect(progress.save.stats[LifetimeStat.sorted.name], 1005);
      expect(
        progress.save.stats[LifetimeStat.coinsEarned.name],
        greaterThan(0),
      );
      expect(done.achievementsReached, contains((id: 'sorted', tier: 1)));
      expect(progress.claimableAchievements, greaterThanOrEqualTo(1));
    });

    test('tiers are claimed one at a time and grant titles', () {
      final PlayerSave save = const PlayerSave.initial().copyWith(
        stats: <String, int>{LifetimeStat.sorted.name: 25000},
      );
      AchievementClaim claim = claimAchievementTier(save, 'sorted');
      expect(claim.tier, 1);
      expect(claim.coins, defaultTierRewards[0]);
      claim = claimAchievementTier(claim.save, 'sorted');
      claim = claimAchievementTier(claim.save, 'sorted');
      expect(claim.tier, 3);
      expect(claim.titleId, CosmeticIds.titleSorter);
      expect(claim.save.owns(CosmeticIds.titleSorter), isTrue);
      final AchievementClaim none = claimAchievementTier(claim.save, 'sorted');
      expect(none.granted, isFalse);
      expect(
        selectCosmetic(claim.save, CosmeticIds.titleSorter).selectedTitle,
        CosmeticIds.titleSorter,
      );
    });

    test('looks owned and the best streak read from the save', () {
      final PlayerSave save = const PlayerSave.initial().copyWith(
        dailyStreak: 4,
        stats: <String, int>{LifetimeStat.bestStreak.name: 9},
      );
      expect(statValue(save, LifetimeStat.bestStreak), 9);
      expect(statValue(save, LifetimeStat.looksOwned), 4);
    });
  });

  group('weekly missions', () {
    test('the week starts on Monday', () {
      expect(weekStart('2026-12-02'), '2026-11-30');
      expect(weekStart('2026-11-30'), '2026-11-30');
      expect(weekStart('2026-12-06'), '2026-11-30');
      expect(weekStart('2027-01-01'), '2026-12-28');
      expect(weeklyMissionsFor('2026-11-30'), hasLength(3));
    });

    test('progress carries across days and resets next week', () {
      final FixedClock clock = FixedClock(DateTime(2026, 11, 30, 10));
      final PlayerProgress progress = PlayerProgress(clock: clock);
      progress.finish(sortedRound(5));
      clock.instant = DateTime(2026, 12, 3, 10);
      progress.finish(sortedRound(5));
      final List<MissionStatus> week = progress.weeklyMissions();
      expect(week.any((MissionStatus m) => m.progress > 0), isTrue);
      clock.instant = DateTime(2026, 12, 7, 10);
      expect(
        progress.weeklyMissions().every((MissionStatus m) => m.progress == 0),
        isTrue,
      );
    });

    test('a finished weekly mission pays once', () {
      final FixedClock clock = FixedClock(DateTime(2026, 12, 2, 10));
      final PlayerProgress progress = PlayerProgress(clock: clock);
      final List<MissionStatus> week = progress.weeklyMissions();
      progress.replaceSave(
        progress.save.copyWith(
          weeklyDate: progress.thisWeek,
          weeklyProgress: <int>[
            for (final MissionStatus m in week) m.definition.target,
          ],
          weeklyClaimed: <bool>[false, false, false],
        ),
      );
      final int coins = progress.claimWeeklyMission(0);
      expect(coins, week[0].definition.rewardCoins);
      expect(progress.claimWeeklyMission(0), 0);
      expect(progress.save.stats[LifetimeStat.missions.name], 1);
    });
  });

  group('economy', () {
    test('round coins grow with the square root of the score', () {
      final PlayerProgress progress = PlayerProgress();
      expect(progress.economy.coinsForRound(0), 2);
      expect(progress.economy.coinsForRound(6000), 11);
      expect(progress.economy.coinsForRound(50000), 29);
      expect(progress.economy.coinsForRound(10000000), 50);
    });

    test('exclusive looks are never sold', () {
      for (final Cosmetic c in cosmeticCatalog) {
        if (c.achievementId != null) {
          expect(c.coinPrice, isNull, reason: c.id);
        }
      }
      expect(cosmeticById(CosmeticIds.themeObsidian)!.achievementTier, 5);
    });
  });

  group('shop', () {
    test('the daily deal is discounted and sells once a day', () {
      final PlayerSave rich = const PlayerSave.initial().copyWith(coins: 20000);
      final Cosmetic? deal = dailyDealFor(rich, '2026-12-02');
      expect(deal, isNotNull);
      expect(dealPrice(deal!), lessThan(deal.coinPrice!));
      final ShopResult bought = buyDailyDeal(rich, '2026-12-02');
      expect(bought.purchased, isTrue);
      expect(bought.save.owns(deal.id), isTrue);
      expect(bought.save.coins, 20000 - dealPrice(deal));
      expect(dailyDealFor(bought.save, '2026-12-02'), isNull);
      expect(
        buyDailyDeal(bought.save, '2026-12-02').denial,
        ShopDenial.dealGone,
      );
      expect(dailyDealFor(bought.save, '2026-12-03'), isNotNull);
    });

    test('booster packs cost less per charge', () {
      final int single = boosterPackPrice(BoosterItem.slowMotion, 1);
      final int pack = boosterPackPrice(BoosterItem.slowMotion, 3);
      expect(pack, lessThan(single * 3));
      final ShopResult result = buyBooster(
        const PlayerSave.initial().copyWith(coins: pack),
        BoosterItem.slowMotion,
        count: 3,
      );
      expect(result.purchased, isTrue);
      expect(result.save.slowMotionCharges, 4);
      expect(result.save.coins, 0);
    });
  });

  group('save', () {
    test('version 4 fields round-trip and version 3 saves migrate', () {
      final PlayerSave save = const PlayerSave.initial().copyWith(
        stats: <String, int>{'sorted': 12},
        achievementTiers: <String, int>{'sorted': 1},
        weeklyDate: '2026-11-30',
        weeklyProgress: <int>[1, 2, 3],
        weeklyClaimed: <bool>[true, false, false],
        dealDate: '2026-12-02',
        unlockedCosmetics: <String>[
          ...defaultUnlockedCosmetics,
          CosmeticIds.titleSorter,
        ],
        selectedTitle: CosmeticIds.titleSorter,
      );
      final PlayerSave back = PlayerSave.decode(save.encode());
      expect(back.stats['sorted'], 12);
      expect(back.achievementTiers['sorted'], 1);
      expect(back.weeklyProgress, <int>[1, 2, 3]);
      expect(back.weeklyClaimed, <bool>[true, false, false]);
      expect(back.dealDate, '2026-12-02');
      expect(back.selectedTitle, CosmeticIds.titleSorter);

      final PlayerSave old = PlayerSave.decode(
        '{"saveVersion": 3, "coins": 50, "selectedTitle": "title.tycoon"}',
      );
      expect(old.migrated, isTrue);
      expect(old.stats, isEmpty);
      expect(old.selectedTitle, CosmeticIds.titleRookie);
      expect(old.owns(CosmeticIds.titleRookie), isTrue);
    });
  });
}
