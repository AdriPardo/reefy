import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/catalog.dart';

/// Where a store transaction stands.
enum StoreTransactionStatus { pending, purchased, restored, canceled, error }

/// One update from the App Store or Google Play, without plugin types.
class StoreTransaction {
  const StoreTransaction({
    required this.storeId,
    required this.transactionId,
    required this.status,
    this.needsFinish = false,
    this.errorMessage,
  });

  final String storeId;
  final String transactionId;
  final StoreTransactionStatus status;

  /// True when the store waits for [StoreBackend.finish] before it stops
  /// sending this transaction again.
  final bool needsFinish;
  final String? errorMessage;
}

/// The store, behind a seam so the purchase rules can be tested.
abstract interface class StoreBackend {
  Stream<List<StoreTransaction>> get updates;

  Future<bool> isAvailable();

  /// Localized prices, by store id, for the products the store knows.
  Future<Map<String, String>> loadPrices(Set<String> storeIds);

  /// Opens the store sheet. False when the sheet could not be opened.
  Future<bool> buy(String storeId, {required bool consumable});

  Future<void> restore();

  Future<void> finish(StoreTransaction transaction);

  /// True when [restore] can run at launch without asking the player to
  /// sign in (Google Play). The App Store may ask, so iOS waits for the
  /// "Restore purchases" button.
  bool get silentRestore;
}

/// Desktop, tests, and builds without a store: nothing is for sale.
class OfflineStoreBackend implements StoreBackend {
  const OfflineStoreBackend();

  @override
  Stream<List<StoreTransaction>> get updates =>
      const Stream<List<StoreTransaction>>.empty();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<Map<String, String>> loadPrices(Set<String> storeIds) async =>
      const <String, String>{};

  @override
  Future<bool> buy(String storeId, {required bool consumable}) async => false;

  @override
  Future<void> restore() async {}

  @override
  Future<void> finish(StoreTransaction transaction) async {}

  @override
  bool get silentRestore => false;
}

/// App Store (StoreKit) and Google Play Billing through `in_app_purchase`.
class InAppPurchaseBackend implements StoreBackend {
  InAppPurchaseBackend() : _iap = InAppPurchase.instance;

  final InAppPurchase _iap;
  final Map<String, ProductDetails> _products = <String, ProductDetails>{};
  final Map<String, PurchaseDetails> _open = <String, PurchaseDetails>{};

  @override
  late final Stream<List<StoreTransaction>> updates = _iap.purchaseStream.map(
    (List<PurchaseDetails> list) => <StoreTransaction>[
      for (final PurchaseDetails details in list) _wrap(details),
    ],
  );

  StoreTransaction _wrap(PurchaseDetails details) {
    final String id =
        details.purchaseID ??
        '${details.productID}@${details.transactionDate ?? ''}';
    if (details.pendingCompletePurchase) {
      _open[id] = details;
    }
    return StoreTransaction(
      storeId: details.productID,
      transactionId: id,
      status: switch (details.status) {
        PurchaseStatus.pending => StoreTransactionStatus.pending,
        PurchaseStatus.purchased => StoreTransactionStatus.purchased,
        PurchaseStatus.restored => StoreTransactionStatus.restored,
        PurchaseStatus.canceled => StoreTransactionStatus.canceled,
        PurchaseStatus.error => StoreTransactionStatus.error,
      },
      needsFinish: details.pendingCompletePurchase,
      errorMessage: details.error?.message,
    );
  }

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<Map<String, String>> loadPrices(Set<String> storeIds) async {
    final ProductDetailsResponse response = await _iap.queryProductDetails(
      storeIds,
    );
    if (response.notFoundIDs.isNotEmpty) {
      debugPrint('Store products not found: ${response.notFoundIDs}');
    }
    for (final ProductDetails product in response.productDetails) {
      _products[product.id] = product;
    }
    return <String, String>{
      for (final ProductDetails product in response.productDetails)
        product.id: product.price,
    };
  }

  @override
  Future<bool> buy(String storeId, {required bool consumable}) {
    final ProductDetails? product = _products[storeId];
    if (product == null) {
      return Future<bool>.value(false);
    }
    final PurchaseParam param = PurchaseParam(productDetails: product);
    return consumable
        ? _iap.buyConsumable(purchaseParam: param)
        : _iap.buyNonConsumable(purchaseParam: param);
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Future<void> finish(StoreTransaction transaction) async {
    final PurchaseDetails? details = _open.remove(transaction.transactionId);
    if (details != null) {
      await _iap.completePurchase(details);
    }
  }

  @override
  bool get silentRestore => Platform.isAndroid;
}

/// What the shop tells the player after a store update.
enum PurchaseNotice { bought, pending, failed, restored, unavailable }

/// Sells the [storeCatalog] and pays confirmed purchases into the save.
///
/// The store is the source of truth. Coins, boosters, and the remove-ads
/// flag are written only after the App Store or Google Play reports a
/// purchase, and each transaction id is paid once.
class PurchaseService extends ChangeNotifier {
  PurchaseService({
    required this.progress,
    StoreBackend? backend,
    Analytics? analytics,
  }) : backend = backend ?? const OfflineStoreBackend(),
       analytics = analytics ?? const NoOpAnalytics();

  final PlayerProgress progress;
  final StoreBackend backend;
  final Analytics analytics;

  /// One-shot messages for the shop. The shell shows them as snack bars.
  final ValueNotifier<PurchaseNotice?> notice = ValueNotifier<PurchaseNotice?>(
    null,
  );

  StreamSubscription<List<StoreTransaction>>? _subscription;
  bool _available = false;
  final Map<String, String> _prices = <String, String>{};
  String? _busy;

  /// True once the store answered and at least one product has a price.
  bool get available => _available && _prices.isNotEmpty;

  /// The store's localized price for [product], or null when it is not
  /// for sale in this build or region.
  String? priceOf(StoreProduct product) => _prices[product.storeId];

  /// The product whose store sheet is open, so its button can show a spinner.
  String? get busyProductId => _busy;

  /// True when remove-ads is owned on this save.
  bool get adsRemoved => progress.save.adsRemoved;

  /// Products the shop lists: priced by the store and not already owned.
  /// [includeRemoveAds] is false while this build shows no ads.
  List<StoreProduct> forSale({required bool includeRemoveAds}) {
    return <StoreProduct>[
      for (final StoreProduct product in storeCatalog)
        if (priceOf(product) != null &&
            (product.consumable ||
                !progress.save.ownedProducts.contains(product.id)) &&
            (includeRemoveAds || product.kind != StoreProductKind.removeAds))
          product,
    ];
  }

  /// Listens to the store and loads prices. Call after the save is loaded,
  /// so purchases the store re-sends at launch land in the right save.
  Future<void> start() async {
    _subscription ??= backend.updates.listen(
      _onUpdates,
      onError: (Object error) => debugPrint('Store stream error: $error'),
    );
    try {
      _available = await backend.isAvailable();
      if (!_available) {
        notifyListeners();
        return;
      }
      _prices
        ..clear()
        ..addAll(
          await backend.loadPrices(<String>{
            for (final StoreProduct product in storeCatalog) product.storeId,
          }),
        );
      notifyListeners();
      if (backend.silentRestore) {
        await backend.restore();
      }
    } on Object catch (error) {
      debugPrint('Store unavailable: $error');
      _available = false;
      notifyListeners();
    }
  }

  /// Opens the store sheet for [product]. The result arrives later as a
  /// store update; this only reports whether the sheet opened.
  Future<bool> buy(StoreProduct product) async {
    if (!available || _busy != null || priceOf(product) == null) {
      notice.value = PurchaseNotice.unavailable;
      return false;
    }
    _busy = product.id;
    notifyListeners();
    analytics.track(
      AnalyticsEvent(
        name: AnalyticsEvent.purchaseStarted,
        rewardType: product.id,
      ),
    );
    bool opened = false;
    try {
      opened = await backend.buy(
        product.storeId,
        consumable: product.consumable,
      );
    } on Object catch (error) {
      debugPrint('Store sheet failed: $error');
    }
    if (!opened) {
      _busy = null;
      notice.value = PurchaseNotice.failed;
      notifyListeners();
    }
    return opened;
  }

  /// Asks the store for products bought before, on this or another device.
  Future<void> restore() async {
    if (!_available) {
      notice.value = PurchaseNotice.unavailable;
      return;
    }
    try {
      await backend.restore();
      notice.value = PurchaseNotice.restored;
    } on Object catch (error) {
      debugPrint('Restore failed: $error');
      notice.value = PurchaseNotice.failed;
    }
  }

  Future<void> _onUpdates(List<StoreTransaction> updates) async {
    for (final StoreTransaction transaction in updates) {
      await _handle(transaction);
    }
  }

  Future<void> _handle(StoreTransaction transaction) async {
    final StoreProduct? product = storeProductByStoreId(transaction.storeId);
    switch (transaction.status) {
      case StoreTransactionStatus.pending:
        notice.value = PurchaseNotice.pending;
      case StoreTransactionStatus.purchased:
      case StoreTransactionStatus.restored:
        if (product != null) {
          final bool fresh = !progress.save.grantedPurchases.contains(
            transaction.transactionId,
          );
          progress.replaceSave(
            applyStorePurchase(
              progress.save,
              product,
              transactionId: transaction.transactionId,
            ),
          );
          if (fresh && transaction.status == StoreTransactionStatus.purchased) {
            analytics.track(
              AnalyticsEvent(
                name: AnalyticsEvent.purchaseCompleted,
                rewardType: product.id,
              ),
            );
            notice.value = PurchaseNotice.bought;
          }
        }
      case StoreTransactionStatus.canceled:
        break;
      case StoreTransactionStatus.error:
        debugPrint('Purchase error: ${transaction.errorMessage}');
        notice.value = PurchaseNotice.failed;
    }
    if (product?.id == _busy) {
      _busy = null;
    }
    notifyListeners();
    if (transaction.needsFinish) {
      try {
        await backend.finish(transaction);
      } on Object catch (error) {
        debugPrint('Could not finish purchase: $error');
      }
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    notice.dispose();
    super.dispose();
  }
}

/// The real store on iOS and Android. Tests and desktop get the offline one.
StoreBackend createStoreBackend() {
  if (kIsWeb ||
      Platform.environment.containsKey('FLUTTER_TEST') ||
      !(Platform.isIOS || Platform.isAndroid)) {
    return const OfflineStoreBackend();
  }
  return InAppPurchaseBackend();
}
