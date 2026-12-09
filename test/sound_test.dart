import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordris/app/feedback/haptics.dart';
import 'package:wordris/app/feedback/haptics_native.dart';
import 'package:wordris/app/feedback/sound.dart';
import 'package:wordris/app/feedback/sound_clips.dart';
import 'package:wordris/app/feedback/sound_native.dart';
import 'package:wordris/app/feedback/sound_score.dart';
import 'package:wordris/app/feedback/sound_synth.dart';

/// How strongly [samples] ring at [frequency] (the Goertzel algorithm).
double _strengthAt(Float64List samples, double frequency) {
  final coefficient = 2 * math.cos(2 * math.pi * frequency / clipSampleRate);
  var previous = 0.0;
  var beforeThat = 0.0;
  for (final sample in samples) {
    final current = sample + coefficient * previous - beforeThat;
    beforeThat = previous;
    previous = current;
  }
  return math.sqrt(
        previous * previous +
            beforeThat * beforeThat -
            coefficient * previous * beforeThat,
      ) /
      samples.length;
}

double _peak(Float64List samples) =>
    samples.fold(0, (peak, sample) => math.max(peak, sample.abs()));

/// A clip that was loaded, and what was done with it.
class _FakeVoice implements ClipVoice {
  _FakeVoice(this.name, this._log, this._output);

  final String name;
  final List<String> _log;
  final _FakeOutput _output;

  @override
  Future<void> start() async {
    if (_output.playingFails) throw StateError('no sound');
    _log.add('start $name');
  }

  @override
  Future<void> restart() async => _log.add('restart $name');

  @override
  Future<void> dispose() async => _log.add('dispose $name');
}

class _FakeOutput implements ClipOutput {
  final log = <String>[];
  final wavs = <String, Uint8List>{};
  final opened = Completer<void>();
  bool openFails = false;
  bool loadingFails = false;
  bool playingFails = false;

  /// When set, loading waits for it.
  Completer<void>? loadGate;

  Iterable<String> get loaded =>
      log.where((line) => line.startsWith('load ')).map((line) {
        return line.substring(5);
      });

  @override
  Future<void> open() async {
    log.add('open');
    if (openFails) throw StateError('no audio');
    await opened.future;
  }

  @override
  Future<ClipVoice> load(String name, Uint8List wav) async {
    await loadGate?.future;
    if (loadingFails) throw StateError('cannot load $name');
    log.add('load $name');
    wavs[name] = wav;
    return _FakeVoice(name, log, this);
  }

  @override
  Future<void> keepWarm(bool warm) async => log.add(warm ? 'warm' : 'rest');
}

/// What the plugin was asked to do, in place of the device.
class _FakeGlobalPlatform implements GlobalAudioplayersPlatformInterface {
  final contexts = <Map<String, dynamic>>[];

  @override
  Future<void> init() async {}

  @override
  Future<void> setGlobalAudioContext(AudioContext ctx) async =>
      contexts.add(ctx.toJson());

  @override
  Future<void> emitGlobalLog(String message) async {}

  @override
  Future<void> emitGlobalError(String code, String message) async {}

  @override
  Stream<GlobalAudioEvent> getGlobalEventStream() => const Stream.empty();
}

class _FakePlayerPlatform extends AudioplayersPlatformInterface {
  final calls = <String>[];
  final sources = <String, String>{};
  final _events = <String, StreamController<AudioEvent>>{};
  bool sourcesFail = false;

  /// The calls without the player ids, which are random.
  List<String> get actions => [for (final call in calls) call.split(' ').first];

  String _log(String action, String playerId, [Object? detail]) {
    calls.add(
      detail == null ? '$action $playerId' : '$action $playerId $detail',
    );
    return playerId;
  }

  @override
  Future<void> create(String playerId) async {
    _log('create', playerId);
    _events[playerId] = StreamController<AudioEvent>.broadcast();
  }

  @override
  Stream<AudioEvent> getEventStream(String playerId) =>
      _events[playerId]!.stream;

  @override
  Future<void> setSourceUrl(
    String playerId,
    String url, {
    bool? isLocal,
    String? mimeType,
  }) async {
    _log('setSourceUrl', playerId, 'local=$isLocal');
    if (sourcesFail) {
      // As the device does it: the call succeeds, the failure is an event.
      _events[playerId]!.addError(PlatformException(code: 'DarwinAudioError'));
      return;
    }
    sources[playerId] = url;
    _events[playerId]!.add(
      const AudioEvent(eventType: AudioEventType.prepared, isPrepared: true),
    );
  }

  @override
  Future<void> setReleaseMode(String playerId, ReleaseMode releaseMode) async =>
      _log('setReleaseMode', playerId, releaseMode.name);

  @override
  Future<void> resume(String playerId) async => _log('resume', playerId);

  @override
  Future<void> pause(String playerId) async => _log('pause', playerId);

  @override
  Future<void> stop(String playerId) async => _log('stop', playerId);

  @override
  Future<void> release(String playerId) async => _log('release', playerId);

  @override
  Future<void> dispose(String playerId) async {
    _log('dispose', playerId);
    await _events.remove(playerId)?.close();
  }

  @override
  Future<int?> getCurrentPosition(String playerId) async =>
      fail('the position is asked for on every frame; it must stay off');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('unexpected call to the plugin: ${invocation.memberName}');
}

void main() {
  group('the notes of the sounds', () {
    // The browser played exactly these before the notes were shared with
    // the phone; a change here changes how the game sounds everywhere.
    test('are the ones the browser has always played', () {
      String score(SoundKind kind, {int step = 0, int letters = 0}) =>
          soundScore(SoundCue(kind, step: step, letters: letters)).join(' | ');

      expect(score(SoundKind.select), 'triangle 523.26 0.07s @0.0 x0.25');
      expect(
        score(SoundKind.select, step: 2),
        'triangle 659.27 0.07s @0.0 x0.25',
      );
      expect(score(SoundKind.land), 'sine 150.00>70.00 0.11s @0.0 x0.5');
      expect(
        score(SoundKind.word, letters: 3),
        'triangle 523.26 0.16s @0.0 x0.3 | '
        'triangle 587.34 0.16s @0.045 x0.3 | '
        'triangle 659.27 0.16s @0.09 x0.3',
      );
      expect(
        score(SoundKind.burst),
        'sine 1318.53 0.28s @0.0 x0.3 | sine 1760.03 0.34s @0.05 x0.25',
      );
      expect(
        score(SoundKind.chain, step: 1),
        'sawtooth 659.27>1318.53 0.3s @0.0 x0.25',
      );
      expect(
        score(SoundKind.streak),
        'square 659.27 0.18s @0.0 x0.28 | '
        'square 880.01 0.18s @0.07 x0.28 | '
        'square 1174.68 0.18s @0.14 x0.28',
      );
      expect(score(SoundKind.reject), 'sawtooth 130.00>95.00 0.2s @0.0 x0.3');
      expect(
        score(SoundKind.speedUp),
        'triangle 659.27 0.1s @0.0 x0.25 | triangle 880.01 0.14s @0.08 x0.25',
      );
      expect(
        score(SoundKind.mix),
        [
          for (final (i, pitch) in const [
            '523.26',
            '880.01',
            '659.27',
            '1174.68',
            '880.01',
            '1318.53',
          ].indexed)
            'triangle $pitch 0.09s @${i * 0.07} x0.22',
        ].join(' | '),
      );
      expect(
        score(SoundKind.gameOver),
        [
          for (final (i, pitch) in const [
            '880.01',
            '659.27',
            '523.26',
            '392.00',
          ].indexed)
            'triangle $pitch 0.3s @${i * 0.16} x0.3',
        ].join(' | '),
      );
      expect(soundVolume, 0.5);
    });

    test('a word plays a note per letter, between 3 and 8', () {
      int notes(int letters) =>
          soundScore(SoundCue(SoundKind.word, letters: letters)).length;

      expect(
        [notes(0), notes(3), notes(5), notes(8), notes(12)],
        [3, 3, 5, 8, 8],
      );
    });

    test('later chain steps sound higher', () {
      double pitch(int step) =>
          soundScore(SoundCue(SoundKind.burst, step: step)).first.frequency;

      expect(pitch(1), greaterThan(pitch(0)));
      expect(pitch(40), pitch(12));
    });
  });

  group('a rendered clip', () {
    test('rings at the pitch of its note', () {
      final samples = renderSamples(const [Tone(440, 0.3)]);

      expect(samples.length, ((0.3 + 0.04) * clipSampleRate).ceil());
      expect(
        _strengthAt(samples, 440),
        greaterThan(20 * _strengthAt(samples, 660)),
      );
      expect(
        _strengthAt(samples, 440),
        greaterThan(20 * _strengthAt(samples, 220)),
      );
    });

    test('comes in fast, fades out and is as loud as in the browser', () {
      final samples = renderSamples(const [Tone(440, 0.3, gain: 0.4)]);

      expect(samples.first.abs(), lessThan(0.001));
      expect(samples.last, 0);
      expect(_peak(samples.sublist(samples.length - 2000)), lessThan(0.001));
      // The envelope peaks at the gain, 12 ms in; the game plays at half.
      expect(_peak(samples), closeTo(0.4 * soundVolume, 0.01));
      final loudest = samples.indexOf(
        samples.reduce((a, b) => a.abs() > b.abs() ? a : b),
      );
      expect(loudest / clipSampleRate, closeTo(toneAttack, 0.004));
    });

    test('glides when the note does', () {
      final samples = renderSamples(const [Tone(150, 0.11, endFrequency: 70)]);
      final start = samples.sublist(0, 1500);
      final end = samples.sublist(3000, 4500);

      expect(_strengthAt(start, 145), greaterThan(_strengthAt(start, 85)));
      expect(_strengthAt(end, 85), greaterThan(_strengthAt(end, 145)));
    });

    test('has the overtones of its waveform', () {
      Float64List wave(Waveform type) =>
          renderSamples([Tone(200, 0.3, type: type)]);
      double overtone(Float64List samples, int k) =>
          _strengthAt(samples, 200.0 * k) / _strengthAt(samples, 200);

      expect(overtone(wave(Waveform.sine), 3), lessThan(0.01));
      // Odd overtones only, falling off as 1/k (square) and 1/k² (triangle).
      expect(overtone(wave(Waveform.square), 2), lessThan(0.02));
      expect(overtone(wave(Waveform.square), 3), closeTo(1 / 3, 0.03));
      expect(overtone(wave(Waveform.triangle), 2), lessThan(0.02));
      expect(overtone(wave(Waveform.triangle), 3), closeTo(1 / 9, 0.02));
      // Every overtone, falling off as 1/k.
      expect(overtone(wave(Waveform.sawtooth), 2), closeTo(1 / 2, 0.03));
      expect(overtone(wave(Waveform.sawtooth), 3), closeTo(1 / 3, 0.03));
    });

    test('is as loud as the browser, which tames its jumpy waves', () {
      // Measured against Chrome's own oscillators: a sine and a triangle
      // reach the gain; a square and a sawtooth are scaled down until the
      // overshoot at their jumps does.
      double loudness(Waveform type) {
        final samples = renderSamples([Tone(220, 0.4, type: type)]);
        var sum = 0.0;
        for (final sample in samples) {
          sum += sample * sample;
        }
        return math.sqrt(sum / samples.length);
      }

      final sine = loudness(Waveform.sine);
      expect(loudness(Waveform.triangle) / sine, closeTo(0.816, 0.01));
      expect(loudness(Waveform.square) / sine, closeTo(1.197, 0.015));
      expect(loudness(Waveform.sawtooth) / sine, closeTo(0.692, 0.01));
    });

    test('leaves out what is too high to be played', () {
      expect(_peak(renderSamples(const [Tone(30000, 0.1)])), 0);
      // A square wave near the top keeps its note and drops the overtones.
      final high = renderSamples(const [
        Tone(9000, 0.1, type: Waveform.square),
      ]);
      expect(_peak(high), greaterThan(0.1));
    });

    test('places each note at its delay', () {
      final samples = renderSamples(const [
        Tone(440, 0.1),
        Tone(880, 0.1, delay: 0.2),
      ]);
      final gap = samples.sublist(
        (0.12 * clipSampleRate).round(),
        (0.19 * clipSampleRate).round(),
      );
      final second = samples.sublist((0.2 * clipSampleRate).round());

      expect(_peak(gap), lessThan(0.001));
      expect(
        _strengthAt(second, 880),
        greaterThan(10 * _strengthAt(second, 440)),
      );
    });

    test('never clips, whatever the game asks for', () {
      for (final kind in SoundKind.values) {
        for (final step in [0, 1, 2, 5, 12]) {
          for (final letters in [3, 8]) {
            final cue = SoundCue(kind, step: step, letters: letters);
            expect(
              _peak(renderSamples(soundScore(cue))),
              lessThan(0.99),
              reason: '$cue',
            );
          }
        }
      }
    });

    test('is a 16-bit mono WAV file', () {
      final tones = soundScore(const SoundCue(SoundKind.word, letters: 4));
      final wav = renderWav(tones);
      final data = ByteData.sublistView(wav);
      String tag(int offset) =>
          String.fromCharCodes(wav.sublist(offset, offset + 4));

      expect(
        [tag(0), tag(8), tag(12), tag(36)],
        ['RIFF', 'WAVE', 'fmt ', 'data'],
      );
      expect(data.getUint32(4, Endian.little), wav.length - 8);
      expect(data.getUint16(20, Endian.little), 1, reason: 'PCM');
      expect(data.getUint16(22, Endian.little), 1, reason: 'mono');
      expect(data.getUint32(24, Endian.little), clipSampleRate);
      expect(data.getUint32(28, Endian.little), clipSampleRate * 2);
      expect(data.getUint16(34, Endian.little), 16);
      expect(data.getUint32(40, Endian.little), wav.length - 44);
      final seconds = (wav.length - 44) / 2 / clipSampleRate;
      expect(seconds, closeTo(scoreSeconds(tones) + 0.04, 0.001));
      expect(scoreSeconds(tones), closeTo(3 * 0.045 + 0.16, 1e-9));
    });

    test('of silence is silent', () {
      final wav = silentWav(5);

      expect(wav.length, 44 + 5 * 8000 * 2);
      expect(wav.sublist(44).every((byte) => byte == 0), isTrue);
    });

    test('is made fast enough to be made on the spot', () {
      final watch = Stopwatch()..start();
      for (final cue in ClipSoundPlayer.warmUp) {
        renderWav(soundScore(cue));
      }

      expect(watch.elapsedMilliseconds, lessThan(1500));
    });
  });

  group('the sound player of the phone', () {
    late _FakeOutput output;
    var now = Duration.zero;

    ClipSoundPlayer player({
      int maxClips = 40,
      Duration restAfter = const Duration(seconds: 20),
    }) => ClipSoundPlayer(
      output,
      clock: () => now,
      maxClips: maxClips,
      restAfter: restAfter,
    );

    setUp(() {
      output = _FakeOutput()..opened.complete();
      now = Duration.zero;
    });

    test('sets the device up as it is made, before any sound', () async {
      output = _FakeOutput();
      final sound = player();
      expect(output.log, ['open']);

      sound
        ..unlock()
        ..play(const SoundCue(SoundKind.land));
      await pumpEventQueue();
      expect(output.log, ['open'], reason: 'the device is not set up yet');

      output.opened.complete();
      await pumpEventQueue();
      expect(output.log, contains('load land'));
      expect(output.log, contains('start land'));
    });

    test('gets the usual clips ready on the first touch, once', () async {
      final sound = player();
      await pumpEventQueue();
      expect(output.loaded, isEmpty);

      sound.unlock();
      await pumpEventQueue();
      expect(
        output.loaded,
        ClipSoundPlayer.warmUp.map(ClipSoundPlayer.clipName),
      );
      expect(output.loaded.toSet(), hasLength(ClipSoundPlayer.warmUp.length));
      expect(output.loaded.take(3), ['select-0', 'land', 'word-0-3']);
      expect(output.log, isNot(contains(startsWith('start'))));

      final loads = output.loaded.length;
      sound.unlock();
      await pumpEventQueue();
      expect(output.loaded, hasLength(loads));
    });

    test('plays the clip of the cue', () async {
      final sound = player()..unlock();
      await pumpEventQueue();

      sound.play(const SoundCue(SoundKind.word, letters: 5));
      await pumpEventQueue();

      expect(output.log.last, 'start word-0-5');
      expect(
        output.wavs['word-0-5'],
        renderWav(soundScore(const SoundCue(SoundKind.word, letters: 5))),
      );
    });

    test('makes a clip that is not ready yet, then keeps it', () async {
      final sound = player();

      sound.play(const SoundCue(SoundKind.chain, step: 4));
      await pumpEventQueue();
      expect(output.log, containsAllInOrder(['load chain-4', 'start chain-4']));

      now += const Duration(seconds: 2);
      sound.play(const SoundCue(SoundKind.chain, step: 4));
      await pumpEventQueue();
      expect(output.loaded.where((name) => name == 'chain-4'), hasLength(1));
    });

    test('names clips by what makes them sound different', () {
      String name(SoundKind kind, {int step = 0, int letters = 0}) =>
          ClipSoundPlayer.clipName(
            SoundCue(kind, step: step, letters: letters),
          );

      expect(name(SoundKind.land, step: 3, letters: 9), 'land');
      expect(name(SoundKind.select, step: 3), 'select-3');
      expect(name(SoundKind.burst, step: 99), 'burst-12');
      expect(name(SoundKind.word, step: 1, letters: 2), 'word-1-3');
      expect(name(SoundKind.word, letters: 11), 'word-0-8');
    });

    test('starts a clip over when it is asked for while it plays', () async {
      final sound = player();
      const land = SoundCue(SoundKind.land);

      sound.play(land);
      await pumpEventQueue();
      now += const Duration(milliseconds: 60);
      sound.play(land);
      await pumpEventQueue();
      // 110 ms of sound and some slack later it has played out.
      now += const Duration(milliseconds: 300);
      sound.play(land);
      await pumpEventQueue();

      expect(output.log.where((line) => line.endsWith(' land')), [
        'load land',
        'start land',
        'restart land',
        'start land',
      ]);
    });

    test('drops a sound that would come too late', () async {
      final sound = player();
      output.loadGate = Completer();

      sound.play(const SoundCue(SoundKind.reject));
      await pumpEventQueue();
      now += const Duration(milliseconds: 400);
      output.loadGate!.complete();
      await pumpEventQueue();
      expect(output.log, contains('load reject'));
      expect(output.log, isNot(contains('start reject')));

      sound.play(const SoundCue(SoundKind.reject));
      await pumpEventQueue();
      expect(output.log.last, 'start reject');
    });

    test('keeps only so many clips, the least recently played go', () async {
      final sound = player(maxClips: 3);
      for (final kind in [SoundKind.land, SoundKind.mix, SoundKind.reject]) {
        sound.play(SoundCue(kind));
        await pumpEventQueue();
        now += const Duration(seconds: 1);
      }
      sound.play(const SoundCue(SoundKind.land));
      await pumpEventQueue();

      sound.play(const SoundCue(SoundKind.gameOver));
      await pumpEventQueue();

      expect(sound.loadedClips, ['reject', 'land', 'gameOver']);
      expect(output.log, contains('dispose mix'));
      expect(output.log, isNot(contains('dispose land')));
    });

    test(
      'keeps the audio awake while the player plays, then lets it rest',
      () async {
        final sound = player(restAfter: const Duration(seconds: 2));

        sound.unlock();
        await pumpEventQueue();
        expect(output.log.where((line) => line == 'warm'), hasLength(1));

        // Touches close together do not ask again.
        now += const Duration(seconds: 1);
        sound
          ..unlock()
          ..play(const SoundCue(SoundKind.land));
        await pumpEventQueue();
        expect(output.log.where((line) => line == 'warm'), hasLength(1));

        // A later one does: the system may have stopped it in between.
        now += const Duration(seconds: 6);
        sound.unlock();
        await pumpEventQueue();
        expect(output.log.where((line) => line == 'warm'), hasLength(2));
        expect(output.log, isNot(contains('rest')));

        await Future<void>.delayed(const Duration(milliseconds: 2300));
        expect(output.log.last, 'rest');

        sound.unlock();
        await pumpEventQueue();
        expect(output.log.last, 'warm');
      },
    );

    test('stays silent on a device that cannot be set up', () async {
      output = _FakeOutput()..openFails = true;
      final sound = player();
      await pumpEventQueue();

      expect(sound.hasFailed, isTrue);
      sound
        ..unlock()
        ..play(const SoundCue(SoundKind.land));
      await pumpEventQueue();
      expect(output.log, ['open']);
    });

    test('gives up after failing three times in a row', () async {
      final sound = player();
      sound.play(const SoundCue(SoundKind.land));
      await pumpEventQueue();
      output.loadingFails = true;

      sound.play(const SoundCue(SoundKind.mix));
      await pumpEventQueue();
      sound.play(const SoundCue(SoundKind.mix));
      await pumpEventQueue();
      expect(sound.hasFailed, isFalse);
      expect(sound.loadedClips, ['land']);

      sound.play(const SoundCue(SoundKind.mix));
      await pumpEventQueue();
      expect(sound.hasFailed, isTrue);
      expect(output.log, contains('dispose land'));
      expect(output.log.last, 'rest');

      final calls = output.log.length;
      sound
        ..unlock()
        ..play(const SoundCue(SoundKind.land));
      await pumpEventQueue();
      expect(output.log, hasLength(calls));
    });

    test('a failure now and then does not end the sound', () async {
      final sound = player();
      const land = SoundCue(SoundKind.land);
      for (var round = 0; round < 4; round++) {
        output.playingFails = true;
        sound.play(land);
        await pumpEventQueue();
        now += const Duration(seconds: 1);
        sound.play(land);
        await pumpEventQueue();
        now += const Duration(seconds: 1);
        output.playingFails = false;
        sound.play(land);
        await pumpEventQueue();
        now += const Duration(seconds: 1);
      }

      expect(sound.hasFailed, isFalse);
      expect(output.log.where((line) => line == 'start land'), hasLength(4));
    });
  });

  group('the clips on the device', () {
    late _FakeGlobalPlatform global;
    late _FakePlayerPlatform players;
    late Directory folder;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      GlobalAudioplayersPlatformInterface.instance = global =
          _FakeGlobalPlatform();
      AudioplayersPlatformInterface.instance = players = _FakePlayerPlatform();
      folder = Directory.systemTemp.createTempSync('wordris_sound_test');
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      folder.deleteSync(recursive: true);
    });

    AudioplayersClipOutput output() =>
        AudioplayersClipOutput(directory: () async => folder);

    test(
      'are sound effects to iOS: silent switch, volume buttons, music',
      () async {
        await output().open();

        // "ambient": silenced by the ring/silent switch, mixed with what else
        // is playing. Not "playback", which ignores the switch and stops the
        // player's music.
        expect(global.contexts, [
          {'category': 'ambient', 'options': <String>[]},
        ]);
      },
    );

    test('are written out and loaded ahead of being played', () async {
      final wav = renderWav(soundScore(const SoundCue(SoundKind.land)));

      final voice = await output().load('land', wav);

      final file = File('${folder.path}/wordris_sounds/land.wav');
      expect(file.readAsBytesSync(), wav);
      expect(players.actions, ['create', 'setReleaseMode', 'setSourceUrl']);
      expect(players.calls[1], endsWith(' stop'));
      expect(players.calls[2], endsWith(' local=true'));
      expect(players.sources.values, [file.path]);

      await voice.start();
      expect(players.actions.last, 'resume');
    });

    test('start over with a stop and a start', () async {
      final voice = await output().load('land', silentWav(0.1));
      players.calls.clear();

      await voice.restart();

      expect(players.actions, ['stop', 'resume']);
    });

    test('give their player back when they are let go', () async {
      final voice = await output().load('land', silentWav(0.1));

      await voice.dispose();

      expect(players.actions.last, 'dispose');
    });

    test('that cannot be loaded leave no player behind', () async {
      players.sourcesFail = true;

      await expectLater(
        output().load('land', silentWav(0.1)),
        throwsA(isA<PlatformException>()),
      );

      expect(players.actions.last, 'dispose');
    });

    test('keep the audio awake with a loop of silence', () async {
      final device = output();

      await device.keepWarm(true);
      final file = File('${folder.path}/wordris_sounds/silence.wav');
      expect(file.readAsBytesSync(), silentWav(5));
      expect(players.actions, [
        'create',
        'setReleaseMode',
        'setSourceUrl',
        'resume',
      ]);
      expect(players.calls[1], endsWith(' loop'));

      // Asked again, e.g. after the system paused it: the same player.
      await device.keepWarm(true);
      expect(
        players.actions.where((action) => action == 'create'),
        hasLength(1),
      );
      expect(players.actions.last, 'resume');

      await device.keepWarm(false);
      expect(players.actions.last, 'pause');
    });

    test('resting before ever being kept awake does nothing', () async {
      await output().keepWarm(false);

      expect(players.calls, isEmpty);
    });

    test('play through the whole sound player', () async {
      final sound = ClipSoundPlayer(output());

      sound
        ..unlock()
        ..play(const SoundCue(SoundKind.land));
      await pumpEventQueue(times: 200);
      for (var i = 0; i < 20 && !sound.loadedClips.contains('select-6'); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await pumpEventQueue(times: 200);

      expect(sound.hasFailed, isFalse);
      expect(global.contexts.single['category'], 'ambient');
      final files = Directory('${folder.path}/wordris_sounds')
          .listSync()
          .map((file) => file.uri.pathSegments.last)
          .toSet();
      expect(files, {
        'silence.wav',
        for (final cue in ClipSoundPlayer.warmUp)
          '${ClipSoundPlayer.clipName(cue)}.wav',
      });
      // Once for the silence, once for the letter that landed.
      expect(
        players.actions.where((action) => action == 'resume'),
        hasLength(2),
      );
    });
  });

  group('on each platform', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('the iPhone plays clips and buzzes', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      GlobalAudioplayersPlatformInterface.instance = _FakeGlobalPlatform();
      AudioplayersPlatformInterface.instance = _FakePlayerPlatform();

      expect(createSoundPlayer(), isA<ClipSoundPlayer>());
      expect(createHaptics(), isA<SystemHaptics>());
      expect(createHaptics().isAvailable, isTrue);
    });

    test('a desktop is silent and still', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;

      expect(createSoundPlayer(), isA<SilentSoundPlayer>());
      expect(createHaptics().isAvailable, isFalse);
    });
  });

  group('the haptics of the phone', () {
    testWidgets('ask the system for the impact of each strength', (
      tester,
    ) async {
      final asked = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            asked.add(call.arguments);
          }
          return null;
        },
      );

      const SystemHaptics()
        ..pulse(HapticStrength.light)
        ..pulse(HapticStrength.medium)
        ..pulse(HapticStrength.heavy);
      await tester.pump();

      expect(asked, [
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.heavyImpact',
      ]);
    });

    testWidgets('never fail the game', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => throw PlatformException(code: 'unavailable'),
      );

      const SystemHaptics().pulse(HapticStrength.heavy);
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });
}
