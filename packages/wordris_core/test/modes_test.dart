import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

/// Rules without the word-completing assist, so letters depend on the seed
/// only.
const plainRules = GameRules(assistChance: 0);

void main() {
  final english = Language.english;
  final noWords = Dictionary(const []);

  group('TurnBasedGame', () {
    TurnBasedGame newGame({Dictionary? dictionary, int seed = 1}) =>
        TurnBasedGame(
          language: english,
          dictionary: dictionary ?? noWords,
          seed: seed,
          rules: plainRules,
        );

    test('starts with an empty board and a full tray', () {
      final game = newGame();
      expect(game.board.isEmpty, isTrue);
      expect(game.tray, hasLength(3));
      expect(game.tray.map((t) => t.id).toSet(), hasLength(3));
      expect(game.score, 0);
      expect(game.isOver, isFalse);
    });

    test('drop puts the tray letter at the bottom of the column', () {
      final game = newGame();
      final tile = game.tray[1];

      final events = game.drop(1, 4);

      expect(game.board.at(4, 7), tile);
      expect(events.single, isA<TilePlaced>());
      expect((events.single as TilePlaced).cell, const Cell(4, 7));
      expect(game.moves, 1);
    });

    test('drop refills only the used tray slot', () {
      final game = newGame();
      final before = game.tray;

      game.drop(1, 0);

      expect(game.tray[0], before[0]);
      expect(game.tray[2], before[2]);
      expect(game.tray[1], isNot(before[1]));
    });

    test('letters stack up in a column', () {
      final game = newGame();
      game.drop(0, 2);
      game.drop(0, 2);
      expect(game.board.columnHeight(2), 2);
      expect(game.board.at(2, 6), isNotNull);
    });

    test('invalid drops change nothing', () {
      final game = newGame();
      expect(game.drop(3, 0), isEmpty);
      expect(game.drop(0, 6), isEmpty);
      expect(game.drop(0, -1), isEmpty);
      expect(game.board.isEmpty, isTrue);
      expect(game.moves, 0);
    });

    test('a full column refuses more letters', () {
      final game = newGame();
      for (var i = 0; i < 8; i++) {
        expect(game.drop(0, 0), isNotEmpty);
      }
      expect(game.canDrop(0), isFalse);
      expect(game.drop(0, 0), isEmpty);
      expect(game.canDrop(1), isTrue);
    });

    test('completing a word clears it and scores', () {
      // Accept whatever the first three tray letters spell, so the test does
      // not depend on which letters the seed deals.
      final probe = newGame();
      final word = probe.tray.map((t) => t.letter).join();
      final game = newGame(dictionary: Dictionary([word]));

      game.drop(0, 0);
      game.drop(1, 1);
      final events = game.drop(2, 2);

      expect(events.whereType<WordsCleared>().single.words.single.word, word);
      expect(game.board.isEmpty, isTrue);
      expect(game.score, Scoring.wordScore(word, english));
      expect(game.words, [word]);
      expect(game.longestWord, word);
      expect(game.bestChain, 1);
    });

    test('ends when the board is full', () {
      final game = newGame();
      GameEvent? last;
      for (var col = 0; col < 6; col++) {
        for (var i = 0; i < 8; i++) {
          last = game.drop(0, col).last;
        }
      }
      expect(game.board.isFull, isTrue);
      expect(game.isOver, isTrue);
      expect(last, isA<GameEnded>());
      expect((last! as GameEnded).reason, GameOverReason.boardFull);
      expect(game.canDrop(0), isFalse);
    });

    test('same seed and same moves give the same game', () {
      List<String> play(int seed) {
        final game = newGame(seed: seed);
        for (var i = 0; i < 30; i++) {
          game.drop(i % 3, (i * 5) % 6);
        }
        return game.board.toRows();
      }

      expect(play(7), play(7));
      expect(play(7), isNot(play(8)));
    });
  });

  group('RealtimeGame', () {
    RealtimeGame newGame({Dictionary? dictionary, int seed = 1}) =>
        RealtimeGame(
          language: english,
          dictionary: dictionary ?? noWords,
          seed: seed,
          rules: plainRules,
        );

    test('starts with a piece at the top of the spawn column', () {
      final game = newGame();
      expect(game.piece, isNotNull);
      expect(game.piece!.cell, const Cell(3, 0));
      expect(game.upcoming, hasLength(2));
      expect(game.board.isEmpty, isTrue);
    });

    test('tick moves the piece down one row', () {
      final game = newGame();
      expect(game.tick(), isEmpty);
      expect(game.piece!.row, 1);
    });

    test('the piece lands on the floor and the next one spawns', () {
      final game = newGame();
      final first = game.piece!.tile;
      final second = game.upcoming.first;

      for (var i = 0; i < 7; i++) {
        expect(game.tick(), isEmpty);
      }
      final events = game.tick();

      expect(events.single, isA<TilePlaced>());
      expect(game.board.at(3, 7), first);
      expect(game.piece!.tile, second);
      expect(game.piece!.cell, const Cell(3, 0));
      expect(game.upcoming, hasLength(2));
    });

    test('move steers the piece and stops at walls', () {
      final game = newGame();
      expect(game.move(-1), isTrue);
      expect(game.piece!.col, 2);
      expect(game.moveTowards(0), isTrue);
      expect(game.piece!.col, 0);
      expect(game.move(-1), isFalse);
      expect(game.moveTowards(5), isTrue);
      expect(game.piece!.col, 5);
      expect(game.move(1), isFalse);
    });

    test('tiles block sideways movement', () {
      final game = newGame();
      // Build a tower of 7 in column 2.
      for (var i = 0; i < 7; i++) {
        game.move(-1);
        game.hardDrop();
      }
      expect(game.board.columnHeight(2), 7);
      // Fall to row 1, beside the tower's top tile.
      game.tick();
      expect(game.piece!.cell, const Cell(3, 1));
      expect(game.move(-1), isFalse);
      expect(game.moveTowards(0), isFalse);
      expect(game.piece!.col, 3);
    });

    test('hardDrop lands the piece at once', () {
      final game = newGame();
      final tile = game.piece!.tile;
      game.moveTowards(0);
      expect(game.landingRow, 7);

      final events = game.hardDrop();

      expect(events.first, isA<TilePlaced>());
      expect(game.board.at(0, 7), tile);
      expect(game.moves, 1);
    });

    test('landing on a word clears it', () {
      final probe = newGame();
      final word = [
        probe.piece!.tile.letter,
        ...probe.upcoming.map((t) => t.letter),
      ].join();
      final game = newGame(dictionary: Dictionary([word]));

      game.moveTowards(0);
      game.hardDrop();
      game.moveTowards(1);
      game.hardDrop();
      game.moveTowards(2);
      final events = game.hardDrop();

      expect(events.whereType<WordsCleared>(), hasLength(1));
      expect(game.board.isEmpty, isTrue);
      expect(game.words, [word]);
    });

    test('ends when the spawn column is full', () {
      final game = newGame();
      List<GameEvent> events = const [];
      for (var i = 0; i < 8; i++) {
        expect(game.isOver, isFalse);
        events = game.hardDrop();
      }
      expect(game.isOver, isTrue);
      expect(game.piece, isNull);
      expect(events.last, isA<GameEnded>());
      expect((events.last as GameEnded).reason, GameOverReason.columnOverflow);
      expect(game.tick(), isEmpty);
      expect(game.hardDrop(), isEmpty);
      expect(game.move(1), isFalse);
    });

    test('falls faster as words are cleared, down to a floor', () {
      final probe = newGame();
      expect(probe.fallIntervalMs, 1000);
      expect(probe.level, 0);

      // A dictionary that accepts any three letters makes every third drop
      // clear a word.
      final everything = Dictionary([
        for (final a in english.alphabet)
          for (final b in english.alphabet)
            for (final c in english.alphabet) '$a$b$c',
      ]);
      final game = newGame(dictionary: everything);
      var previous = game.fallIntervalMs;
      for (var i = 0; i < 300 && !game.isOver; i++) {
        game.moveTowards(i % 3);
        game.hardDrop();
        expect(game.fallIntervalMs, lessThanOrEqualTo(previous));
        previous = game.fallIntervalMs;
      }
      expect(game.words.length, 100);
      expect(game.fallIntervalMs, 320);
    });
  });

  group('TapSelectGame', () {
    TapSelectGame newGame({Dictionary? dictionary, int seed = 1}) =>
        TapSelectGame(
          language: english,
          dictionary: dictionary ?? noWords,
          seed: seed,
          rules: plainRules,
        );

    /// The word spelled by the bottom row's first [length] tiles.
    String bottomWord(TapSelectGame game, int length) => [
      for (var col = 0; col < length; col++) game.board.at(col, 7)!.letter,
    ].join();

    test('starts with the bottom rows filled and rain announced', () {
      final game = newGame();
      expect(game.board.tileCount, 24);
      expect(game.board.isSettled, isTrue);
      expect(game.board.at(0, 3), isNull);
      expect(game.board.at(0, 4), isNotNull);
      expect(game.incoming, hasLength(4));
      expect(game.incoming.map((i) => i.col).toSet(), hasLength(4));
      expect(game.selection, isEmpty);
    });

    test('tapping touching tiles spells a word', () {
      final game = newGame();
      expect(game.tap(const Cell(0, 7)), isTrue);
      expect(game.tap(const Cell(1, 6)), isTrue);
      expect(game.tap(const Cell(2, 7)), isTrue);
      expect(game.selection, const [Cell(0, 7), Cell(1, 6), Cell(2, 7)]);
      expect(
        game.currentWord,
        [
          game.board.at(0, 7)!.letter,
          game.board.at(1, 6)!.letter,
          game.board.at(2, 7)!.letter,
        ].join(),
      );
    });

    test('tapping an empty cell does nothing', () {
      final game = newGame();
      expect(game.tap(const Cell(0, 0)), isFalse);
      expect(game.tap(const Cell(9, 9)), isFalse);
      expect(game.selection, isEmpty);
    });

    test('tapping the last tile takes it back', () {
      final game = newGame();
      game.tap(const Cell(0, 7));
      game.tap(const Cell(1, 7));
      game.tap(const Cell(1, 7));
      expect(game.selection, const [Cell(0, 7)]);
    });

    test('tapping an earlier tile cuts the selection back to it', () {
      final game = newGame();
      game.tap(const Cell(0, 7));
      game.tap(const Cell(1, 7));
      game.tap(const Cell(2, 7));
      game.tap(const Cell(0, 7));
      expect(game.selection, const [Cell(0, 7)]);
    });

    test('tapping a tile that does not touch starts over', () {
      final game = newGame();
      game.tap(const Cell(0, 7));
      game.tap(const Cell(1, 7));
      game.tap(const Cell(4, 5));
      expect(game.selection, const [Cell(4, 5)]);
    });

    test('dragOver extends and backtracks', () {
      final game = newGame();
      expect(game.dragOver(const Cell(0, 7)), isTrue);
      expect(game.dragOver(const Cell(1, 7)), isTrue);
      expect(game.dragOver(const Cell(2, 6)), isTrue);
      // Staying on the same tile, or jumping away, changes nothing.
      expect(game.dragOver(const Cell(2, 6)), isFalse);
      expect(game.dragOver(const Cell(5, 7)), isFalse);
      // Sliding back onto the previous tile takes the last one back.
      expect(game.dragOver(const Cell(1, 7)), isTrue);
      expect(game.selection, const [Cell(0, 7), Cell(1, 7)]);
    });

    test('a valid word clears, scores and lets the rain in', () {
      final probe = newGame();
      final word = bottomWord(probe, 3);
      final game = newGame(dictionary: Dictionary([word]));
      final incoming = game.incoming;

      for (var col = 0; col < 3; col++) {
        game.tap(Cell(col, 7));
      }
      expect(game.isCurrentWordValid, isTrue);
      expect(game.currentWordScore, Scoring.wordScore(word, english));
      final events = game.submit();

      final cleared = events.whereType<WordsCleared>().single;
      expect(cleared.words.single.word, word);
      expect(cleared.words.single.axis, WordAxis.path);
      expect(events.whereType<TilesFell>(), hasLength(1));
      final rained = events.whereType<TilesRained>().single;
      expect(rained.tiles.map((t) => t.tile), incoming.map((i) => i.tile));

      expect(game.score, Scoring.wordScore(word, english));
      expect(game.words, [word]);
      expect(game.selection, isEmpty);
      // 24 tiles - 3 cleared + 4 rained.
      expect(game.board.tileCount, 25);
      expect(game.board.isSettled, isTrue);
      expect(game.incoming, hasLength(4));
      expect(
        game.incoming.map((i) => i.tile.id),
        isNot(incoming.map((i) => i.tile.id)),
      );
      expect(game.moves, 1);
    });

    test('an invalid word is rejected and nothing else happens', () {
      final game = newGame();
      final before = game.board.toRows();
      for (var col = 0; col < 3; col++) {
        game.tap(Cell(col, 7));
      }
      expect(game.isCurrentWordValid, isFalse);

      final events = game.submit();

      expect(events.single, isA<WordRejected>());
      expect(game.board.toRows(), before);
      expect(game.selection, isEmpty);
      expect(game.score, 0);
      expect(game.moves, 0);
    });

    test('words shorter than the minimum are rejected', () {
      final probe = newGame();
      final word = bottomWord(probe, 2);
      final game = newGame(dictionary: Dictionary([word]));
      game.tap(const Cell(0, 7));
      game.tap(const Cell(1, 7));
      expect(game.isCurrentWordValid, isFalse);
      expect(game.submit().single, isA<WordRejected>());
    });

    test('submitting nothing does nothing', () {
      expect(newGame().submit(), isEmpty);
    });

    test('pass lets the rain in without scoring', () {
      final game = newGame();
      final events = game.pass();
      expect(events.single, isA<TilesRained>());
      expect(game.board.tileCount, 28);
      expect(game.score, 0);
      expect(game.moves, 1);
    });

    test('ends when a letter falls into a full column', () {
      final game = newGame();
      List<GameEvent> events = const [];
      for (var i = 0; i < 100 && !game.isOver; i++) {
        events = game.pass();
      }
      expect(game.isOver, isTrue);
      expect(events.last, isA<GameEnded>());
      expect((events.last as GameEnded).reason, GameOverReason.columnOverflow);
      expect(game.pass(), isEmpty);
      expect(game.tap(const Cell(0, 7)), isFalse);
      expect(game.submit(), isEmpty);
    });
  });
}
