@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

import 'support/players.dart';

/// Measures what the board-aware letter dealing changes, against the first
/// prototype's dealer, with the real word lists and scripted players.
///
/// Prints a table; run with `WORDRIS_SIM_GAMES=300 dart test
/// test/dealing_measure_test.dart` for steadier numbers.
void main() {
  final games =
      int.tryParse(Platform.environment['WORDRIS_SIM_GAMES'] ?? '') ?? 30;

  const before = GameRules(dealing: LetterDealing.bag, assistChance: 0.3);
  const after = GameRules();

  Dictionary load(Language language) => Dictionary.fromLines(
    File('../../assets/dict/${language.code}.txt').readAsStringSync(),
  );

  String fixed(num value, [int digits = 1]) => value.toStringAsFixed(digits);

  for (final language in Language.all) {
    group('${language.code}:', () {
      late Dictionary dictionary;
      setUpAll(() => dictionary = load(language));

      ({double words, double moves, double scoringTurns}) turnBased(
        GameRules rules, {
        required bool casual,
      }) {
        var words = 0, moves = 0, turns = 0, scoring = 0;
        for (var seed = 1; seed <= games; seed++) {
          final game = TurnBasedGame(
            language: language,
            dictionary: dictionary,
            seed: seed,
            rules: rules,
          );
          if (casual) {
            playTurnBasedCasually(game, SeededRng(seed * 104729));
          } else {
            playTurnBasedAtRandom(
              game,
              SeededRng(seed * 7919),
              beforeMove: () {
                turns++;
                if (hasScoringMove(game)) scoring++;
              },
            );
          }
          words += game.words.length;
          moves += game.moves;
        }
        return (
          words: words / games,
          moves: moves / games,
          scoringTurns: turns == 0 ? 0 : scoring / turns,
        );
      }

      ({double words, double moves}) realtime(
        GameRules rules, {
        required bool casual,
      }) {
        var words = 0, moves = 0;
        for (var seed = 1; seed <= games; seed++) {
          final game = RealtimeGame(
            language: language,
            dictionary: dictionary,
            seed: seed,
            rules: rules,
          );
          if (casual) {
            playRealtimeCasually(game, SeededRng(seed * 104729));
          } else {
            playRealtimeAtRandom(game, SeededRng(seed * 7919));
          }
          words += game.words.length;
          moves += game.moves;
        }
        return (words: words / games, moves: moves / games);
      }

      test('main mode: more words and a slower fill', () {
        final randomBefore = turnBased(before, casual: false);
        final randomAfter = turnBased(after, casual: false);
        final casualBefore = turnBased(before, casual: true);
        final casualAfter = turnBased(after, casual: true);
        // ignore: avoid_print
        print(
          '[${language.code}] main mode, $games games each\n'
          '  random player   words ${fixed(randomBefore.words)} -> '
          '${fixed(randomAfter.words)}, moves until full '
          '${fixed(randomBefore.moves)} -> ${fixed(randomAfter.moves)}, '
          'turns with a scoring move '
          '${fixed(randomBefore.scoringTurns * 100, 0)}% -> '
          '${fixed(randomAfter.scoringTurns * 100, 0)}%\n'
          '  casual beginner words ${fixed(casualBefore.words)} -> '
          '${fixed(casualAfter.words)}, moves until full '
          '${fixed(casualBefore.moves)} -> ${fixed(casualAfter.moves)}',
        );

        expect(
          randomAfter.scoringTurns,
          greaterThan(randomBefore.scoringTurns + 0.05),
          reason: 'a scoring move should be on offer more often',
        );
        expect(casualAfter.words, greaterThan(casualBefore.words * 1.3));
        expect(casualAfter.moves, greaterThan(casualBefore.moves * 1.3));
      });

      test('endless mode: more words and a slower fill', () {
        final randomBefore = realtime(before, casual: false);
        final randomAfter = realtime(after, casual: false);
        final casualBefore = realtime(before, casual: true);
        final casualAfter = realtime(after, casual: true);
        // ignore: avoid_print
        print(
          '[${language.code}] endless mode, $games games each\n'
          '  random player   words ${fixed(randomBefore.words)} -> '
          '${fixed(randomAfter.words)}, letters until over '
          '${fixed(randomBefore.moves)} -> ${fixed(randomAfter.moves)}\n'
          '  casual beginner words ${fixed(casualBefore.words)} -> '
          '${fixed(casualAfter.words)}, letters until over '
          '${fixed(casualBefore.moves)} -> ${fixed(casualAfter.moves)}',
        );

        expect(casualAfter.words, greaterThan(casualBefore.words));
      });

      test('bonus mode: a word is almost always on the board', () {
        var stuck = 0, turns = 0;
        for (var seed = 1; seed <= games; seed++) {
          final game = TapSelectGame(
            language: language,
            dictionary: dictionary,
            seed: seed,
            rules: after,
          );
          stuck += playTapSelectSimply(game, maxMoves: 60);
          turns += game.moves;
        }
        // ignore: avoid_print
        print(
          '[${language.code}] bonus mode, $games games: '
          '$stuck of $turns turns began with no word on the board',
        );

        expect(stuck / turns, lessThan(0.02));
      });
    });
  }
}
