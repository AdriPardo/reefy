import 'package:flutter/services.dart';

import 'package:reefy/core/product_info.dart';
import 'package:reefy/shell/reefy_colors.dart';

/// Locks the shell to portrait and applies the ink system bars.
///
/// [ProductInfo.targetFrameRate] is the commercial target of 60 frames per
/// second. Flutter schedules against the display refresh rate, so Phase 0
/// does not install a custom ticker. A wakelock plugin is also deferred:
/// nothing in this phase needs to keep the screen awake beyond the OS default.
Future<void> applyShellChrome() {
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: ReefyColors.ink,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  return SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);
}
