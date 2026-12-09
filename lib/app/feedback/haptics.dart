import 'haptics_none.dart' if (dart.library.js_interop) 'haptics_web.dart';

enum HapticStrength {
  /// A letter landed or was picked.
  light,

  /// A word cleared.
  medium,

  /// A chain, a streak, the end of the game.
  heavy,
}

/// Makes the device buzz. Kept behind an interface because the browser API
/// (`navigator.vibrate`) does not exist in iOS Safari; the native apps will
/// plug the system haptics in here.
abstract class Haptics {
  /// Whether this device can vibrate at all.
  bool get isAvailable;

  void pulse(HapticStrength strength);
}

class NoHaptics implements Haptics {
  const NoHaptics();

  @override
  bool get isAvailable => false;

  @override
  void pulse(HapticStrength strength) {}
}

Haptics createHaptics() => createPlatformHaptics();
