import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris/app/services/level_repository.dart';
import 'package:wordris_core/wordris_core.dart';

/// Checks the level files that ship with the app against the real word
/// lists: a bad run of the level tools must fail here.
void main() {
  const directory = 'assets/levels';

  Map<String, Object?> json(String name) =>
      jsonDecode(File('$directory/$name').readAsStringSync())
          as Map<String, Object?>;

  final index = LevelIndex.fromJson(json('index.json'));
  final levels = [
    for (var id = 1; id <= index.count; id++)
      LevelSpec.fromJson(json('${id.toString().padLeft(3, '0')}.json')),
  ];
  final dictionaries = {
    for (final language in Language.all)
      language: Dictionary.fromLines(
        File('assets/dict/${language.code}.txt').readAsStringSync(),
      ),
  };
  Map<String, LevelScript> scripts(Language language) => {
    for (final MapEntry(key: name, value: script) in json(
      'scripts.${language.code}.json',
    ).entries)
      name: LevelScript.fromJson(script! as Map<String, Object?>),
  };

  test('there is a file for every level up to the last authored one', () {
    expect(index.count, GameConfig.lastAuthoredLevel);
    expect(index.kinds, hasLength(index.count));
    final files = Directory(directory)
        .listSync()
        .map((entry) => entry.uri.pathSegments.last)
        .where((name) => RegExp(r'^\d{3}\.json$').hasMatch(name));
    expect(files, hasLength(index.count));
    for (final (position, level) in levels.indexed) {
      expect(level.id, position + 1);
      expect(index.kindOf(level.id), level.kind, reason: 'level ${level.id}');
    }
  });

  test('levels past the last file repeat the final hundred', () {
    expect(index.sourceOf(300), 300);
    expect(index.sourceOf(301), 201);
    expect(index.sourceOf(400), 300);
    expect(index.sourceOf(401), 201);
    expect(index.kindOf(310), levels[209].kind);
  });

  test('the map follows the rhythm of the design', () {
    expect(levels.first.kind, LevelKind.tutorial);
    for (final level in levels) {
      final id = level.id;
      final reason = 'level $id';
      // Every fifth level is a hard one and every tenth a boss with two
      // goals; the first ten levels are gentler.
      final expected = switch (id) {
        5 => LevelKind.normal,
        10 => LevelKind.hard,
        _ when id % 10 == 0 => LevelKind.boss,
        _ when id % 5 == 0 => LevelKind.hard,
        _ => null,
      };
      if (expected != null) {
        expect(level.kind, expected, reason: reason);
      } else {
        expect(
          level.kind,
          anyOf(LevelKind.normal, LevelKind.tutorial),
          reason: reason,
        );
      }
      expect(
        level.goals,
        hasLength(level.kind == LevelKind.boss ? 2 : 1),
        reason: reason,
      );
      expect(level.width, inInclusiveRange(5, 6), reason: reason);
      expect(level.height, inInclusiveRange(6, 8), reason: reason);
      expect(level.assist, inInclusiveRange(0, 1), reason: reason);
      expect(level.minWordLength, inInclusiveRange(3, 4), reason: reason);
      // Generated levels say which template they came from.
      expect(
        level.template,
        id > GameConfig.handTunedLevels ? isNotNull : isNull,
        reason: reason,
      );
    }
    // The first levels show every move; later ones leave the player alone.
    expect(levels[0].guide, GuideLevel.full);
    expect(levels[59].guide, GuideLevel.none);
  });

  test('levels that ask for four letters exist and say so', () {
    final strict = levels.where((level) => level.minWordLength == 4);
    expect(strict, isNotEmpty);
    expect(strict.first.id, 38);
  });

  test('every level has star thresholds for every language', () {
    for (final level in levels) {
      for (final language in Language.all) {
        final stars = level.starsFor(language.code);
        expect(stars, isNotNull, reason: 'level ${level.id}');
        expect(stars!.three, greaterThan(0), reason: 'level ${level.id}');
        expect(
          stars.two - stars.three,
          greaterThanOrEqualTo(GameConfig.minStarGap),
          reason: 'level ${level.id} ${language.code}',
        );
      }
    }
  });

  for (final language in Language.all) {
    final dictionary = dictionaries[language]!;

    group('${language.code}:', () {
      test('every level starts with a sound board', () {
        final named = scripts(language);
        for (final level in levels) {
          final board = buildLevelBoard(
            level,
            language,
            dictionary,
            script: named[level.script],
          );
          final reason = 'level ${level.id}';
          expect(checkLevelBoard(level, board), isEmpty, reason: reason);
          expect(board.isSettled, isTrue, reason: reason);
          expect(
            WordFinder(
              dictionary,
              minLength: level.minWordLength,
            ).findAll(board),
            isEmpty,
            reason: reason,
          );
          // The same file gives the same board again.
          expect(
            buildLevelBoard(
              level,
              language,
              dictionary,
              script: named[level.script],
            ).toRows(),
            board.toRows(),
            reason: reason,
          );
        }
      });

      test('the guided moves of the first levels do what they say', () {
        final named = scripts(language);
        final guided = levels.where(
          (level) => named[level.script]?.moves.isNotEmpty ?? false,
        );
        expect(guided.map((level) => level.id), [1, 2, 6, 17]);

        for (final level in guided) {
          final script = named[level.script]!;
          final game = LevelGame(
            level: level,
            language: language,
            dictionary: dictionary,
            script: script,
          );
          for (final move in script.moves) {
            // The level of the wild letter starts with taking it out, and
            // until then no letter of the tray makes a word.
            if (move.letter == Tile.wildMark) {
              for (var slot = 0; slot < game.tray.length; slot++) {
                expect(MoveAdvisor.completions(game, slot), isEmpty);
              }
              expect(game.offerWild(), hasLength(1));
            }
            final slot = game.tray.indexWhere(
              (tile) => move.letter == Tile.wildMark
                  ? tile.isWild
                  : tile.letter == move.letter,
            );
            expect(slot, isNot(-1), reason: 'level ${level.id}');
            // The player is told which word the move makes; nothing else
            // may clear with it.
            expect(MoveAdvisor.completions(game, slot)[move.column], [
              move.word,
            ], reason: 'level ${level.id}');
            final events = game.drop(slot, move.column);
            final cleared = events.whereType<WordsCleared>();
            expect(cleared, hasLength(1), reason: 'level ${level.id}');
            expect(cleared.single.words.map((word) => word.word), [move.word]);
          }
          expect(dictionary.contains(script.moves.last.word), isTrue);
        }
      });

      test('the level that teaches the Mixer is stuck until it is mixed, and '
          'the mix opens two moves', () {
        final named = scripts(language);
        final level = levels.singleWhere((level) => level.script == 'mixer');
        expect(level.id, 4);
        final script = named['mixer']!;
        expect(script.mixed, hasLength(script.layout.length));

        LevelGame start([int attempt = 1]) => LevelGame(
          level: level,
          language: language,
          dictionary: dictionary,
          script: script,
          attempt: attempt,
        );

        /// The (tray slot, column) pairs that make a word.
        List<(int, int)> openings(LevelGame game) => [
          for (var slot = 0; slot < game.tray.length; slot++)
            for (var col = 0; col < game.board.width; col++)
              if ((game.preview(slot, col)?.chains ?? 0) > 0) (slot, col),
        ];
        List<String> stack(LevelGame game) =>
            game.board.toRows().sublist(game.board.height - 3);

        final game = start();
        expect(stack(game), script.layout);
        expect(openings(game), isEmpty, reason: 'no move before the mix');
        expect(game.canMix, isTrue);

        final plan = game.planMix()!;
        expect(plan.swap, isNull);
        final events = game.applyMix(plan);
        expect(events.single, isA<TilesMixed>());
        expect(stack(game), script.mixed);
        expect(game.finder.findClearable(game.board), isEmpty);
        expect(game.moves, 0);
        // At least two thirds of the letters have moved: it shows.
        expect(
          plan.moves.length * 3,
          greaterThanOrEqualTo(game.board.tileCount * 2),
        );

        // Two letters of the tray make a word each, in two columns each.
        final open = openings(game);
        expect(open.map((opening) => opening.$1).toSet(), {0, 1});
        expect(open, hasLength(4));

        // Whichever is played first, the other still has its word.
        for (final (slot, col) in open) {
          final played = start()..applyMix(start().planMix()!);
          final other = played.tray[1 - slot];
          final first = played.drop(slot, col);
          expect(first.whereType<WordsCleared>(), hasLength(1));
          final next = played.tray.indexOf(other);
          expect(next, isNot(-1));
          expect(
            [
              for (var column = 0; column < played.board.width; column++)
                played.preview(next, column)?.chains ?? 0,
            ],
            contains(greaterThan(0)),
            reason: '$slot in column $col first',
          );
        }

        // Every attempt opens the same way.
        final again = start(5);
        expect(stack(again), script.layout);
        again.applyMix(again.planMix()!);
        expect(stack(again), script.mixed);
      });

      test('the first bonus rounds are rich in words', () {
        final paths = PathWordFinder(dictionary);
        for (var number = 1; number <= 12; number++) {
          final game = BonusGame(
            number: number,
            language: language,
            dictionary: dictionary,
          );
          final found = paths.findWords(game.board).keys;
          expect(
            found.length,
            greaterThanOrEqualTo(GameConfig.bonusMinWords),
            reason: 'bonus $number',
          );
          expect(
            found
                .where(
                  (word) => word.runes.length >= GameConfig.bonusLongWordLength,
                )
                .length,
            greaterThanOrEqualTo(GameConfig.bonusMinLongWords),
            reason: 'bonus $number',
          );
        }
      });
    });
  }
}
