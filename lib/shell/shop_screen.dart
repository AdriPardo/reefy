import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/progression/shop.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/shell/cosmetic_tile.dart';
import 'package:reefy/shell/store_section.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_page.dart';
import 'package:reefy/shell/reefy_primary_button.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Boosters and looks for coins, plus real-money offers and coin packs once
/// the store returns prices (see [StoreSection]).
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final services = ReefyScope.watch(context);
    final PlayerSave save =
        services?.progress.save ?? const PlayerSave.initial();

    Widget boosterRow(BoosterItem item) {
      final bool life = item == BoosterItem.secondChance;
      final int have = life ? save.secondChanceCharges : save.slowMotionCharges;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: ReefyCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: ReefyColors.sky,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  life
                      ? Icons.favorite_rounded
                      : Icons.slow_motion_video_rounded,
                  color: ReefyColors.cream,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      life ? s.secondChance : s.slow,
                      style: const TextStyle(
                        color: ReefyColors.cream,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${life ? s.secondChanceDetail : s.slowDetail} ${s.youHave(have)}.',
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
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (final int count in <int>[
                    1,
                    boosterPackSize,
                  ]) ...<Widget>[
                    if (count > 1) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        s.packOf(count),
                        style: const TextStyle(
                          color: ReefyColors.mist,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                    _PriceButton(
                      label: '${boosterPackPrice(item, count)}',
                      enabled:
                          save.coins >= boosterPackPrice(item, count) &&
                          services != null,
                      onPressed: () {
                        if (services?.progress.buyBoosterCharge(
                              item,
                              count: count,
                            ) ??
                            false) {
                          services?.analytics.track(
                            AnalyticsEvent(
                              name: AnalyticsEvent.boosterBought,
                              rewardType: count > 1
                                  ? '${item.name}_x$count'
                                  : item.name,
                            ),
                          );
                          services?.audio.play(AudioCue.reward);
                          services?.haptics.fire(HapticCue.success);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ReefyPage(
      title: s.shop,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          if (services != null) _DealCard(save: save),
          if (services != null) StoreSection(services: services),
          SectionTitle(s.boosters),
          boosterRow(BoosterItem.secondChance),
          boosterRow(BoosterItem.slowMotion),
          for (final CosmeticSlot slot in CosmeticSlot.values) ...<Widget>[
            SectionTitle(slotTitle(s, slot)),
            for (final Cosmetic cosmetic in _shelf(slot))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CosmeticTile(
                  cosmetic: cosmetic,
                  action: _action(context, s, save, cosmetic),
                ),
              ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(
              s.shopNote,
              style: const TextStyle(color: ReefyColors.mist, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  /// Looks of [slot] for sale, cheapest first, then level rewards. Titles
  /// earned from achievements are shown in the collection instead.
  static List<Cosmetic> _shelf(CosmeticSlot slot) {
    final List<Cosmetic> items = <Cosmetic>[
      for (final Cosmetic cosmetic in cosmeticCatalog)
        if (cosmetic.slot == slot &&
            !cosmetic.ownedByDefault &&
            (slot != CosmeticSlot.title || cosmetic.soldForCoins))
          cosmetic,
    ];
    int key(Cosmetic c) => c.coinPrice ?? (1000000 + (c.unlockLevel ?? 0));
    items.sort((Cosmetic a, Cosmetic b) => key(a).compareTo(key(b)));
    return items;
  }

  Widget _action(
    BuildContext context,
    Strings s,
    PlayerSave save,
    Cosmetic cosmetic,
  ) {
    final services = ReefyScope.maybeOf(context);
    if (save.owns(cosmetic.id)) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.check_circle_rounded,
            color: ReefyColors.mint,
            size: 18,
          ),
          const SizedBox(width: 4),
          Text(
            s.owned,
            style: const TextStyle(
              color: ReefyColors.mint,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
    }
    final int? price = cosmetic.coinPrice;
    if (price == null) {
      final int? level = cosmetic.unlockLevel;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.lock_rounded, color: ReefyColors.grape, size: 18),
          const SizedBox(width: 4),
          Text(
            level != null
                ? s.unlockAtLevel(level)
                : cosmetic.achievementId != null
                ? s.unlockHint(cosmetic)
                : s.store,
            style: const TextStyle(
              color: ReefyColors.grape,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
    }
    return _PriceButton(
      label: '$price',
      enabled: save.coins >= price && services != null,
      onPressed: () {
        final ShopResult result = buyCosmetic(save, cosmetic.id);
        if (!result.purchased || services == null) {
          return;
        }
        services.progress.replaceSave(selectCosmetic(result.save, cosmetic.id));
        services.analytics.track(
          AnalyticsEvent(
            name: AnalyticsEvent.cosmeticBought,
            rewardType: cosmetic.id,
          ),
        );
        services.audio.play(AudioCue.reward);
        services.haptics.fire(HapticCue.success);
      },
    );
  }
}

/// Coin price on a buy button. When the player cannot afford it, the
/// button stays tappable but looks muted, shakes, and says how many coins
/// are missing, instead of silently doing nothing.
class _PriceButton extends StatefulWidget {
  const _PriceButton({
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_PriceButton> createState() => _PriceButtonState();
}

class _PriceButtonState extends State<_PriceButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _refuse() {
    final services = ReefyScope.maybeOf(context);
    if (services == null) {
      return;
    }
    final int price = int.tryParse(widget.label) ?? 0;
    final int missing = price - services.progress.save.coins;
    services.haptics.fire(HapticCue.mistake);
    _shake.forward(from: 0);
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Row(
          children: <Widget>[
            const CoinIcon(size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(Strings.of(context).notEnoughCoins(missing))),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shake,
      builder: (BuildContext context, Widget? child) {
        final double t = _shake.value;
        final double dx = math.sin(t * math.pi * 6) * 6 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: SizedBox(
        width: 100,
        child: ChunkyButton(
          label: widget.label,
          leading: const CoinIcon(size: 18),
          tone: widget.enabled ? ButtonTone.sun : ButtonTone.night,
          height: 40,
          fontSize: 15,
          onPressed: widget.enabled ? widget.onPressed : _refuse,
        ),
      ),
    );
  }
}

/// Today's discounted look, or a note once it has been bought.
class _DealCard extends StatelessWidget {
  const _DealCard({required this.save});

  final PlayerSave save;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final services = ReefyScope.maybeOf(context);
    final Cosmetic? deal = services?.progress.dailyDeal();
    if (deal == null) {
      if (services == null || save.dealDate != services.progress.today) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Text(
          s.dealGone,
          style: const TextStyle(
            color: ReefyColors.mist,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    final int price = dealPrice(deal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionTitle(s.dailyDeal),
        ReefyCard(
          padding: const EdgeInsets.all(12),
          border: ReefyColors.sun,
          child: Row(
            children: <Widget>[
              CosmeticPreview(cosmetic: deal),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      s.cosmeticName(deal),
                      style: const TextStyle(
                        color: ReefyColors.cream,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        Text(
                          '${deal.coinPrice}',
                          style: const TextStyle(
                            color: ReefyColors.mist,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: ReefyColors.coral,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s.dealOff((dealDiscount * 100).round()),
                            style: const TextStyle(
                              color: ReefyColors.cream,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _PriceButton(
                label: '$price',
                enabled: save.coins >= price && services != null,
                onPressed: () {
                  if (services == null || !services.progress.buyDeal()) {
                    return;
                  }
                  services.analytics.track(
                    AnalyticsEvent(
                      name: AnalyticsEvent.cosmeticBought,
                      rewardType: 'deal:${deal.id}',
                    ),
                  );
                  services.audio.play(AudioCue.reward);
                  services.haptics.fire(HapticCue.success);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
