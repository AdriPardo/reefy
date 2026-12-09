import 'package:material_ui/material_ui.dart';

import 'package:reefy/core/release_flags.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/catalog.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/services/purchases.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Real-money offers and coin packs, priced by the App Store or Google Play.
///
/// Shows nothing until the store returns prices, so a build without products
/// set up in the stores looks exactly like before.
class StoreSection extends StatefulWidget {
  const StoreSection({required this.services, super.key});

  final ReefyServices services;

  @override
  State<StoreSection> createState() => _StoreSectionState();
}

class _StoreSectionState extends State<StoreSection> {
  PurchaseService get _purchases => widget.services.purchases;

  @override
  void initState() {
    super.initState();
    _purchases.notice.addListener(_onNotice);
  }

  @override
  void dispose() {
    _purchases.notice.removeListener(_onNotice);
    super.dispose();
  }

  void _onNotice() {
    final PurchaseNotice? notice = _purchases.notice.value;
    if (notice == null || !mounted) {
      return;
    }
    _purchases.notice.value = null;
    showPurchaseNotice(context, notice);
    if (notice == PurchaseNotice.bought) {
      widget.services.audio.play(AudioCue.reward);
      widget.services.haptics.fire(HapticCue.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        _purchases,
        widget.services.progress,
      ]),
      builder: (BuildContext context, Widget? _) {
        if (!ReleaseFlags.realMoney || !_purchases.available) {
          return const SizedBox.shrink();
        }
        final Strings s = Strings.of(context);
        final List<StoreProduct> products = _purchases.forSale(
          includeRemoveAds: ReleaseFlags.ads,
        );
        final List<StoreProduct> offers = <StoreProduct>[
          for (final StoreProduct p in products)
            if (p.kind != StoreProductKind.coinPack) p,
        ];
        final List<StoreProduct> packs = <StoreProduct>[
          for (final StoreProduct p in products)
            if (p.kind == StoreProductKind.coinPack) p,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (offers.isNotEmpty) ...<Widget>[
              SectionTitle(s.storeOffers),
              for (final StoreProduct p in offers) _tile(s, p),
            ],
            if (packs.isNotEmpty) ...<Widget>[
              SectionTitle(s.storeCoins),
              for (final StoreProduct p in packs) _tile(s, p),
            ],
          ],
        );
      },
    );
  }

  Widget _tile(Strings s, StoreProduct product) {
    final (IconData icon, Color color, String title) = switch (product.kind) {
      StoreProductKind.removeAds => (
        Icons.block_rounded,
        ReefyColors.coral,
        s.removeAdsTitle,
      ),
      StoreProductKind.bundle when !product.consumable => (
        Icons.rocket_launch_rounded,
        ReefyColors.grape,
        s.starterPackTitle,
      ),
      StoreProductKind.bundle => (
        Icons.inventory_2_rounded,
        ReefyColors.sky,
        s.boosterCrateTitle,
      ),
      StoreProductKind.coinPack => (
        Icons.monetization_on_rounded,
        ReefyColors.sun,
        s.coinsAmount(product.coins),
      ),
    };
    final List<String> details = <String>[
      if (product.kind == StoreProductKind.removeAds) s.removeAdsDetail,
      if (product.kind == StoreProductKind.bundle && product.coins > 0)
        s.coinsAmount(product.coins),
      if (product.secondChance > 0) s.livesAmount(product.secondChance),
      if (product.slowMotion > 0) s.slowAmount(product.slowMotion),
    ];
    final String? tag = product.highlight
        ? s.bestValue
        : product.bonusPercent > 0
        ? s.bonusPercent(product.bonusPercent)
        : (!product.consumable && product.kind == StoreProductKind.bundle)
        ? s.onceOnly
        : null;
    final bool busy = _purchases.busyProductId == product.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ReefyCard(
        padding: const EdgeInsets.all(12),
        border: product.highlight ? ReefyColors.sun : null,
        child: Row(
          children: <Widget>[
            if (product.kind == StoreProductKind.coinPack)
              const CoinIcon(size: 48)
            else
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(icon, color: ReefyColors.ink),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      color: ReefyColors.cream,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (tag != null)
                    Container(
                      margin: const EdgeInsets.only(top: 2, bottom: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: product.highlight
                            ? ReefyColors.sun
                            : ReefyColors.mint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          color: ReefyColors.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  if (details.isNotEmpty)
                    Text(
                      details.join(' · '),
                      style: const TextStyle(
                        color: ReefyColors.mist,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 100,
              child: busy
                  ? const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: ReefyColors.sun,
                        ),
                      ),
                    )
                  : ChunkyButton(
                      label: _purchases.priceOf(product) ?? '',
                      tone: ButtonTone.mint,
                      height: 40,
                      fontSize: 15,
                      onPressed: _purchases.busyProductId != null
                          ? null
                          : () => _purchases.buy(product),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Snack bar for a store update, shared by the shop and settings.
void showPurchaseNotice(BuildContext context, PurchaseNotice notice) {
  final Strings s = Strings.of(context);
  final String text = switch (notice) {
    PurchaseNotice.bought => s.purchaseBought,
    PurchaseNotice.pending => s.purchasePending,
    PurchaseNotice.failed => s.purchaseFailed,
    PurchaseNotice.restored => s.purchasesRestored,
    PurchaseNotice.unavailable => s.storeUnavailable,
  };
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  messenger?.showSnackBar(
    SnackBar(duration: const Duration(seconds: 3), content: Text(text)),
  );
}
