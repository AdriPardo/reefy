import 'dart:async';

import 'package:flutter/services.dart';

/// Strength of a vibration cue.
enum HapticCue { tap, success, milestone, mistake, heavy }

/// Vibration port. Devices use the platform channel; tests record.
abstract interface class HapticOutput {
  void fire(HapticCue cue);
}

class PlatformHaptics implements HapticOutput {
  const PlatformHaptics();

  @override
  void fire(HapticCue cue) {
    final Future<void> call = switch (cue) {
      HapticCue.tap => HapticFeedback.selectionClick(),
      HapticCue.success => HapticFeedback.lightImpact(),
      HapticCue.milestone => HapticFeedback.mediumImpact(),
      HapticCue.mistake => HapticFeedback.heavyImpact(),
      HapticCue.heavy => HapticFeedback.vibrate(),
    };
    unawaited(call.catchError((Object _) {}));
  }
}

class RecordingHaptics implements HapticOutput {
  final List<HapticCue> fired = <HapticCue>[];

  @override
  void fire(HapticCue cue) => fired.add(cue);
}

/// Haptics with an on/off switch stored on the save.
class HapticDirector {
  HapticDirector({HapticOutput? output, this.enabled = true})
    : output = output ?? const PlatformHaptics();

  final HapticOutput output;
  bool enabled;

  void fire(HapticCue cue) {
    if (!enabled) {
      return;
    }
    try {
      output.fire(cue);
    } on Object {
      // A missing vibrator must not stop the round.
    }
  }
}
