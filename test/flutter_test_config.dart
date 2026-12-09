import 'dart:async';

import 'package:reefy/shell/reefy_widgets.dart';

/// Looping menu decoration is off in tests so `pumpAndSettle` can settle.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AmbientMotion.enabled = false;
  await testMain();
}
