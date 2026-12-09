import 'haptics.dart';
import 'settings.dart';
import 'sound.dart';

/// What the game layer calls to be heard and felt. Honours the player's
/// sound and vibration switches.
class GameFeedback {
  GameFeedback({required this.settings, SoundPlayer? sound, Haptics? haptics})
    : sound = sound ?? createSoundPlayer(),
      haptics = haptics ?? createHaptics();

  final AppSettings settings;
  final SoundPlayer sound;
  final Haptics haptics;

  /// Call on every touch or key press; lets the browser start the sound.
  void userActed() {
    if (settings.soundOn) sound.unlock();
  }

  void play(SoundKind kind, {int step = 0, int letters = 0}) {
    if (!settings.soundOn) return;
    sound.play(SoundCue(kind, step: step, letters: letters));
  }

  void buzz(HapticStrength strength) {
    if (!settings.hapticsOn) return;
    haptics.pulse(strength);
  }
}
