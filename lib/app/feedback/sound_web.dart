import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'sound.dart';
import 'sound_score.dart';

SoundPlayer createPlatformSoundPlayer() => WebSoundPlayer();

/// Synthesises every sound with Web Audio oscillators: no audio files to
/// load, no decode delay, and it works in iOS Safari once the context has
/// been resumed from a touch.
class WebSoundPlayer implements SoundPlayer {
  WebSoundPlayer() {
    // Resume from the browser's own input events as well as from the game's
    // pointer handlers: Safari only accepts some event types as a gesture.
    final resume = ((web.Event _) => unlock()).toJS;
    for (final type in const ['pointerup', 'touchend', 'click', 'keydown']) {
      web.document.addEventListener(type, resume);
    }
  }

  web.AudioContext? _context;
  web.GainNode? _master;
  bool _failed = false;

  @override
  void unlock() {
    if (_failed) return;
    try {
      var context = _context;
      if (context == null) {
        context = _context = web.AudioContext();
        _master = context.createGain()
          ..gain.value = soundVolume
          ..connect(context.destination);
      }
      if (context.state != 'running') context.resume();
    } catch (_) {
      _failed = true;
    }
  }

  // Nothing takes the browser's sound away from the page.
  @override
  void restore() {}

  @override
  void play(SoundCue cue) {
    final context = _context;
    if (context == null || _failed || context.state != 'running') return;
    try {
      _play(cue);
    } catch (_) {
      _failed = true;
    }
  }

  void _play(SoundCue cue) {
    for (final tone in soundScore(cue)) {
      _tone(tone);
    }
  }

  /// One enveloped oscillator note.
  void _tone(Tone tone) {
    final context = _context!;
    final start = context.currentTime + tone.delay;
    final end = start + tone.duration;

    final oscillator = context.createOscillator()..type = tone.type.name;
    oscillator.frequency.setValueAtTime(tone.frequency, start);
    if (tone.endFrequency case final endFrequency?) {
      oscillator.frequency.exponentialRampToValueAtTime(endFrequency, end);
    }

    final envelope = context.createGain();
    envelope.gain
      ..setValueAtTime(toneFloor, start)
      ..exponentialRampToValueAtTime(tone.gain, start + toneAttack)
      ..exponentialRampToValueAtTime(toneFloor, end);

    oscillator.connect(envelope);
    envelope.connect(_master!);
    oscillator
      ..start(start)
      ..stop(end + 0.02);
  }
}
