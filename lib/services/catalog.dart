import 'package:reefy/progression/player_save.dart';

/// What a real-money product is. There are no subscriptions.
enum StoreProductKind { removeAds, coinPack, bundle }

/// A product sold for real money through the App Store or Google Play.
///
/// The price the player sees always comes from the store, in their own
/// currency. [referencePriceCents] is the euro tier to pick in App Store
/// Connect and Play Console, and what tests check.
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.kind,
    required this.referencePriceCents,
    required this.consumable,
    this.coins = 0,
    this.secondChance = 0,
    this.slowMotion = 0,
    this.bonusPercent = 0,
    this.highlight = false,
  });

  /// Short id used in the save and in analytics.
  final String id;
  final StoreProductKind kind;
  final int referencePriceCents;

  /// Consumables can be bought again. The rest are bought once and restored.
  final bool consumable;
  final int coins;
  final int secondChance;
  final int slowMotion;

  /// Extra coins compared with the smallest pack, shown as a badge.
  final int bonusPercent;

  /// Marks the pack the shop recommends.
  final bool highlight;

  /// Product id in App Store Connect and Play Console. Same on both.
  String get storeId => '$storeIdPrefix$id';

  static const String storeIdPrefix = 'com.reefyapp.game.';
}

/// Everything sold for real money. Create each [StoreProduct.storeId] in
/// both stores with the same id (see docs/in-app-purchases.md).
const List<StoreProduct> storeCatalog = <StoreProduct>[
  StoreProduct(
    id: 'remove_ads',
    kind: StoreProductKind.removeAds,
    referencePriceCents: 399,
    consumable: false,
  ),
  StoreProduct(
    id: 'starter_pack',
    kind: StoreProductKind.bundle,
    referencePriceCents: 199,
    consumable: false,
    coins: 1500,
    secondChance: 3,
    slowMotion: 3,
  ),
  StoreProduct(
    id: 'booster_crate',
    kind: StoreProductKind.bundle,
    referencePriceCents: 299,
    consumable: true,
    secondChance: 10,
    slowMotion: 10,
  ),
  StoreProduct(
    id: 'coins_small',
    kind: StoreProductKind.coinPack,
    referencePriceCents: 99,
    consumable: true,
    coins: 500,
  ),
  StoreProduct(
    id: 'coins_medium',
    kind: StoreProductKind.coinPack,
    referencePriceCents: 299,
    consumable: true,
    coins: 1800,
    bonusPercent: 20,
  ),
  StoreProduct(
    id: 'coins_large',
    kind: StoreProductKind.coinPack,
    referencePriceCents: 599,
    consumable: true,
    coins: 4000,
    bonusPercent: 33,
    highlight: true,
  ),
  StoreProduct(
    id: 'coins_huge',
    kind: StoreProductKind.coinPack,
    referencePriceCents: 999,
    consumable: true,
    coins: 7500,
    bonusPercent: 50,
  ),
  StoreProduct(
    id: 'coins_mega',
    kind: StoreProductKind.coinPack,
    referencePriceCents: 1999,
    consumable: true,
    coins: 16000,
    bonusPercent: 60,
  ),
];

StoreProduct? storeProductById(String id) {
  for (final StoreProduct product in storeCatalog) {
    if (product.id == id) {
      return product;
    }
  }
  return null;
}

StoreProduct? storeProductByStoreId(String storeId) {
  if (!storeId.startsWith(StoreProduct.storeIdPrefix)) {
    return null;
  }
  return storeProductById(storeId.substring(StoreProduct.storeIdPrefix.length));
}

/// How many transaction ids the save remembers.
const int grantedPurchasesKept = 200;

/// Pays a purchase the store has confirmed into [save].
///
/// [transactionId] makes this idempotent: a transaction already granted
/// leaves the save unchanged. A product that is bought once (remove-ads,
/// starter pack) is granted once per save, even when it is restored later.
PlayerSave applyStorePurchase(
  PlayerSave save,
  StoreProduct product, {
  required String transactionId,
}) {
  if (transactionId.isNotEmpty &&
      save.grantedPurchases.contains(transactionId)) {
    return save;
  }
  if (!product.consumable && save.ownedProducts.contains(product.id)) {
    return _remember(save, transactionId);
  }
  PlayerSave next = save.copyWith(
    coins: save.coins + product.coins,
    secondChanceCharges: save.secondChanceCharges + product.secondChance,
    slowMotionCharges: save.slowMotionCharges + product.slowMotion,
    adsRemoved: product.kind == StoreProductKind.removeAds
        ? true
        : save.adsRemoved,
  );
  if (!product.consumable) {
    next = next.copyWith(
      ownedProducts: <String>[...next.ownedProducts, product.id],
    );
  }
  return _remember(next, transactionId);
}

PlayerSave _remember(PlayerSave save, String transactionId) {
  if (transactionId.isEmpty) {
    return save;
  }
  final List<String> ids = <String>[...save.grantedPurchases, transactionId];
  final int drop = ids.length - grantedPurchasesKept;
  return save.copyWith(grantedPurchases: drop > 0 ? ids.sublist(drop) : ids);
}
