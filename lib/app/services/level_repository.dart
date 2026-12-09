import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:wordris_core/wordris_core.dart';

/// What the map needs to know about every level without opening its file.
class LevelIndex {
  const LevelIndex({required this.count, required this.kinds});

  factory LevelIndex.fromJson(Map<String, Object?> json) =>
      LevelIndex(count: json['count']! as int, kinds: json['kinds']! as String);

  /// Levels that have a file of their own.
  final int count;

  /// One letter per level: t(utorial), n(ormal), h(ard), b(oss).
  final String kinds;

  /// The level whose numbers level [id] uses: itself, or, past the last
  /// file, one of the final hundred in turn. The board and the letters
  /// still follow [id], so a repeated level is a new one to play.
  int sourceOf(int id) {
    if (id <= count) return id;
    final from = count >= GameConfig.repeatFrom ? GameConfig.repeatFrom : 1;
    return from + (id - count - 1) % (count - from + 1);
  }

  LevelKind kindOf(int id) => switch (kinds[sourceOf(id) - 1]) {
    't' => LevelKind.tutorial,
    'h' => LevelKind.hard,
    'b' => LevelKind.boss,
    _ => LevelKind.normal,
  };
}

/// Loads the level files bundled with the app.
class LevelRepository {
  LevelRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  Future<LevelIndex>? _index;
  final Map<int, Future<LevelSpec>> _levels = {};
  final Map<String, Future<Map<String, LevelScript>>> _scripts = {};

  Future<Map<String, Object?>> _json(String name) async =>
      jsonDecode(await _bundle.loadString('assets/levels/$name'))
          as Map<String, Object?>;

  Future<LevelIndex> index() =>
      _index ??= _json('index.json').then(LevelIndex.fromJson);

  /// Level [id], from 1. There is no last level.
  Future<LevelSpec> level(int id) => _levels.putIfAbsent(id, () async {
    final source = (await index()).sourceOf(id);
    final file = '${source.toString().padLeft(3, '0')}.json';
    final level = LevelSpec.fromJson(await _json(file));
    return source == id ? level : level.copyWith(id: id);
  });

  /// The hand-drawn opening of [level] in [language], if it has one.
  Future<LevelScript?> script(LevelSpec level, Language language) async {
    final name = level.script;
    if (name == null) return null;
    final scripts = await _scripts.putIfAbsent(language.code, () async {
      final json = await _json('scripts.${language.code}.json');
      return {
        for (final MapEntry(key: name, value: script) in json.entries)
          name: LevelScript.fromJson(script! as Map<String, Object?>),
      };
    });
    return scripts[name];
  }
}
