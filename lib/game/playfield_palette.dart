import 'package:flutter/painting.dart';

import 'package:reefy/rules/object_color.dart';

/// Playfield colors: a sunlit reef over deep water. Kept apart from the shell palette so the game does not
/// import Flutter widgets.
///
/// The five sorting colors are picked to stay apart for common color vision
/// deficiencies, and each one also carries a symbol.
abstract final class PlayfieldPalette {
  static const Color ink = Color(0xFF0B3A5C);
  static const Color inkDeep = Color(0xFF04182C);
  static const Color cream = Color(0xFFFFF8EC);
  static const Color mist = Color(0xFFA9D6E5);
  static const Color coral = Color(0xFFFF5C7A);
  static const Color gold = Color(0xFFFFC93C);
  static const Color belt = Color(0xFF0E4C6E);
  static const Color beltStripe = Color(0xFF15608A);
  static const Color rail = Color(0xFF2A8FB0);

  static const List<Color> _fills = <Color>[
    Color(0xFFFF4D5E),
    Color(0xFF4FA8FF),
    Color(0xFFFFC83D),
    Color(0xFF2ED47A),
    Color(0xFFB06CFF),
  ];

  static const List<Color> _shades = <Color>[
    Color(0xFFC92A3C),
    Color(0xFF1F5FD1),
    Color(0xFFD99A0B),
    Color(0xFF15A057),
    Color(0xFF7C3FDB),
  ];

  static const List<Color> _lights = <Color>[
    Color(0xFFFF8A95),
    Color(0xFF85B6FF),
    Color(0xFFFFE08A),
    Color(0xFF7EEBAE),
    Color(0xFFD3A9FF),
  ];

  static Color fill(ObjectColor color) => _fills[color.index];

  static Color shade(ObjectColor color) => _shades[color.index];

  static Color light(ObjectColor color) => _lights[color.index];

  /// Symbol color drawn on top of [fill].
  static Color label(ObjectColor color) {
    return color == ObjectColor.yellow ? const Color(0xFF5A3D00) : cream;
  }
}

/// Cached paints. Callers must not mutate them.
abstract final class PlayfieldPaints {
  static final Paint endMark = Paint()..color = const Color(0x66FFF8EC);
  static final Paint miss = Paint()..color = const Color(0xCCFF5C7A);
  static final Paint leadRing = Paint()
    ..color = PlayfieldPalette.cream
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final Paint positiveFlash = Paint()..color = const Color(0x66FFFFFF);
  static final Paint negativeFlash = Paint()..color = const Color(0x99000000);
  static final Paint mouth = Paint()..color = const Color(0x40000000);
  static final Paint shadow = Paint()..color = const Color(0x40000000);
  static final Paint gloss = Paint()..color = const Color(0x4DFFFFFF);
  static final Paint slimRim = Paint()
    ..color = PlayfieldPalette.cream
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  static final List<Paint> _fills = <Paint>[
    for (final ObjectColor color in ObjectColor.values)
      Paint()..color = PlayfieldPalette.fill(color),
  ];

  static final List<Paint> _shades = <Paint>[
    for (final ObjectColor color in ObjectColor.values)
      Paint()..color = PlayfieldPalette.shade(color),
  ];

  static final List<Paint> _labels = <Paint>[
    for (final ObjectColor color in ObjectColor.values)
      Paint()..color = PlayfieldPalette.label(color),
  ];

  static Paint fill(ObjectColor color) => _fills[color.index];

  static Paint shade(ObjectColor color) => _shades[color.index];

  static Paint label(ObjectColor color) => _labels[color.index];
}
