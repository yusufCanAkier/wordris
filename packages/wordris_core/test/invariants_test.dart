import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

/// Property-style tests: play many seeded random games and check what must
/// hold after every move, whatever the letters were.
void main() {
  // Small on purpose: common short words make clears and chains frequent.
  final dictionary = Dictionary.normalized([
    'ate', 'eat', 'tea', 'tan', 'ant', 'net', 'ten', 'one', 'ion', 'tin', //
    'sit', 'its', 'sea', 'ear', 'era', 'are', 'art', 'rat', 'tar', 'oat', //
    'toe', 'not', 'ton', 'sun', 'run', 'sin', 'air', 'lie', 'oil', 'nil', //
    'rain', 'tone', 'note', 'nose', 'rose', 'east', 'seat', 'tear', 'rate', //
    'line', 'lion', 'iron', 'tile', 'late', 'tale', 'neat', 'earn', 'near',
  ], Language.english);
  final language = Language.english;

  void checkBoard(GameSession game, {required bool autoClears}) {
    final board = game.board;
    expect(board.isSettled, isTrue, reason: 'floating tile\n$board');
    final ids = [
      for (final cell in board.occupiedCells) board.tileAt(cell)!.id,
    ];
    expect(ids.toSet(), hasLength(ids.length), reason: 'duplicate tile id');
    if (autoClears) {
      expect(
        game.finder.findClearable(board),
        isEmpty,
        reason: 'word left on the board\n$board',
      );
    }
  }

  void checkEvents(List<GameEvent> events, int scoreBefore, GameSession game) {
    var gained = 0;
    var expectedChain = 1;
    for (final event in events) {
      if (event is WordsCleared) {
        expect(event.chain, expectedChain++);
        expect(event.words, isNotEmpty);
        final cells = {for (final word in event.words) ...word.cells};
        expect(event.removed, hasLength(cells.length));
        for (final word in event.words) {
          expect(dictionary.contains(word.word), isTrue);
          expect(
            word.score,
            Scoring.wordScore(word.word, language, chain: event.chain),
          );
        }
        gained += event.score;
      }
    }
    expect(game.score - scoreBefore, gained);
  }

  /// A path of three touching tiles that spells a dictionary word, if any.
  List<Cell>? findWordPath(TapSelectGame game) {
    final board = game.board;
    final cells = board.occupiedCells.toList();
    for (final a in cells) {
      for (final b in cells.where(a.isAdjacentTo)) {
        for (final c in cells.where(b.isAdjacentTo)) {
          if (c == a) continue;
          final word = [a, b, c].map((x) => board.tileAt(x)!.letter).join();
          if (dictionary.contains(word)) return [a, b, c];
        }
      }
    }
    return null;
  }

  test('turn-based: invariants hold over random games', () {
    var clears = 0;
    var chains = 0;
    for (var seed = 0; seed < 60; seed++) {
      final game = TurnBasedGame(
        language: language,
        dictionary: dictionary,
        seed: seed,
      );
      final choices = SeededRng(seed + 1000);
      var guard = 0;
      while (!game.isOver && guard++ < 2000) {
        final col = choices.nextInt(game.board.width);
        if (!game.canDrop(col)) continue;
        final before = game.score;
        final tilesBefore = game.board.tileCount;
        final events = game.drop(choices.nextInt(3), col);
        checkEvents(events, before, game);
        checkBoard(game, autoClears: true);
        final removed = events.whereType<WordsCleared>().fold(
          0,
          (sum, e) => sum + e.removed.length,
        );
        expect(game.board.tileCount, tilesBefore + 1 - removed);
        expect(game.tray, hasLength(3));
      }
      expect(game.isOver, isTrue, reason: 'seed $seed never ended');
      clears += game.words.length;
      if (game.bestChain > 1) chains++;
    }
    // The property checks above are vacuous if nothing ever clears.
    expect(clears, greaterThan(100));
    expect(chains, greaterThan(0));
  });

  test('real-time: invariants hold over random games', () {
    var clears = 0;
    for (var seed = 0; seed < 60; seed++) {
      final game = RealtimeGame(
        language: language,
        dictionary: dictionary,
        seed: seed,
      );
      final choices = SeededRng(seed + 2000);
      var guard = 0;
      while (!game.isOver && guard++ < 20000) {
        final before = game.score;
        final List<GameEvent> events;
        switch (choices.nextInt(10)) {
          case 0:
            game.move(-1);
            events = const [];
          case 1:
            game.move(1);
            events = const [];
          case 2 || 3:
            game.moveTowards(choices.nextInt(game.board.width));
            events = game.hardDrop();
          case 4 || 5 || 6:
            // Keep the stack level so games last long enough to see chains.
            var lowest = 0;
            for (var col = 1; col < game.board.width; col++) {
              if (game.board.columnHeight(col) <
                  game.board.columnHeight(lowest)) {
                lowest = col;
              }
            }
            game.moveTowards(lowest);
            events = game.hardDrop();
          default:
            events = game.tick();
        }
        checkEvents(events, before, game);
        checkBoard(game, autoClears: true);
        final piece = game.piece;
        if (piece != null) {
          expect(game.board.isEmptyAt(piece.cell), isTrue);
        }
        expect(game.upcoming, hasLength(2));
      }
      expect(game.isOver, isTrue, reason: 'seed $seed never ended');
      clears += game.words.length;
    }
    expect(clears, greaterThan(50));
  });

  test('tap-select: invariants hold over random games', () {
    var clears = 0;
    for (var seed = 0; seed < 60; seed++) {
      final game = TapSelectGame(
        language: language,
        dictionary: dictionary,
        seed: seed,
      );
      final choices = SeededRng(seed + 3000);
      var guard = 0;
      while (!game.isOver && guard++ < 3000) {
        final before = game.score;
        final List<GameEvent> events;
        final roll = choices.nextInt(20);
        if (roll == 0) {
          events = game.pass();
        } else if (roll < 4 && game.selection.isNotEmpty) {
          events = game.submit();
        } else if (roll < 10) {
          // Play like someone who sees a word: spell it and submit it.
          final path = findWordPath(game);
          if (path == null) {
            events = game.pass();
          } else {
            game.clearSelection();
            path.forEach(game.tap);
            expect(game.isCurrentWordValid, isTrue);
            events = game.submit();
            expect(events.first, isA<WordsCleared>());
          }
        } else {
          final cell = Cell(
            choices.nextInt(game.board.width),
            choices.nextInt(game.board.height),
          );
          if (roll.isEven) {
            game.tap(cell);
          } else {
            game.dragOver(cell);
          }
          events = const [];
        }
        checkEvents(events, before, game);
        checkBoard(game, autoClears: false);

        final selection = game.selection;
        expect(selection.toSet(), hasLength(selection.length));
        for (var i = 0; i < selection.length; i++) {
          expect(game.board.isEmptyAt(selection[i]), isFalse);
          if (i > 0) {
            expect(selection[i].isAdjacentTo(selection[i - 1]), isTrue);
          }
        }
      }
      expect(game.isOver, isTrue, reason: 'seed $seed never ended');
      clears += game.words.length;
    }
    expect(clears, greaterThan(100));
  });
}
