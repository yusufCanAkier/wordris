import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'haptics.dart';

Haptics createPlatformHaptics() => WebHaptics();

/// Uses the Vibration API where the browser has it (Android); does nothing
/// elsewhere (iOS Safari, desktop).
class WebHaptics implements Haptics {
  WebHaptics() : isAvailable = _hasVibrate();

  @override
  final bool isAvailable;

  static bool _hasVibrate() {
    try {
      return (web.window.navigator as JSObject).has('vibrate');
    } catch (_) {
      return false;
    }
  }

  @override
  void pulse(HapticStrength strength) {
    if (!isAvailable) return;
    final milliseconds = switch (strength) {
      HapticStrength.light => 8,
      HapticStrength.medium => 18,
      HapticStrength.heavy => 35,
    };
    try {
      web.window.navigator.vibrate(milliseconds.toJS);
    } catch (_) {
      // Browsers refuse to vibrate before the first touch; ignore.
    }
  }
}
