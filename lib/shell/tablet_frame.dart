import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:reefy/shell/reefy_colors.dart';

/// Makes the phone layouts work on tablets and iPads.
///
/// Every screen in Reefy is designed for a phone held upright, about
/// 390 x 844 points. On a tablet those layouts would sit tiny in the middle
/// of a huge screen. Instead, on a screen whose short side is at least
/// [tabletShortestSide], the app lays out on a smaller virtual canvas
/// and is scaled up to fill the screen, so belts, buttons and text grow with
/// the device and stay easy to hit.
///
/// When the window is wider than a portrait tablet (landscape, a split
/// window, a desktop window, a Chromebook), the app is kept in a centered
/// portrait column and the sides are filled with the ink background.
///
/// Phones are left exactly as they were.
class TabletFrame extends StatelessWidget {
  const TabletFrame({required this.child, super.key});

  final Widget child;

  /// Material's breakpoint for tablets.
  static const double tabletShortestSide = 600;

  /// The virtual canvas is never shorter than this many points, so the
  /// phone layouts get the vertical room they were designed for.
  static const double designHeight = 800;

  /// The virtual canvas is never narrower than a phone.
  static const double designWidth = 390;

  /// Widest shape the game is shown in, as width / height. A 4:3 iPad held
  /// upright is 0.75.
  static const double maxAspect = 0.8;

  /// Scale and size of the virtual canvas for a screen of [size] points.
  static TabletLayout layoutFor(Size size) {
    if (size.isEmpty) {
      return TabletLayout(scale: 1, canvas: size, column: size);
    }
    final double columnWidth = math.min(size.width, size.height * maxAspect);
    final bool letterbox = columnWidth < size.width - 0.5;
    final bool tablet = size.shortestSide >= tabletShortestSide;
    if (!tablet && !letterbox) {
      return TabletLayout(scale: 1, canvas: size, column: size);
    }
    final Size column = Size(columnWidth, size.height);
    final double scale = tablet
        ? math.max(
            1,
            math.min(column.width / designWidth, column.height / designHeight),
          )
        : 1;
    return TabletLayout(
      scale: scale,
      canvas: Size(column.width / scale, column.height / scale),
      column: column,
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final TabletLayout layout = layoutFor(media.size);
    if (layout.isIdentity(media.size)) {
      return child;
    }
    final double s = layout.scale;
    final double side = (media.size.width - layout.column.width) / 2;
    EdgeInsets inset(EdgeInsets e) => EdgeInsets.fromLTRB(
      math.max(0, e.left - side) / s,
      e.top / s,
      math.max(0, e.right - side) / s,
      e.bottom / s,
    );
    final MediaQueryData scaled = media.copyWith(
      size: layout.canvas,
      devicePixelRatio: media.devicePixelRatio * s,
      padding: inset(media.padding),
      viewPadding: inset(media.viewPadding),
      viewInsets: inset(media.viewInsets),
      systemGestureInsets: inset(media.systemGestureInsets),
    );
    return ColoredBox(
      color: ReefyColors.ink,
      child: Center(
        child: SizedBox.fromSize(
          size: layout.column,
          child: ClipRect(
            child: FittedBox(
              fit: BoxFit.fill,
              alignment: Alignment.topLeft,
              child: SizedBox.fromSize(
                size: layout.canvas,
                child: MediaQuery(data: scaled, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Result of [TabletFrame.layoutFor].
@immutable
class TabletLayout {
  const TabletLayout({
    required this.scale,
    required this.canvas,
    required this.column,
  });

  /// How much the virtual canvas is enlarged on screen.
  final double scale;

  /// Size, in points, that the app lays out in.
  final Size canvas;

  /// Size, in screen points, of the area the app is drawn into.
  final Size column;

  bool isIdentity(Size screen) => scale == 1 && column == screen;
}
