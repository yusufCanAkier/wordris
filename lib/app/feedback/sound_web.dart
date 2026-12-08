import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

import 'sound.dart';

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

  static const _volume = 0.5;

  /// C major pentatonic, the scale every melodic cue is drawn from.
  static const _scale = [0, 2, 4, 7, 9];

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
          ..gain.value = _volume
          ..connect(context.destination);
      }
      if (context.state != 'running') context.resume();
    } catch (_) {
      _failed = true;
    }
  }

  /// Frequency of scale degree [degree] above middle C.
  static double _note(int degree) {
    final octave = degree ~/ _scale.length;
    final semitone = _scale[degree % _scale.length] + 12 * octave;
    return 261.63 * math.pow(2, semitone / 12);
  }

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
    final step = cue.step.clamp(0, 12);
    switch (cue.kind) {
      case SoundKind.select:
        _tone(_note(5 + step), 0.07, gain: 0.25, type: 'triangle');
      case SoundKind.land:
        _tone(150, 0.11, endFrequency: 70, gain: 0.5);
      case SoundKind.word:
        // One rising note per letter, higher for later chain steps.
        final letters = cue.letters.clamp(3, 8);
        for (var i = 0; i < letters; i++) {
          _tone(
            _note(5 + 2 * step + i),
            0.16,
            delay: i * 0.045,
            gain: 0.3,
            type: 'triangle',
          );
        }
      case SoundKind.burst:
        _tone(_note(12 + 2 * step), 0.28, gain: 0.3);
        _tone(_note(14 + 2 * step), 0.34, delay: 0.05, gain: 0.25);
      case SoundKind.chain:
        _tone(
          _note(5 + 2 * step),
          0.3,
          endFrequency: _note(10 + 2 * step),
          gain: 0.25,
          type: 'sawtooth',
        );
      case SoundKind.streak:
        for (var i = 0; i < 3; i++) {
          _tone(
            _note(7 + step + 2 * i),
            0.18,
            delay: i * 0.07,
            gain: 0.28,
            type: 'square',
          );
        }
      case SoundKind.reject:
        _tone(130, 0.2, endFrequency: 95, gain: 0.3, type: 'sawtooth');
      case SoundKind.speedUp:
        _tone(_note(7), 0.1, gain: 0.25, type: 'triangle');
        _tone(_note(9), 0.14, delay: 0.08, gain: 0.25, type: 'triangle');
      case SoundKind.mix:
        // A quick run up and down, like tiles being stirred.
        const steps = [5, 9, 7, 11, 9, 12];
        for (var i = 0; i < steps.length; i++) {
          _tone(
            _note(steps[i]),
            0.09,
            delay: i * 0.07,
            gain: 0.22,
            type: 'triangle',
          );
        }
      case SoundKind.gameOver:
        for (var i = 0; i < 4; i++) {
          _tone(
            _note(9 - 2 * i),
            0.3,
            delay: i * 0.16,
            gain: 0.3,
            type: 'triangle',
          );
        }
    }
  }

  /// One enveloped oscillator note.
  void _tone(
    double frequency,
    double duration, {
    double delay = 0,
    double? endFrequency,
    double gain = 0.3,
    String type = 'sine',
  }) {
    final context = _context!;
    final start = context.currentTime + delay;
    final end = start + duration;

    final oscillator = context.createOscillator()..type = type;
    oscillator.frequency.setValueAtTime(frequency, start);
    if (endFrequency != null) {
      oscillator.frequency.exponentialRampToValueAtTime(endFrequency, end);
    }

    final envelope = context.createGain();
    envelope.gain
      ..setValueAtTime(0.0001, start)
      ..exponentialRampToValueAtTime(gain, start + 0.012)
      ..exponentialRampToValueAtTime(0.0001, end);

    oscillator.connect(envelope);
    envelope.connect(_master!);
    oscillator
      ..start(start)
      ..stop(end + 0.02);
  }
}
