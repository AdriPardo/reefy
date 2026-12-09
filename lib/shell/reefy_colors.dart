import 'package:flutter/painting.dart';

/// Shell palette: deep ocean blue, warm cream type, a sunny primary, and the
/// five sorting colors for decoration.
abstract final class ReefyColors {
  static const Color ink = Color(0xFF0B3A5C);
  static const Color inkDeep = Color(0xFF04182C);
  static const Color surface = Color(0xFF124B6E);
  static const Color surfaceHigh = Color(0xFF1A6189);
  static const Color stroke = Color(0x33FFFFFF);
  static const Color cream = Color(0xFFFFF8EC);
  static const Color mist = Color(0xFFA9D6E5);
  static const Color coral = Color(0xFFFF5C7A);
  static const Color sun = Color(0xFFFFC93C);
  static const Color sunDeep = Color(0xFFFF9F1C);
  static const Color mint = Color(0xFF35E0A1);
  static const Color mintDeep = Color(0xFF15A86F);
  static const Color sky = Color(0xFF4D9BFF);
  static const Color skyDeep = Color(0xFF2563D9);
  static const Color grape = Color(0xFFB06CFF);
  static const Color gold = Color(0xFFFFD54A);

  static const List<Color> sorting = <Color>[
    Color(0xFFFF4D5E),
    Color(0xFF4FA8FF),
    Color(0xFFFFC83D),
    Color(0xFF2ED47A),
    Color(0xFFB06CFF),
  ];
}
