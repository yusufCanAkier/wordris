import 'dart:math' as math;
import 'dart:typed_data';

import 'sound_score.dart';

/// Samples per second of the rendered clips.
const clipSampleRate = 44100;

/// Silence after the last note, so a player that stops a little early does
/// not cut the fade.
const _tail = 0.04;

/// How many overtones a note is built from at most. Enough for the lowest
/// notes of the game to sound as they do in the browser.
const _maxHarmonics = 64;

/// How long the notes of [tones] take from the first to the last, in
/// seconds.
double scoreSeconds(List<Tone> tones) => tones.fold(
  0,
  (longest, tone) => math.max(longest, tone.delay + tone.duration),
);

/// Renders [tones] the way the browser plays them (same pitches, same
/// envelope, same loudness) into the samples of one mono clip, each between
/// -1 and 1.
Float64List renderSamples(List<Tone> tones, {int sampleRate = clipSampleRate}) {
  final length = ((scoreSeconds(tones) + _tail) * sampleRate).ceil();
  final samples = Float64List(length);
  for (final tone in tones) {
    _addTone(samples, tone, sampleRate);
  }
  for (var i = 0; i < length; i++) {
    samples[i] = (samples[i] * soundVolume).clamp(-1.0, 1.0);
  }
  return samples;
}

/// Browsers scale their square and sawtooth waves down so that the
/// overshoot next to each jump (about 18% of the wave's height) stays
/// within -1 and 1. Measured against Chrome; without it these two sound
/// louder here than on the web.
const _jumpScale = 1 / 1.17898;

/// The strength of overtone [k] (1 is the note itself) of a waveform, as in
/// its Fourier series.
double _harmonic(Waveform type, int k) => switch (type) {
  Waveform.sine => k == 1 ? 1 : 0,
  Waveform.square => k.isOdd ? _jumpScale * 4 / (math.pi * k) : 0,
  Waveform.sawtooth => _jumpScale * (k.isOdd ? 2 : -2) / (math.pi * k),
  Waveform.triangle =>
    k.isOdd ? (k % 4 == 1 ? 8 : -8) / (math.pi * math.pi * k * k) : 0,
};

void _addTone(Float64List samples, Tone tone, int sampleRate) {
  final first = (tone.delay * sampleRate).round();
  final count = (tone.duration * sampleRate).round();
  if (count <= 0) return;

  final glide = (tone.endFrequency ?? tone.frequency) / tone.frequency;
  final highest = math.max(tone.frequency, tone.frequency * glide);
  // Overtones above half the sample rate cannot be played; like the
  // browser's oscillators, leave them out.
  final harmonics = [
    for (var k = 1; k <= _maxHarmonics && k * highest < sampleRate / 2; k++)
      _harmonic(tone.type, k),
  ];
  if (harmonics.isEmpty) return;

  final attack = math.min(toneAttack, tone.duration / 2);
  final rise = tone.gain / toneFloor;
  var phase = 0.0;
  for (var i = 0; i < count && first + i < samples.length; i++) {
    final t = i / sampleRate;
    final level = t < attack
        ? toneFloor * math.pow(rise, t / attack)
        : tone.gain *
              math.pow(1 / rise, (t - attack) / (tone.duration - attack));

    // sin(k x) for k = 1, 2, ... from sin(x) and cos(x).
    final sine = math.sin(phase);
    final twiceCosine = 2 * math.cos(phase);
    var previous = 0.0;
    var current = sine;
    var value = 0.0;
    for (final strength in harmonics) {
      value += strength * current;
      final next = twiceCosine * current - previous;
      previous = current;
      current = next;
    }
    samples[first + i] += level * value;

    final frequency = glide == 1
        ? tone.frequency
        : tone.frequency * math.pow(glide, t / tone.duration);
    phase += 2 * math.pi * frequency / sampleRate;
    if (phase > 2 * math.pi) phase -= 2 * math.pi;
  }
}

/// [samples] as a 16-bit mono WAV file.
Uint8List encodeWav(Float64List samples, {int sampleRate = clipSampleRate}) {
  const header = 44;
  final dataBytes = samples.length * 2;
  final bytes = ByteData(header + dataBytes);
  void tag(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      bytes.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  bytes.setUint32(4, header - 8 + dataBytes, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  bytes
    ..setUint32(16, 16, Endian.little) // size of the format block
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little) // bytes per second
    ..setUint16(32, 2, Endian.little) // bytes per sample
    ..setUint16(34, 16, Endian.little); // bits per sample
  tag(36, 'data');
  bytes.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    bytes.setInt16(header + 2 * i, (samples[i] * 32767).round(), Endian.little);
  }
  return bytes.buffer.asUint8List();
}

/// The clip of [tones], ready to be written to a file.
Uint8List renderWav(List<Tone> tones) => encodeWav(renderSamples(tones));

/// A clip of nothing, [seconds] long.
Uint8List silentWav(double seconds, {int sampleRate = 8000}) => encodeWav(
  Float64List((seconds * sampleRate).round()),
  sampleRate: sampleRate,
);
