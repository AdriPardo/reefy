import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/catalog.dart';
import 'package:reefy/services/purchases.dart';

class FakeStore implements StoreBackend {
  FakeStore({this.storeAvailable = true, Map<String, String>? prices})
    : prices =
          prices ??
          <String, String>{
            for (final StoreProduct p in storeCatalog)
              p.storeId: '${p.referencePriceCents / 100} €',
          };

  final bool storeAvailable;
  final Map<String, String> prices;
  final StreamController<List<StoreTransaction>> controller =
      StreamController<List<StoreTransaction>>.broadcast();
  final List<String> bought = <String>[];
  final List<String> finished = <String>[];
  int restores = 0;
  bool silent = false;

  @override
  Stream<List<StoreTransaction>> get updates => controller.stream;

  @override
  Future<bool> isAvailable() async => storeAvailable;

  @override
  Future<Map<String, String>> loadPrices(Set<String> storeIds) async => {
    for (final String id in storeIds)
      if (prices.containsKey(id)) id: prices[id]!,
  };

  @override
  Future<bool> buy(String storeId, {required bool consumable}) async {
    bought.add('$storeId:${consumable ? 'c' : 'n'}');
    return true;
  }

  @override
  Future<void> restore() async {
    restores += 1;
  }

  @override
  Future<void> finish(StoreTransaction transaction) async {
    finished.add(transaction.transactionId);
  }

  @override
  bool get silentRestore => silent;

  Future<void> send(String id, String tx, StoreTransactionStatus status) async {
    controller.add(<StoreTransaction>[
      StoreTransaction(
        storeId: storeProductById(id)!.storeId,
        transactionId: tx,
        status: status,
        needsFinish: status != StoreTransactionStatus.pending,
      ),
    ]);
    await pumpEventQueue();
  }
}

void main() {
  test('catalog: ids, prices and bonus grow with the price', () {
    expect(storeCatalog.map((StoreProduct p) => p.id), <String>[
      'remove_ads',
      'starter_pack',
      'booster_crate',
      'coins_small',
      'coins_medium',
      'coins_large',
      'coins_huge',
      'coins_mega',
    ]);
    for (final StoreProduct p in storeCatalog) {
      expect(p.storeId, 'com.reefyapp.game.${p.id}');
      expect(storeProductByStoreId(p.storeId), same(p));
    }
    final List<StoreProduct> packs = storeCatalog
        .where((StoreProduct p) => p.kind == StoreProductKind.coinPack)
        .toList();
    double perCent(StoreProduct p) => p.coins / p.referencePriceCents;
    for (int i = 1; i < packs.length; i++) {
      expect(perCent(packs[i]), greaterThan(perCent(packs[i - 1])));
      expect(packs[i].bonusPercent, greaterThan(packs[i - 1].bonusPercent));
    }
    expect(storeProductById('remove_ads')!.consumable, isFalse);
    expect(storeProductById('starter_pack')!.consumable, isFalse);
    expect(storeProductByStoreId('other.coins_small'), isNull);
  });

  test('a transaction is paid once, and one-time products once per save', () {
    final StoreProduct coins = storeProductById('coins_small')!;
    PlayerSave save = applyStorePurchase(
      const PlayerSave.initial(),
      coins,
      transactionId: 't1',
    );
    expect(save.coins, 500);
    save = applyStorePurchase(save, coins, transactionId: 't1');
    expect(save.coins, 500);
    save = applyStorePurchase(save, coins, transactionId: 't2');
    expect(save.coins, 1000);

    final StoreProduct starter = storeProductById('starter_pack')!;
    save = applyStorePurchase(save, starter, transactionId: 't3');
    expect(save.coins, 2500);
    expect(save.secondChanceCharges, 1 + 3);
    expect(save.ownedProducts, contains('starter_pack'));
    // A restore of the same product with a new id does not pay again.
    save = applyStorePurchase(save, starter, transactionId: 't4');
    expect(save.coins, 2500);

    save = applyStorePurchase(
      save,
      storeProductById('remove_ads')!,
      transactionId: 't5',
    );
    expect(save.adsRemoved, isTrue);

    final PlayerSave reloaded = PlayerSave.decode(save.encode());
    expect(reloaded.ownedProducts, <String>['starter_pack', 'remove_ads']);
    expect(reloaded.grantedPurchases, <String>['t1', 't2', 't3', 't4', 't5']);
    expect(reloaded.adsRemoved, isTrue);
  });

  test('the remembered transaction list is bounded', () {
    PlayerSave save = const PlayerSave.initial();
    final StoreProduct coins = storeProductById('coins_small')!;
    for (int i = 0; i < grantedPurchasesKept + 5; i++) {
      save = applyStorePurchase(save, coins, transactionId: 'x$i');
    }
    expect(save.grantedPurchases.length, grantedPurchasesKept);
    expect(save.grantedPurchases.last, 'x${grantedPurchasesKept + 4}');
  });

  test('an offline store sells nothing', () async {
    final PurchaseService service = PurchaseService(progress: PlayerProgress());
    await service.start();
    expect(service.available, isFalse);
    expect(await service.buy(storeCatalog.first), isFalse);
    expect(service.notice.value, PurchaseNotice.unavailable);
  });

  test('a store without prices for our products is not available', () async {
    final PurchaseService service = PurchaseService(
      progress: PlayerProgress(),
      backend: FakeStore(prices: <String, String>{}),
    );
    await service.start();
    expect(service.available, isFalse);
  });

  test('buying pays only after the store confirms, then finishes', () async {
    final FakeStore store = FakeStore();
    final PlayerProgress progress = PlayerProgress();
    final DebugAnalytics analytics = DebugAnalytics();
    final PurchaseService service = PurchaseService(
      progress: progress,
      backend: store,
      analytics: analytics,
    );
    await service.start();
    expect(service.available, isTrue);
    expect(store.restores, 0);

    final StoreProduct large = storeProductById('coins_large')!;
    expect(service.priceOf(large), '5.99 €');
    expect(await service.buy(large), isTrue);
    expect(store.bought, <String>['com.reefyapp.game.coins_large:c']);
    expect(service.busyProductId, 'coins_large');
    expect(progress.save.coins, 0);

    await store.send('coins_large', 'a', StoreTransactionStatus.pending);
    expect(service.notice.value, PurchaseNotice.pending);
    expect(progress.save.coins, 0);

    await store.send('coins_large', 'a', StoreTransactionStatus.purchased);
    expect(progress.save.coins, 4000);
    expect(service.busyProductId, isNull);
    expect(service.notice.value, PurchaseNotice.bought);
    expect(store.finished, <String>['a']);
    expect(
      analytics.events
          .where(
            (AnalyticsEvent e) => e.name == AnalyticsEvent.purchaseCompleted,
          )
          .single
          .rewardType,
      'coins_large',
    );

    // The store re-sends the same transaction: nothing more is paid.
    await store.send('coins_large', 'a', StoreTransactionStatus.purchased);
    expect(progress.save.coins, 4000);
    expect(store.finished, <String>['a', 'a']);
  });

  test('errors and cancels pay nothing and free the button', () async {
    final FakeStore store = FakeStore();
    final PlayerProgress progress = PlayerProgress();
    final PurchaseService service = PurchaseService(
      progress: progress,
      backend: store,
    );
    await service.start();
    await service.buy(storeProductById('coins_small')!);
    await store.send('coins_small', 'c', StoreTransactionStatus.canceled);
    expect(service.busyProductId, isNull);
    expect(progress.save.coins, 0);

    await service.buy(storeProductById('coins_small')!);
    await store.send('coins_small', 'e', StoreTransactionStatus.error);
    expect(service.notice.value, PurchaseNotice.failed);
    expect(progress.save.coins, 0);
  });

  test('remove-ads: restore sets the flag and hides it from sale', () async {
    final FakeStore store = FakeStore()..silent = true;
    final PlayerProgress progress = PlayerProgress();
    final PurchaseService service = PurchaseService(
      progress: progress,
      backend: store,
    );
    await service.start();
    expect(store.restores, 1, reason: 'Google Play restores at launch');
    expect(
      service.forSale(includeRemoveAds: false).map((StoreProduct p) => p.id),
      isNot(contains('remove_ads')),
    );
    expect(
      service.forSale(includeRemoveAds: true).map((StoreProduct p) => p.id),
      contains('remove_ads'),
    );

    await store.send('remove_ads', 'r1', StoreTransactionStatus.restored);
    expect(progress.save.adsRemoved, isTrue);
    expect(service.adsRemoved, isTrue);
    expect(
      service.forSale(includeRemoveAds: true).map((StoreProduct p) => p.id),
      isNot(contains('remove_ads')),
    );
    expect(service.notice.value, isNull, reason: 'restores are silent');

    await service.restore();
    expect(store.restores, 2);
    expect(service.notice.value, PurchaseNotice.restored);
  });
}
