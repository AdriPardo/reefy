import 'dart:ui' show Rect, lerpDouble;

/// One container rectangle in playfield pixels.
class BinFrame {
  const BinFrame({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;

  double get bottom => top + height;

  double get centerX => left + width / 2;

  Rect get rect => Rect.fromLTWH(left, top, width, height);

  static BinFrame lerp(BinFrame a, BinFrame b, double t) {
    return BinFrame(
      left: lerpDouble(a.left, b.left, t)!,
      top: lerpDouble(a.top, b.top, t)!,
      width: lerpDouble(a.width, b.width, t)!,
      height: lerpDouble(a.height, b.height, t)!,
    );
  }
}

/// Where the belts and the containers sit inside a viewport.
///
/// The belts run from the top of the playfield down toward the containers.
/// [bins] containers share the bottom row. With two to four [lanes] the belts sit
/// side by side. Containers stay inside the viewport on common portrait sizes.
class PlayfieldLayout {
  PlayfieldLayout._({
    required this.width,
    required this.height,
    required this.beltTop,
    required this.beltHeight,
    required this.objectSize,
    required this.frames,
    required this.lanes,
  });

  factory PlayfieldLayout(
    double rawWidth,
    double rawHeight, {
    int bins = 3,
    int lanes = 1,
  }) {
    final double width = rawWidth.isFinite && rawWidth > 0 ? rawWidth : 1;
    final double height = rawHeight.isFinite && rawHeight > 0 ? rawHeight : 1;
    final int binCount = bins < 1 ? 1 : bins;
    final int laneCount = lanes < 1 ? 1 : (lanes > 4 ? 4 : lanes);

    final double clusterWidth = width > 560 ? 520 : width;
    final double clusterLeft = (width - clusterWidth) / 2;
    final double pad = clusterWidth < 360 ? 10 : 14;
    double gap = clusterWidth < 360 ? 6 : 8;
    if (binCount <= 3) {
      gap += 2;
    }

    const double topMargin = 12;
    const double bottomMargin = 10;
    const double beltToBins = 14;
    final double available = height - topMargin - bottomMargin;

    double binHeight = height * 0.2;
    if (binHeight < 84) {
      binHeight = 84;
    }
    if (binHeight > 124) {
      binHeight = 124;
    }
    final double maxBin = available * 0.42;
    if (binHeight > maxBin) {
      binHeight = maxBin;
    }

    double beltHeight = available - beltToBins - binHeight;
    if (beltHeight < 72 && available > beltToBins + 48) {
      beltHeight = available * 0.58;
      if (beltHeight < 72 && available - beltToBins - 72 > 48) {
        beltHeight = 72;
      }
      binHeight = available - beltToBins - beltHeight;
    }
    if (beltHeight < 1) {
      beltHeight = 1;
    }
    if (binHeight < 1) {
      binHeight = 1;
    }

    const double beltTop = topMargin;
    var binTop = beltTop + beltHeight + beltToBins;
    if (binTop + binHeight > height - 4) {
      binHeight = height - 4 - binTop;
      if (binHeight < 1) {
        binHeight = 1;
        binTop = height - 4 - binHeight;
      }
    }

    var binWidth = (clusterWidth - pad * 2 - gap * (binCount - 1)) / binCount;
    if (binWidth < 1) {
      binWidth = 1;
    }
    final double binsLeft = clusterLeft + pad;

    // Each belt is a column. Two belts split the cluster with a gap.
    final double usable = clusterWidth - pad * 2;
    double laneWidth;
    if (laneCount == 1) {
      laneWidth = (clusterWidth * 0.46).clamp(1.0, 210.0);
      if (laneWidth < 112) {
        laneWidth = usable;
      }
    } else {
      final double gaps = (laneCount == 2 ? 18.0 : 10.0) * (laneCount - 1);
      laneWidth = ((usable - gaps) / laneCount).clamp(1.0, 180.0);
    }
    if (laneWidth > width - 16) {
      laneWidth = width - 16;
    }
    if (laneWidth < 1) {
      laneWidth = 1;
    }
    final double laneGap = laneCount == 1 ? 0 : (laneCount == 2 ? 18 : 10);
    final double beltsWidth = laneWidth * laneCount + laneGap * (laneCount - 1);
    final double firstLeft = (width - beltsWidth) / 2;
    final List<Rect> laneRects = <Rect>[
      for (var i = 0; i < laneCount; i++)
        Rect.fromLTWH(
          firstLeft + i * (laneWidth + laneGap),
          beltTop,
          laneWidth,
          beltHeight,
        ),
    ];

    var objectSize = laneWidth * 0.56;
    if (objectSize > 80) {
      objectSize = 80;
    }
    if (objectSize < 40) {
      objectSize = laneWidth * 0.7;
    }
    if (objectSize > laneWidth - 8) {
      objectSize = laneWidth - 8;
    }
    if (objectSize < 8) {
      objectSize = 8;
    }

    return PlayfieldLayout._(
      width: width,
      height: height,
      beltTop: beltTop,
      beltHeight: beltHeight,
      objectSize: objectSize,
      lanes: laneRects,
      frames: <BinFrame>[
        for (var i = 0; i < binCount; i++)
          BinFrame(
            left: binsLeft + i * (binWidth + gap),
            top: binTop,
            width: binWidth,
            height: binHeight,
          ),
      ],
    );
  }

  final double width;
  final double height;
  final double beltTop;
  final double beltHeight;
  final double objectSize;
  final List<BinFrame> frames;

  /// One rectangle per running belt, left to right.
  final List<Rect> lanes;

  int get laneCount => lanes.length;

  double get beltBottom => beltTop + beltHeight;

  /// Left edge of the first belt.
  double get beltLeft => lanes.first.left;

  /// Width of one belt.
  double get beltWidth => lanes.first.width;

  /// Center of the first belt. Kept for single-belt callers.
  double get objectCenterX => laneCenterX(0);

  double laneCenterX(int lane) {
    final int index = lane < 0 ? 0 : (lane >= lanes.length ? 0 : lane);
    return lanes[index].center.dx;
  }

  BinFrame binFrame(int index) => frames[index];

  /// Center of an object whose belt position is [position] / [beltLength].
  double objectCenterY(double position, double beltLength) {
    final double length = beltLength <= 0 ? 1 : beltLength;
    final double t = (position / length).clamp(0.0, 1.0);
    final double inset = objectSize / 2 + 6;
    final double start = beltTop + inset;
    final double end = beltBottom - inset;
    if (end <= start) {
      return (beltTop + beltBottom) / 2;
    }
    return start + (end - start) * t;
  }

  /// Pixel distance an object travels from the spawn to the end.
  double get objectTravel {
    final double travel = objectCenterY(1, 1) - objectCenterY(0, 1);
    return travel > 0 ? travel : 0;
  }
}
