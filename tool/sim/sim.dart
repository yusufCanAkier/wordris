// ignore_for_file: avoid_print

import 'dart:io';

import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

import '../levels/level_files.dart';

// Plays the levels with the bot and reports how they went: the share of
// games won and the move counts the star thresholds come from.
//
//   dart run tool/sim/sim.dart                      all levels, tr and en
//   dart run tool/sim/sim.dart --levels 1-60        a range (or 5,10,15)
//   dart run tool/sim/sim.dart --games 400          more games per level
//   dart run tool/sim/sim.dart --notice 0.8         the careful bot
//   dart run tool/sim/sim.dart --write              store the star thresholds
//   dart run tool/sim/sim.dart --report FILE        write the table as Markdown
//   dart run tool/sim/sim.dart --bonus              bonus round scores instead

Future<void> main(List<String> arguments) async {
  String? option(String name) {
    final index = arguments.indexOf('--$name');
    return index >= 0 && index + 1 < arguments.length
        ? arguments[index + 1]
        : null;
  }

  final codes = (option('lang') ?? 'tr,en').split(',');
  if (arguments.contains('--bonus')) {
    for (final code in codes) {
      final language = Language.byCode(code)!;
      final dictionary = readDictionary(language);
      // Without a mix, and with the free one taken when the words run out.
      for (final mixes in [0, 1]) {
        final stats = simulateBonus(language, dictionary, mixes: mixes);
        print(
          '$code bonus, ${mixes == 0 ? 'no mix' : 'free mix'}: '
          'random player median ${stats.randomMedian}, '
          'longest-word player median ${stats.greedyMedian} '
          '-> bronze/silver/gold ${stats.thresholds.join(' / ')}',
        );
      }
    }
    return;
  }

  final games = int.parse(option('games') ?? '200');
  final notice = double.parse(option('notice') ?? '0.4');
  final ids = _parseIds(option('levels')) ?? levelIds();
  final levels = [for (final id in ids) readLevel(id)];

  final watch = Stopwatch()..start();
  final results = await simulateAll(
    levels,
    codes,
    games: games,
    notice: notice,
  );
  final byLevel = <int, Map<String, LevelResult>>{};
  for (final result in results) {
    (byLevel[result.id] ??= {})[result.languageCode] = result;
  }

  final lines = <String>[];
  for (final level in levels) {
    final cells = [
      for (final code in codes)
        () {
          final r = byLevel[level.id]![code]!;
          return '$code ${r.passRate.toStringAsFixed(0).padLeft(3)}% '
              'p35 ${'${r.p35}'.padLeft(3)} p50 ${'${r.p50}'.padLeft(3)} '
              'p75 ${'${r.p75}'.padLeft(3)} p90 ${'${r.p90}'.padLeft(3)}';
        }(),
    ];
    lines.add(
      '${'${level.id}'.padLeft(3)} ${level.kind.name.padRight(8)} '
      '${cells.join('  |  ')}',
    );
  }
  lines.forEach(print);
  for (final code in codes) {
    final own = [
      for (final r in results)
        if (r.languageCode == code) r,
    ];
    final pass = own.fold(0.0, (sum, r) => sum + r.passRate) / own.length;
    final points =
        own.fold(0.0, (sum, r) => sum + r.pointsPerWord) / own.length;
    final moves = own.fold(0.0, (sum, r) => sum + r.movesPerWord) / own.length;
    print(
      '$code: average pass rate ${pass.toStringAsFixed(1)}%, '
      '${points.toStringAsFixed(2)} points and '
      '${moves.toStringAsFixed(2)} moves per word',
    );
  }
  stderr.writeln('${watch.elapsed.inSeconds} s');

  if (arguments.contains('--write')) {
    if (notice != 0.4) {
      throw ArgumentError('star thresholds come from the casual bot (0.4)');
    }
    for (final level in levels) {
      writeLevel(
        level.copyWith(
          stars: {
            ...level.stars,
            for (final code in codes) code: byLevel[level.id]![code]!.stars,
          },
        ),
      );
    }
    writeIndex();
  }

  final report = option('report');
  if (report != null) {
    File(report).writeAsStringSync(
      _markdown(levels, codes, byLevel, games: games, notice: notice),
    );
  }
}

List<int>? _parseIds(String? text) {
  if (text == null) return null;
  final ids = <int>[];
  for (final part in text.split(',')) {
    final bounds = part.split('-').map(int.parse).toList();
    for (var id = bounds.first; id <= bounds.last; id++) {
      ids.add(id);
    }
  }
  return ids;
}

String _markdown(
  List<LevelSpec> levels,
  List<String> codes,
  Map<int, Map<String, LevelResult>> byLevel, {
  required int games,
  required double notice,
}) {
  const kinds = {
    LevelKind.tutorial: 'Öğretici',
    LevelKind.normal: 'Normal',
    LevelKind.hard: 'Zor',
    LevelKind.boss: 'Boss',
  };
  final buffer = StringBuffer()
    ..writeln(
      '| No | Tür | '
      '${[for (final code in codes) '${code.toUpperCase()} geçme | ${code.toUpperCase()} 3★ / 2★ | ${code.toUpperCase()} medyan hamle'].join(' | ')} |',
    )
    ..writeln('| --- | --- |${' --- | --- | --- |' * codes.length}');
  for (final level in levels) {
    buffer.writeln(
      '| ${level.id} | ${kinds[level.kind]} | '
      '${[for (final code in codes) () {
          final r = byLevel[level.id]![code]!;
          return '%${r.passRate.round()} | ${r.three} / ${r.two} | ${r.p50}';
        }()].join(' | ')} |',
    );
  }
  return buffer.toString();
}
