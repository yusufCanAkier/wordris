import 'dart:async';
import 'dart:typed_data';

import 'sound.dart';
import 'sound_score.dart';
import 'sound_synth.dart';

/// The part of the device that plays rendered clips. Everything here may
/// fail; [ClipSoundPlayer] catches it.
abstract class ClipOutput {
  /// Sets the device up for the game's sounds. Nothing is loaded or played
  /// before this has finished.
  Future<void> open();

  /// Gets the clip [wav] ready to be played without delay. [name] tells
  /// clips apart.
  Future<ClipVoice> load(String name, Uint8List wav);

  /// Keeps the audio hardware running between sounds ([warm]) or lets it
  /// rest. A device whose hardware has gone to sleep starts the next sound
  /// late.
  Future<void> keepWarm(bool warm);
}

/// One loaded clip.
abstract class ClipVoice {
  /// Plays the clip, which is not playing, from its beginning.
  Future<void> start();

  /// Cuts the clip off and plays it again from its beginning.
  Future<void> restart();

  Future<void> dispose();
}

class _Clip {
  _Clip(this.seconds);

  final double seconds;

  /// The loaded clip, or null when it could not be loaded.
  late final Future<ClipVoice?> voice;

  /// When the clip will have finished playing.
  Duration busyUntil = Duration.zero;
}

/// Plays the sounds of the game from clips rendered out of [soundScore] and
/// handed to a [ClipOutput]: the sound player of the phone apps.
///
/// The clips a game is likely to need are made ready on the first touch;
/// the rest when they are first asked for. Never throws: after repeated
/// failures the game goes on in silence.
class ClipSoundPlayer implements SoundPlayer {
  ClipSoundPlayer(
    this._output, {
    Duration Function()? clock,
    this.maxLate = const Duration(milliseconds: 250),
    this.restAfter = const Duration(seconds: 20),
    this.maxClips = 40,
    this.maxFailures = 3,
  }) : _clock = clock ?? _stopwatchClock() {
    // At once, not on the first sound: the device should know from the
    // start that this app's sounds are the kind that respect the silent
    // switch and play alongside the player's music.
    _opened = _output.open().then(
      (_) => true,
      onError: (Object _) {
        _failed = true;
        return false;
      },
    );
  }

  static Duration Function() _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// The sounds an ordinary game makes, made ready ahead of time.
  static const warmUp = [
    SoundCue(SoundKind.select),
    SoundCue(SoundKind.land),
    SoundCue(SoundKind.word, letters: 3),
    SoundCue(SoundKind.word, letters: 4),
    SoundCue(SoundKind.word, letters: 5),
    SoundCue(SoundKind.burst),
    SoundCue(SoundKind.word, letters: 6),
    SoundCue(SoundKind.word, letters: 7),
    SoundCue(SoundKind.streak),
    SoundCue(SoundKind.streak, step: 1),
    SoundCue(SoundKind.chain, step: 1),
    SoundCue(SoundKind.word, step: 1, letters: 3),
    SoundCue(SoundKind.word, step: 1, letters: 4),
    SoundCue(SoundKind.burst, step: 1),
    SoundCue(SoundKind.burst, step: 2),
    SoundCue(SoundKind.mix),
    SoundCue(SoundKind.reject),
    SoundCue(SoundKind.speedUp),
    SoundCue(SoundKind.gameOver),
    SoundCue(SoundKind.select, step: 1),
    SoundCue(SoundKind.select, step: 2),
    SoundCue(SoundKind.select, step: 3),
    SoundCue(SoundKind.select, step: 4),
    SoundCue(SoundKind.select, step: 5),
    SoundCue(SoundKind.select, step: 6),
  ];

  /// How long the hardware is given to finish a clip before it is counted
  /// as free again.
  static const _slack = Duration(milliseconds: 80);

  /// How often a touch asks the device again to stay warm; the system may
  /// have stopped it in between (a call, the app in the background).
  static const _rewarmEvery = Duration(seconds: 5);

  final ClipOutput _output;
  final Duration Function() _clock;

  /// A sound that could not start within this of being asked for is
  /// dropped: late is worse than silent.
  final Duration maxLate;

  /// How long after the last touch the audio hardware is allowed to rest.
  final Duration restAfter;

  /// How many clips are kept loaded; the least recently played go first.
  final int maxClips;

  /// How many failures in a row end the sound for this run of the app.
  final int maxFailures;

  late Future<bool> _opened;
  // Kept in order of last use.
  final _clips = <String, _Clip>{};
  bool _failed = false;
  int _failures = 0;
  bool _warmedUp = false;
  Duration? _keptWarmAt;
  Timer? _rest;

  /// Whether the sound has been given up for this run of the app.
  bool get hasFailed => _failed;

  /// The clips that are loaded or loading, least recently played first.
  Iterable<String> get loadedClips => _clips.keys;

  static String clipName(SoundCue cue) {
    final step = cue.step.clamp(0, 12);
    return switch (cue.kind) {
      SoundKind.word => 'word-$step-${cue.letters.clamp(3, 8)}',
      SoundKind.select ||
      SoundKind.burst ||
      SoundKind.chain ||
      SoundKind.streak => '${cue.kind.name}-$step',
      SoundKind.land ||
      SoundKind.reject ||
      SoundKind.speedUp ||
      SoundKind.mix ||
      SoundKind.gameOver => cue.kind.name,
    };
  }

  @override
  void unlock() {
    if (_failed) return;
    _stayWarm();
    if (_warmedUp) return;
    _warmedUp = true;
    unawaited(_warmUp());
  }

  @override
  void play(SoundCue cue) {
    if (_failed) return;
    _stayWarm();
    unawaited(_play(_clip(cue), _clock()));
  }

  /// Whoever had the sound may have left the device set up for their kind
  /// of sound, and asleep. It is set up again before the next sound; the
  /// clips stay loaded.
  @override
  void restore() {
    if (_failed) return;
    _opened = _opened.then((open) async {
      if (!open) return false;
      try {
        await _output.open();
      } on Object {
        // As it was left, then: the sounds still play.
      }
      return true;
    });
    _keptWarmAt = null;
  }

  Future<void> _warmUp() async {
    for (final cue in warmUp) {
      if (_failed) return;
      await _clip(cue).voice;
    }
  }

  _Clip _clip(SoundCue cue) {
    final name = clipName(cue);
    // Taken out and put back so the map stays in order of last use.
    final clip = _clips.remove(name) ?? _load(name, cue);
    _clips[name] = clip;
    _trim();
    return clip;
  }

  _Clip _load(String name, SoundCue cue) {
    final tones = soundScore(cue);
    final clip = _Clip(scoreSeconds(tones));
    clip.voice = _voice(name, tones, clip);
    return clip;
  }

  Future<ClipVoice?> _voice(String name, List<Tone> tones, _Clip clip) async {
    if (!await _opened) return null;
    try {
      final voice = await _output.load(name, renderWav(tones));
      _failures = 0;
      return voice;
    } on Object {
      // Not kept, so the next request tries again.
      if (identical(_clips[name], clip)) _clips.remove(name);
      _failure();
      return null;
    }
  }

  void _trim() {
    while (_clips.length > maxClips) {
      final oldest = _clips.keys.first;
      unawaited(_dispose(_clips.remove(oldest)!));
    }
  }

  Future<void> _dispose(_Clip clip) async {
    try {
      await (await clip.voice)?.dispose();
    } on Object {
      // Nothing left to do with it.
    }
  }

  Future<void> _play(_Clip clip, Duration asked) async {
    final voice = await clip.voice;
    if (voice == null || _failed) return;
    final now = _clock();
    if (now - asked > maxLate) return;
    final playing = now < clip.busyUntil;
    clip.busyUntil =
        now + Duration(microseconds: (clip.seconds * 1e6).round()) + _slack;
    try {
      await (playing ? voice.restart() : voice.start());
      _failures = 0;
    } on Object {
      _failure();
    }
  }

  void _failure() {
    if (++_failures < maxFailures) return;
    _failed = true;
    _rest?.cancel();
    final clips = [..._clips.values];
    _clips.clear();
    for (final clip in clips) {
      unawaited(_dispose(clip));
    }
    unawaited(_keepWarm(false));
  }

  void _stayWarm() {
    _rest?.cancel();
    _rest = Timer(restAfter, () {
      _keptWarmAt = null;
      unawaited(_keepWarm(false));
    });
    final now = _clock();
    final last = _keptWarmAt;
    if (last != null && now - last < _rewarmEvery) return;
    _keptWarmAt = now;
    unawaited(_keepWarm(true));
  }

  Future<void> _keepWarm(bool warm) async {
    if (!await _opened) return;
    try {
      await _output.keepWarm(warm);
    } on Object {
      // The sounds still play, only later after a silence.
    }
  }
}
