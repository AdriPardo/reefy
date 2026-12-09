import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/missions.dart' show dateSeed;
import 'package:reefy/progression/player_save.dart';

/// Why a coin purchase did not change the save.
enum ShopDenial {
  none,
  unknown,
  alreadyOwned,
  notForCoins,
  cannotAfford,
  dealGone,
}

class ShopResult {
  const ShopResult(this.save, this.denial);

  final PlayerSave save;
  final ShopDenial denial;

  bool get purchased => denial == ShopDenial.none;
}

/// Spends coins on a cosmetic. This function cannot see a round, so a
/// purchase cannot change points or lives.
ShopResult buyCosmetic(PlayerSave save, String id) {
  final Cosmetic? cosmetic = cosmeticById(id);
  if (cosmetic == null) {
    return ShopResult(save, ShopDenial.unknown);
  }
  if (save.owns(id)) {
    return ShopResult(save, ShopDenial.alreadyOwned);
  }
  final int? price = cosmetic.coinPrice;
  if (price == null) {
    return ShopResult(save, ShopDenial.notForCoins);
  }
  if (save.coins < price) {
    return ShopResult(save, ShopDenial.cannotAfford);
  }
  return ShopResult(
    save.copyWith(
      coins: save.coins - price,
      unlockedCosmetics: <String>[...save.unlockedCosmetics, id],
    ),
    ShopDenial.none,
  );
}

/// Selects an owned cosmetic. An unowned id leaves the save unchanged.
PlayerSave selectCosmetic(PlayerSave save, String id) {
  final Cosmetic? cosmetic = cosmeticById(id);
  if (cosmetic == null || !save.owns(id)) {
    return save;
  }
  return switch (cosmetic.slot) {
    CosmeticSlot.theme => save.copyWith(selectedTheme: id),
    CosmeticSlot.objectSkin => save.copyWith(selectedObjectSkin: id),
    CosmeticSlot.container => save.copyWith(selectedContainer: id),
    CosmeticSlot.background => save.copyWith(selectedBackground: id),
    CosmeticSlot.title => save.copyWith(selectedTitle: id),
  };
}

/// Share of the list price the daily deal charges.
const double dealDiscount = 0.3;

/// Today's discounted look: one unowned coin look picked from [date], the
/// same for everyone that day. Null once bought today or when nothing is left.
Cosmetic? dailyDealFor(PlayerSave save, String date) {
  if (save.dealDate == date) {
    return null;
  }
  final List<Cosmetic> candidates = <Cosmetic>[
    for (final Cosmetic cosmetic in cosmeticCatalog)
      if (cosmetic.soldForCoins && !save.owns(cosmetic.id)) cosmetic,
  ];
  if (candidates.isEmpty) {
    return null;
  }
  return candidates[dateSeed('deal:$date') % candidates.length];
}

/// The deal price: [dealDiscount] off, rounded down to a multiple of 5.
int dealPrice(Cosmetic cosmetic) {
  final int price = cosmetic.coinPrice ?? 0;
  final int discounted = (price * (1 - dealDiscount)).floor();
  return discounted - discounted % 5;
}

/// Buys today's deal at [dealPrice]. Only once per local day.
ShopResult buyDailyDeal(PlayerSave save, String date) {
  final Cosmetic? deal = dailyDealFor(save, date);
  if (deal == null) {
    return ShopResult(save, ShopDenial.dealGone);
  }
  final int price = dealPrice(deal);
  if (save.coins < price) {
    return ShopResult(save, ShopDenial.cannotAfford);
  }
  return ShopResult(
    save.copyWith(
      coins: save.coins - price,
      unlockedCosmetics: <String>[...save.unlockedCosmetics, deal.id],
      dealDate: date,
    ),
    ShopDenial.none,
  );
}

/// Booster charges for sale with coins.
enum BoosterItem { secondChance, slowMotion }

int boosterPrice(BoosterItem item) {
  return switch (item) {
    BoosterItem.secondChance => 200,
    BoosterItem.slowMotion => 120,
  };
}

/// Charges in a booster pack.
const int boosterPackSize = 3;

/// Price of [count] charges. Packs cost 20% less, rounded down to 5.
int boosterPackPrice(BoosterItem item, int count) {
  final int full = boosterPrice(item) * count;
  if (count <= 1) {
    return full;
  }
  final int discounted = (full * 0.8).floor();
  return discounted - discounted % 5;
}

/// Buys [count] booster charges with coins.
ShopResult buyBooster(PlayerSave save, BoosterItem item, {int count = 1}) {
  if (count < 1) {
    return ShopResult(save, ShopDenial.unknown);
  }
  final int price = boosterPackPrice(item, count);
  if (save.coins < price) {
    return ShopResult(save, ShopDenial.cannotAfford);
  }
  return ShopResult(switch (item) {
    BoosterItem.secondChance => save.copyWith(
      coins: save.coins - price,
      secondChanceCharges: save.secondChanceCharges + count,
    ),
    BoosterItem.slowMotion => save.copyWith(
      coins: save.coins - price,
      slowMotionCharges: save.slowMotionCharges + count,
    ),
  }, ShopDenial.none);
}
