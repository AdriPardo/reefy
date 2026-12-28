import 'package:material_ui/material_ui.dart';

import 'package:reefy/game/fish_art.dart';
import 'package:reefy/game/presentation.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Small preview of a cosmetic: theme colors, an object shape, a bin, or a
/// belt pattern.
class CosmeticPreview extends StatelessWidget {
  const CosmeticPreview({required this.cosmetic, super.key});

  final Cosmetic cosmetic;

  @override
  Widget build(BuildContext context) {
    switch (cosmetic.slot) {
      case CosmeticSlot.theme:
        final ThemeColors? colors = themeColors[cosmetic.id];
        if (colors == null) {
          return const SizedBox(width: 48, height: 48);
        }
        return Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ReefyColors.cream, width: 2),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[colors.background, colors.backgroundBottom],
            ),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 18,
            height: 36,
            decoration: BoxDecoration(
              color: colors.belt,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.rail, width: 2),
            ),
            alignment: Alignment.center,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: ReefyColors.sorting[0],
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      case CosmeticSlot.objectSkin:
        return SizedBox(
          width: 48,
          height: 48,
          child: CustomPaint(painter: _ShapePainter(cosmetic.id)),
        );
      case CosmeticSlot.container:
        return Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: ReefyColors.sorting[1],
            borderRadius: BorderRadius.circular(12),
            border: cosmetic.id == CosmeticIds.containerSlim
                ? Border.all(color: ReefyColors.cream, width: 3)
                : null,
          ),
        );
      case CosmeticSlot.title:
        return Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: ReefyColors.surfaceHigh,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ReefyColors.sun, width: 2),
          ),
          child: Icon(
            cosmetic.coinPrice != null
                ? Icons.workspace_premium_rounded
                : cosmetic.achievementId != null
                ? Icons.emoji_events_rounded
                : Icons.military_tech_rounded,
            color: ReefyColors.sun,
          ),
        );
      case CosmeticSlot.background:
        return Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: ReefyColors.surfaceHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(switch (cosmetic.id) {
            CosmeticIds.backgroundDots => Icons.more_vert_rounded,
            CosmeticIds.backgroundStripe => Icons.view_week_rounded,
            _ => Icons.crop_portrait_rounded,
          }, color: ReefyColors.mist),
        );
    }
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.id);

  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect inner = (Offset.zero & size).deflate(4);
    final ObjectShape shape = switch (id) {
      CosmeticIds.skinRound => ObjectShape.circle,
      CosmeticIds.skinDiamond => ObjectShape.diamond,
      CosmeticIds.skinHexagon => ObjectShape.hexagon,
      CosmeticIds.skinStar => ObjectShape.star,
      _ => ObjectShape.rounded,
    };
    ObjectArt.draw(
      canvas,
      Rect.fromCenter(
        center: inner.center,
        width: inner.width,
        height: inner.height * 0.8,
      ),
      shape,
      ObjectColor.red,
      ObjectKind.normal,
    );
  }

  @override
  bool shouldRepaint(_ShapePainter oldDelegate) => oldDelegate.id != id;
}

/// One cosmetic row with its preview, name, detail, and action.
class CosmeticTile extends StatelessWidget {
  const CosmeticTile({
    required this.cosmetic,
    required this.action,
    this.highlight = false,
    this.onTap,
    this.detail,
    super.key,
  });

  /// Replaces the cosmetic's own detail line, e.g. with how to unlock it.
  final String? detail;

  final Cosmetic cosmetic;
  final Widget action;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    return ReefyCard(
      padding: const EdgeInsets.all(12),
      border: highlight ? ReefyColors.sun : null,
      onTap: onTap,
      child: Row(
        children: <Widget>[
          CosmeticPreview(cosmetic: cosmetic),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  s.cosmeticName(cosmetic),
                  style: const TextStyle(
                    color: ReefyColors.cream,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  detail ?? s.cosmeticDetail(cosmetic),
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
          action,
        ],
      ),
    );
  }
}

String slotTitle(Strings s, CosmeticSlot slot) {
  return switch (slot) {
    CosmeticSlot.theme => s.themes,
    CosmeticSlot.objectSkin => s.skins,
    CosmeticSlot.container => s.containers,
    CosmeticSlot.background => s.backgrounds,
    CosmeticSlot.title => s.titles,
  };
}
