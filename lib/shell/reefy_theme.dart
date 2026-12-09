import 'package:material_ui/material_ui.dart';

import 'package:reefy/shell/reefy_colors.dart';

/// Night theme with chunky, rounded type.
ThemeData reefyTheme({String? fontFamily}) {
  final ColorScheme scheme =
      ColorScheme.fromSeed(
        seedColor: ReefyColors.sun,
        brightness: Brightness.dark,
      ).copyWith(
        primary: ReefyColors.sun,
        onPrimary: ReefyColors.ink,
        secondary: ReefyColors.mint,
        surface: ReefyColors.ink,
        onSurface: ReefyColors.cream,
      );

  return ThemeData(
    colorScheme: scheme,
    fontFamily: fontFamily,
    scaffoldBackgroundColor: ReefyColors.ink,
    splashColor: const Color(0x1FFFF8EC),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: ReefyColors.sun,
      selectionColor: Color(0x66FFC93C),
      selectionHandleColor: ReefyColors.sun,
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: ReefyColors.sun,
      thumbColor: ReefyColors.sun,
      inactiveTrackColor: ReefyColors.surfaceHigh,
      trackHeight: 8,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> states) => states.contains(WidgetState.selected)
            ? ReefyColors.ink
            : ReefyColors.mist,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> states) => states.contains(WidgetState.selected)
            ? ReefyColors.sun
            : ReefyColors.surfaceHigh,
      ),
    ),
    // Dialogs, toasts, text actions and tabs match the night cards instead of
    // the stock Material look.
    dialogTheme: DialogThemeData(
      backgroundColor: ReefyColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: ReefyColors.stroke, width: 1.5),
      ),
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: ReefyColors.cream,
        fontSize: 22,
        fontWeight: FontWeight.w900,
      ),
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: ReefyColors.mist,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: ReefyColors.surfaceHigh,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: ReefyColors.stroke, width: 1.5),
      ),
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: ReefyColors.cream,
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ReefyColors.sun,
        minimumSize: const Size(48, 48),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      indicatorColor: ReefyColors.sun,
      indicatorSize: TabBarIndicatorSize.label,
      labelColor: ReefyColors.cream,
      unselectedLabelColor: ReefyColors.mist,
      dividerColor: Colors.transparent,
      overlayColor: WidgetStateProperty.all(const Color(0x14FFF8EC)),
      labelStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w900,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: ReefyColors.sun,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ReefyColors.sun,
        foregroundColor: ReefyColors.ink,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
    ),
  );
}
