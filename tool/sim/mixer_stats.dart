// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

import '../levels/level_files.dart';

// Measures the Mixer with the casual bot: how often a mix of a nearly full
// board has to be repaired, trades a tray letter or cannot help, and what
// one or three mixes do to the share of games won.
//
//   dart run tool/sim/mixer_stats.dart                 hard and boss levels
//   dart run tool/sim/mixer_stats.dart --levels 20-60  a range (or 5,10,15)
//   dart run tool/sim/mixer_stats.dart --games 100     games per level
//   dart run tool/sim/mixer_stats.dart --candidates 4  another setting of
//                                                      GameConfig.mixCandidates

/// The numbers of one batch of games, as plain data that crosses isolates.
typedef Batch = ({
  int games,
  int wins,
  int tried,
  int useless,
  int repaired,
  int swapped,
  int openings,
});

const _none = (
  games: 0,
  wins: 0,
  tried: 0,
  useless: 0,
  repaired: 0,
  swapped: 0,
  openings: 0,
);

Batch _add(Batch a, Batch b) => (
  games: a.games + b.games,
  wins: a.wins + b.wins,
  tried: a.tried + b.tried,
  useless: a.useless + b.useless,
  repaired: a.repaired + b.repaired,
  swapped: a.swapped + b.swapped,
  openings: a.openings + b.openings,
);

Batch _play(
  Player player,
  LevelSpec level,
  int games,
  int mixes,
  int? candidates,
) {
  final script = player.scripts[level.script];
  final board = buildLevelBoard(
    level,
    player.language,
    player.dictionary,
    script: script,
  );
  final bot = LevelBot(player.fragments);
  var wins = 0;
  var tried = 0;
  var useless = 0;
  var repaired = 0;
  var swapped = 0;
  var openings = 0;
  for (var attempt = 1; attempt <= games; attempt++) {
    final game = LevelGame(
      level: level,
      language: player.language,
      dictionary: player.dictionary,
      attempt: attempt,
      script: script,
      startingBoard: board,
    );
    final outcome = bot.play(
      game,
      SeededRng((game.seed ^ 0x5F3759DF) & 0xFFFFFFFF),
      mixes: mixes,
      mixCandidates: candidates,
      onMix: (plan) {
        tried++;
        if (plan == null) {
          useless++;
          return;
        }
        if (plan.repaired) repaired++;
        if (plan.swap != null) swapped++;
        openings += plan.openings;
      },
    );
    if (outcome.won) wins++;
  }
  return (
    games: games,
    wins: wins,
    tried: tried,
    useless: useless,
    repaired: repaired,
    swapped: swapped,
    openings: openings,
  );
}

Future<void> main(List<String> arguments) async {
  String? option(String name) {
    final index = arguments.indexOf('--$name');
    return index >= 0 && index + 1 < arguments.length
        ? arguments[index + 1]
        : null;
  }

  final games = int.parse(option('games') ?? '200');
  final candidates = int.tryParse(option('candidates') ?? '');
  final codes = (option('lang') ?? 'tr,en').split(',');
  final chosen = option('levels');
  final levels = [
    for (final id in levelIds())
      if (chosen == null
          ? const {LevelKind.hard, LevelKind.boss}.contains(readLevel(id).kind)
          : _parseIds(chosen).contains(id))
        readLevel(id),
  ];
  const conditions = [0, 1, 3];

  final workers = Platform.numberOfProcessors.clamp(1, 8);
  final jobs = [
    for (final code in codes)
      for (final level in levels) (code, jsonEncode(level.toJson())),
  ];
  final results = await Future.wait([
    for (var worker = 0; worker < workers; worker++)
      Isolate.run(() {
        final players = <String, Player>{};
        final totals = <(String, int), Batch>{};
        for (var index = worker; index < jobs.length; index += workers) {
          final (code, json) = jobs[index];
          final player = players.putIfAbsent(
            code,
            () => Player(Language.byCode(code)!),
          );
          final level = LevelSpec.fromJson(
            jsonDecode(json) as Map<String, Object?>,
          );
          for (final mixes in conditions) {
            totals[(code, mixes)] = _add(
              totals[(code, mixes)] ?? _none,
              _play(player, level, games, mixes, candidates),
            );
          }
        }
        return totals;
      }),
  ]);

  String percent(int part, int whole) =>
      whole == 0 ? '-' : '${(100 * part / whole).toStringAsFixed(1)}%';

  print(
    '${levels.length} levels, $games games each, casual bot'
    '${candidates == null ? '' : ', $candidates candidates a mix'}',
  );
  for (final code in codes) {
    for (final mixes in conditions) {
      var total = _none;
      for (final part in results) {
        total = _add(total, part[(code, mixes)] ?? _none);
      }
      final made = total.tried - total.useless;
      print(
        '$code ${mixes == 0 ? 'no mixes' : 'up to $mixes'}: '
        'won ${percent(total.wins, total.games)}'
        '${mixes == 0 ? '' : '; ${total.tried} mixes tried, '
                  'no use ${percent(total.useless, total.tried)}, '
                  'repaired ${percent(total.repaired, total.tried)}, '
                  'tray letter traded ${percent(total.swapped, total.tried)}, '
                  'openings ${made == 0 ? '-' : (total.openings / made).toStringAsFixed(2)} '
                  'a mix'}',
      );
    }
  }
}

Set<int> _parseIds(String text) {
  final ids = <int>{};
  for (final part in text.split(',')) {
    final range = part.split('-');
    final from = int.parse(range.first);
    final to = int.parse(range.last);
    for (var id = from; id <= to; id++) {
      ids.add(id);
    }
  }
  return ids;
}
