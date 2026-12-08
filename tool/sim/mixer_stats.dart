// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

import '../levels/level_files.dart';

// Measures the Mixer with the casual bot: how often a mix of a nearly full
// board has to be repaired, trades a tray letter or cannot help, and what
// one or three mixes do to the share of games won. With --jokers it
// measures the jokers as well, alone and together with the Mixer.
//
//   dart run tool/sim/mixer_stats.dart                 hard and boss levels
//   dart run tool/sim/mixer_stats.dart --levels 20-60  a range (or 5,10,15)
//   dart run tool/sim/mixer_stats.dart --games 100     games per level
//   dart run tool/sim/mixer_stats.dart --candidates 4  another setting of
//                                                      GameConfig.mixCandidates
//   dart run tool/sim/mixer_stats.dart --jokers        the jokers too

/// The help the bot may use in one batch of games.
typedef Help = ({String name, int mixes, int hints, int wilds, int erasers});

const _mixerOnly = <Help>[
  (name: 'no help', mixes: 0, hints: 0, wilds: 0, erasers: 0),
  (name: '1 mix', mixes: 1, hints: 0, wilds: 0, erasers: 0),
  (name: '3 mixes', mixes: 3, hints: 0, wilds: 0, erasers: 0),
];

const _withJokers = <Help>[
  (name: '2 hints', mixes: 0, hints: 2, wilds: 0, erasers: 0),
  (name: '2 erasers', mixes: 0, hints: 0, wilds: 0, erasers: 2),
  (name: '2 wild letters', mixes: 0, hints: 0, wilds: 2, erasers: 0),
  (name: '1 mix + 2 hints', mixes: 1, hints: 2, wilds: 0, erasers: 0),
  (name: '1 mix + 2 erasers', mixes: 1, hints: 0, wilds: 0, erasers: 2),
  (name: '1 mix + 2 wild letters', mixes: 1, hints: 0, wilds: 2, erasers: 0),
  (name: '3 mixes + 2 erasers', mixes: 3, hints: 0, wilds: 0, erasers: 2),
  (name: '3 mixes + 2 wild letters', mixes: 3, hints: 0, wilds: 2, erasers: 0),
];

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
  Help help,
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
      mixes: help.mixes,
      hints: help.hints,
      wilds: help.wilds,
      erasers: help.erasers,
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
  final conditions = [
    ..._mixerOnly,
    if (arguments.contains('--jokers')) ..._withJokers,
  ];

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
          for (var index = 0; index < conditions.length; index++) {
            totals[(code, index)] = _add(
              totals[(code, index)] ?? _none,
              _play(player, level, games, conditions[index], candidates),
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
    int? base;
    for (var index = 0; index < conditions.length; index++) {
      final help = conditions[index];
      var total = _none;
      for (final part in results) {
        total = _add(total, part[(code, index)] ?? _none);
      }
      final made = total.tried - total.useless;
      final won = 1000 * total.wins ~/ total.games;
      base ??= won;
      final gain = ((won - base) / 10).toStringAsFixed(1);
      print(
        '$code ${help.name}: won ${percent(total.wins, total.games)}'
        '${index == 0 ? '' : ' (+$gain)'}'
        '${help.mixes == 0 ? '' : '; ${total.tried} mixes tried, '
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
