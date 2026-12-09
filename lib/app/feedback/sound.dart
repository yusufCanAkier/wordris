import 'sound_native.dart' if (dart.library.js_interop) 'sound_web.dart';

/// The kinds of sound the game makes.
enum SoundKind {
  /// A letter was picked (tray) or added to the selection (bonus mode).
  select,

  /// A letter came to rest on the board.
  land,

  /// A word was recognised; plays one note per letter.
  word,

  /// The tiles of a word burst.
  burst,

  /// A second or later step of a chain reaction.
  chain,

  /// Words in consecutive moves.
  streak,

  /// The submitted letters are not a word.
  reject,

  /// The endless mode sped up.
  speedUp,

  /// The letters on the board changed places (the Mixer).
  mix,

  gameOver,
}

/// One sound to play. [step] raises the pitch: the chain step, the streak
/// length or the position in the selection. [letters] is the word length
/// for [SoundKind.word].
class SoundCue {
  const SoundCue(this.kind, {this.step = 0, this.letters = 0});

  final SoundKind kind;
  final int step;
  final int letters;

  @override
  String toString() => '${kind.name}($step,$letters)';
}

/// Plays [SoundCue]s. Implementations must never throw: sound is optional.
abstract class SoundPlayer {
  /// Called on user input. Browsers only allow sound to start from there;
  /// the phone gets its clips ready and keeps its audio awake.
  void unlock();

  void play(SoundCue cue);

  /// Called after something else had the device's sound to itself: a
  /// full-screen ad. Sets the device up for the game's sounds again.
  void restore();
}

class SilentSoundPlayer implements SoundPlayer {
  const SilentSoundPlayer();

  @override
  void unlock() {}

  @override
  void play(SoundCue cue) {}

  @override
  void restore() {}
}

/// The sound player for the platform the app runs on: Web Audio oscillators
/// in the browser, rendered clips on the iPhone. Both play the notes of
/// `soundScore`.
SoundPlayer createSoundPlayer() => createPlatformSoundPlayer();
