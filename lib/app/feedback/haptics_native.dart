import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'haptics.dart';

Haptics createPlatformHaptics() => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.android => const SystemHaptics(),
  _ => const NoHaptics(),
};

/// The phone's own haptics, through Flutter: the Taptic Engine's light,
/// medium and heavy impacts on the iPhone. The system decides whether they
/// are felt (its own haptics setting, the hardware).
class SystemHaptics implements Haptics {
  const SystemHaptics();

  @override
  bool get isAvailable => true;

  @override
  void pulse(HapticStrength strength) => unawaited(_pulse(strength));

  static Future<void> _pulse(HapticStrength strength) async {
    try {
      await switch (strength) {
        HapticStrength.light => HapticFeedback.lightImpact(),
        HapticStrength.medium => HapticFeedback.mediumImpact(),
        HapticStrength.heavy => HapticFeedback.heavyImpact(),
      };
    } on Object {
      // A device that cannot buzz is not a reason to stop the game.
    }
  }
}
