import 'dart:math' as math;

import 'sound.dart';

/// The shapes an oscillator can have; the names are those of Web Audio.
enum Waveform { sine, triangle, square, sawtooth }

/// One enveloped oscillator note of a sound. Times are in seconds, [gain]
/// is the peak of the envelope.
class Tone {
  const Tone(
    this.frequency,
    this.duration, {
    this.delay = 0,
    this.endFrequency,
    this.gain = 0.3,
    this.type = Waveform.sine,
  });

  final double frequency;
  final double duration;

  /// How long after the start of the sound the note begins.
  final double delay;

  /// Where the pitch glides to by the end of the note, if it glides.
  final double? endFrequency;
  final double gain;
  final Waveform type;

  @override
  String toString() =>
      '${type.name} ${frequency.toStringAsFixed(2)}'
      '${endFrequency == null ? '' : '>${endFrequency!.toStringAsFixed(2)}'}'
      ' ${duration}s @$delay x$gain';
}

/// How loud the whole game is, before the device's own volume.
const soundVolume = 0.5;

/// How fast a note comes in, in seconds.
const toneAttack = 0.012;

/// The level a note starts from and fades to; an exponential ramp cannot
/// reach zero.
const toneFloor = 0.0001;

/// C major pentatonic, the scale every melodic cue is drawn from.
const _scale = [0, 2, 4, 7, 9];

/// Frequency of scale degree [degree] above middle C.
double _note(int degree) {
  final octave = degree ~/ _scale.length;
  final semitone = _scale[degree % _scale.length] + 12 * octave;
  return 261.63 * math.pow(2, semitone / 12);
}

/// The notes of [cue]. Every platform plays these: the browser with Web
/// Audio oscillators, the phone from a clip rendered out of them.
List<Tone> soundScore(SoundCue cue) {
  final step = cue.step.clamp(0, 12);
  switch (cue.kind) {
    case SoundKind.select:
      return [Tone(_note(5 + step), 0.07, gain: 0.25, type: Waveform.triangle)];
    case SoundKind.land:
      return const [Tone(150, 0.11, endFrequency: 70, gain: 0.5)];
    case SoundKind.word:
      // One rising note per letter, higher for later chain steps.
      final letters = cue.letters.clamp(3, 8);
      return [
        for (var i = 0; i < letters; i++)
          Tone(
            _note(5 + 2 * step + i),
            0.16,
            delay: i * 0.045,
            gain: 0.3,
            type: Waveform.triangle,
          ),
      ];
    case SoundKind.burst:
      return [
        Tone(_note(12 + 2 * step), 0.28, gain: 0.3),
        Tone(_note(14 + 2 * step), 0.34, delay: 0.05, gain: 0.25),
      ];
    case SoundKind.chain:
      return [
        Tone(
          _note(5 + 2 * step),
          0.3,
          endFrequency: _note(10 + 2 * step),
          gain: 0.25,
          type: Waveform.sawtooth,
        ),
      ];
    case SoundKind.streak:
      return [
        for (var i = 0; i < 3; i++)
          Tone(
            _note(7 + step + 2 * i),
            0.18,
            delay: i * 0.07,
            gain: 0.28,
            type: Waveform.square,
          ),
      ];
    case SoundKind.reject:
      return const [
        Tone(130, 0.2, endFrequency: 95, gain: 0.3, type: Waveform.sawtooth),
      ];
    case SoundKind.speedUp:
      return [
        Tone(_note(7), 0.1, gain: 0.25, type: Waveform.triangle),
        Tone(_note(9), 0.14, delay: 0.08, gain: 0.25, type: Waveform.triangle),
      ];
    case SoundKind.mix:
      // A quick run up and down, like tiles being stirred.
      const steps = [5, 9, 7, 11, 9, 12];
      return [
        for (var i = 0; i < steps.length; i++)
          Tone(
            _note(steps[i]),
            0.09,
            delay: i * 0.07,
            gain: 0.22,
            type: Waveform.triangle,
          ),
      ];
    case SoundKind.gameOver:
      return [
        for (var i = 0; i < 4; i++)
          Tone(
            _note(9 - 2 * i),
            0.3,
            delay: i * 0.16,
            gain: 0.3,
            type: Waveform.triangle,
          ),
      ];
  }
}
