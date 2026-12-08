import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

// Shared by the level tools: reading and writing the level files, and
// running bot games on all processor cores.

const levelsDirectory = 'assets/levels';

const _encoder = JsonEncoder.withIndent('  ');

String levelPath(int id) =>
    '$levelsDirectory/${id.toString().padLeft(3, '0')}.json';

LevelSpec readLevel(int id) => LevelSpec.fromJson(
  jsonDecode(File(levelPath(id)).readAsStringSync()) as Map<String, Object?>,
);

void writeLevel(LevelSpec level) =>
    File(levelPath(level.id)).writeAsStringSync('${encode(level.toJson())}\n');

String encode(Object? json) => _encoder.convert(json);

/// Ids of the level files that exist, ascending.
List<int> levelIds() {
  final ids = <int>[];
  for (final entry in Directory(levelsDirectory).listSync()) {
    final name = entry.uri.pathSegments.last;
    final match = RegExp(r'^(\d{3})\.json$').firstMatch(name);
    if (match != null) ids.add(int.parse(match.group(1)!));
  }
  return ids..sort();
}

Map<String, LevelScript> readScripts(String languageCode) {
  final file = File('$levelsDirectory/scripts.$languageCode.json');
  if (!file.existsSync()) return const {};
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return {
    for (final MapEntry(key: name, value: script) in json.entries)
      name: LevelScript.fromJson(script! as Map<String, Object?>),
  };
}

Dictionary readDictionary(Language language) => Dictionary.fromLines(
  File('assets/dict/${language.code}.txt').readAsStringSync(),
);

/// Writes `index.json`: what the map needs to know about every level
/// without opening its file.
void writeIndex() {
  const letters = {
    LevelKind.tutorial: 't',
    LevelKind.normal: 'n',
    LevelKind.hard: 'h',
    LevelKind.boss: 'b',
  };
  final ids = levelIds();
  for (var index = 0; index < ids.length; index++) {
    if (ids[index] != index + 1) {
      throw StateError('level ${index + 1} is missing');
    }
  }
  File('$levelsDirectory/index.json').writeAsStringSync(
    '${encode({
      'count': ids.length,
      'kinds': [for (final id in ids) letters[readLevel(id).kind]].join(),
    })}\n',
  );
}

/// The numbers of one level in one language, as plain data that crosses
/// isolates.
class LevelResult {
  LevelResult(this.id, this.languageCode, LevelStats stats)
    : games = stats.games,
      passRate = stats.passRate,
      p35 = stats.movesAt(0.35),
      p50 = stats.movesAt(0.5),
      p75 = stats.movesAt(0.75),
      p90 = stats.movesAt(0.9),
      three = stats.stars.three,
      two = stats.stars.two,
      pointsPerWord = stats.pointsPerWord,
      movesPerWord = stats.movesPerWord;

  final int id;
  final String languageCode;
  final int games;
  final double passRate;
  final int p35;
  final int p50;
  final int p75;
  final int p90;
  final int three;
  final int two;
  final double pointsPerWord;
  final double movesPerWord;

  StarThresholds get stars => StarThresholds(three: three, two: two);
}

/// What one isolate needs to play a language: built once per isolate.
class Player {
  Player(this.language)
    : dictionary = readDictionary(language),
      scripts = readScripts(language.code) {
    fragments = FragmentIndex(dictionary);
  }

  final Language language;
  final Dictionary dictionary;
  final Map<String, LevelScript> scripts;
  late final FragmentIndex fragments;

  LevelResult play(
    LevelSpec level, {
    required int games,
    double notice = 0.4,
  }) => LevelResult(
    level.id,
    language.code,
    simulateLevel(
      level,
      language,
      dictionary,
      fragments,
      games: games,
      notice: notice,
      script: scripts[level.script],
    ),
  );
}

/// Plays every level in [levels] in every language of [languageCodes],
/// spread over the processor cores.
Future<List<LevelResult>> simulateAll(
  List<LevelSpec> levels,
  List<String> languageCodes, {
  required int games,
  double notice = 0.4,
}) async {
  final workers = Platform.numberOfProcessors.clamp(1, 8);
  final jobs = [
    for (final code in languageCodes)
      for (final level in levels) (code, jsonEncode(level.toJson())),
  ];
  final chunks = [
    for (var worker = 0; worker < workers; worker++)
      [
        for (var index = worker; index < jobs.length; index += workers)
          jobs[index],
      ],
  ];
  final results = await Future.wait([
    for (final chunk in chunks)
      if (chunk.isNotEmpty)
        Isolate.run(() {
          final players = <String, Player>{};
          return [
            for (final (code, json) in chunk)
              players
                  .putIfAbsent(code, () => Player(Language.byCode(code)!))
                  .play(
                    LevelSpec.fromJson(
                      jsonDecode(json) as Map<String, Object?>,
                    ),
                    games: games,
                    notice: notice,
                  ),
          ];
        }),
  ]);
  return [for (final chunk in results) ...chunk]
    ..sort((a, b) => a.id.compareTo(b.id));
}
