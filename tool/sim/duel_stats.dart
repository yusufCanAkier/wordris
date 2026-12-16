// ignore_for_file: avoid_print

import 'dart:io';

import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

// Measures the rivals of the duel mode: how often each one loses to a
// stand-in for a player, how many words a game has, and what moving first
// is worth. The numbers in docs/kapisma.md come from here.
//
//   dart run tool/sim/duel_stats.dart               both languages
//   dart run tool/sim/duel_stats.dart --lang en     one language
//   dart run tool/sim/duel_stats.dart --games 400   games per pairing

/// Stand-ins for players: one who sees about half the words and does not
/// think about the other side, and one who sees most and often does.
const _players = {
  'casual': RivalSkill(notice: 0.5, care: 0.1),
  'careful': RivalSkill(notice: 0.8, care: 0.6),
};

String _percent(double value) => '${value.round()}%'.padLeft(5);

void main(List<String> arguments) {
  var games = 300;
  var codes = ['tr', 'en'];
  for (var i = 0; i < arguments.length; i++) {
    switch (arguments[i]) {
      case '--games':
        games = int.parse(arguments[++i]);
      case '--lang':
        codes = [arguments[++i]];
    }
  }

  for (final code in codes) {
    final language = Language.byCode(code)!;
    final dictionary = Dictionary.fromLines(
      File('assets/dict/$code.txt').readAsStringSync(),
    );
    print('\n== ${language.name} · $games games per pairing ==');
    print(
      'The player is the first side and starts, as in the game. Shares '
      'are the player\'s.',
    );
    for (final MapEntry(key: name, value: player) in _players.entries) {
      print('\n$name player (notice ${player.notice}, care ${player.care})');
      print('rival   wins  draws  losses  points  rival points  words/game');
      for (final (index, rival) in GameConfig.duelRivals.indexed) {
        final stats = simulateDuels(
          language,
          dictionary,
          first: player,
          second: rival,
          games: games,
          starts: DuelSide.first,
        );
        print(
          '${index + 1}'.padRight(6) +
              _percent(stats.firstWinRate) +
              _percent(100 * stats.draws / games).padLeft(7) +
              _percent(stats.secondWinRate).padLeft(8) +
              (stats.firstScore / games).toStringAsFixed(1).padLeft(8) +
              (stats.secondScore / games).toStringAsFixed(1).padLeft(14) +
              stats.wordsPerGame.toStringAsFixed(1).padLeft(12),
        );
      }
    }

    print('\nMoving first, two equal players (share of the side that starts)');
    for (final MapEntry(key: name, value: player) in _players.entries) {
      final stats = simulateDuels(
        language,
        dictionary,
        first: player,
        second: player,
        games: games,
        starts: DuelSide.first,
      );
      print(
        '${name.padRight(8)} wins ${_percent(stats.firstWinRate)}  '
        'losses ${_percent(stats.secondWinRate)}  '
        'full boards ${stats.fullBoards}',
      );
    }
  }
}
