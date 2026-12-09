import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'sound.dart';
import 'sound_clips.dart';
import 'sound_synth.dart';

/// The iPhone plays clips; an Android app, when there is one, is to be
/// wired up and listened to before it does. Tests stay silent.
SoundPlayer createPlatformSoundPlayer() =>
    defaultTargetPlatform == TargetPlatform.iOS
    ? ClipSoundPlayer(AudioplayersClipOutput())
    : const SilentSoundPlayer();

/// Plays the clips with the `audioplayers` plugin: one player per clip,
/// loaded ahead so that playing it is a single call.
class AudioplayersClipOutput implements ClipOutput {
  AudioplayersClipOutput({Future<Directory> Function()? directory})
    : _directory = directory ?? _temporaryDirectory;

  /// How the game's sounds sit among the device's other sounds.
  ///
  /// iOS: "ambient" is the category for sound effects. It is silenced by
  /// the ring/silent switch and by locking the screen, follows the volume
  /// buttons, and plays over the player's own music without stopping it.
  static final audioContext = AudioContext(
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.ambient,
      options: const {},
    ),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  static const _folder = 'wordris_sounds';

  /// A clip is a small file on the device; one that takes longer than this
  /// to get ready will not get ready.
  static const _loadTimeout = Duration(seconds: 5);

  final Future<Directory> Function() _directory;
  Future<Directory>? _folderReady;
  Future<AudioPlayer>? _silence;

  static Future<Directory> _temporaryDirectory() async {
    try {
      return await getTemporaryDirectory();
    } on Object {
      return Directory.systemTemp;
    }
  }

  @override
  Future<void> open() => AudioPlayer.global.setAudioContext(audioContext);

  /// The plugin plays files, not bytes, on iOS: the clip is written out
  /// first. The files are written again on every run of the app.
  Future<String> _write(String name, Uint8List wav) async {
    final folder = await (_folderReady ??= () async {
      final parent = await _directory();
      return Directory('${parent.path}/$_folder').create(recursive: true);
    }());
    final file = File('${folder.path}/$name.wav');
    await file.writeAsBytes(wav, flush: true);
    return file.path;
  }

  Future<AudioPlayer> _player(
    String name,
    Uint8List wav,
    ReleaseMode releaseMode,
  ) async {
    final path = await _write(name, wav);
    // Without the position updater: it would ask the device where the clip
    // is on every frame, and keep frames coming, for as long as it plays.
    final player = AudioPlayer()..positionUpdater = null;
    try {
      await player.setReleaseMode(releaseMode);
      await player.setSourceDeviceFile(path).timeout(_loadTimeout);
      return player;
    } on Object {
      await _discard(player);
      rethrow;
    }
  }

  static Future<void> _discard(AudioPlayer player) async {
    try {
      await player.dispose();
    } on Object {
      // A player that was never created has nothing to give back.
    }
  }

  @override
  Future<ClipVoice> load(String name, Uint8List wav) async {
    // `stop` keeps the clip loaded and rewound once it has played.
    return _AudioplayersVoice(await _player(name, wav, ReleaseMode.stop));
  }

  /// The plugin lets the device's audio rest as soon as none of its players
  /// is playing, and a device woken up for every sound starts each one
  /// late. A loop of silence keeps it awake while the player is playing.
  @override
  Future<void> keepWarm(bool warm) async {
    if (!warm) {
      final silence = _silence;
      if (silence != null) await (await silence).pause();
      return;
    }
    final silence = _silence ??= _player(
      'silence',
      silentWav(5),
      ReleaseMode.loop,
    );
    final AudioPlayer player;
    try {
      player = await silence;
    } on Object {
      // Not remembered, so the next request tries again.
      if (identical(_silence, silence)) _silence = null;
      rethrow;
    }
    await player.resume();
  }
}

class _AudioplayersVoice implements ClipVoice {
  _AudioplayersVoice(this._player);

  final AudioPlayer _player;

  @override
  Future<void> start() => _player.resume();

  @override
  Future<void> restart() async {
    await _player.stop();
    await _player.resume();
  }

  @override
  Future<void> dispose() => AudioplayersClipOutput._discard(_player);
}
