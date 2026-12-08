import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

void main() {
  final english = Language.english;
  final turkish = Language.turkish;

  group('Scoring', () {
    test('length multipliers follow the design table', () {
      expect(Scoring.lengthMultiplier(3), 1);
      expect(Scoring.lengthMultiplier(4), 1.5);
      expect(Scoring.lengthMultiplier(5), 2);
      expect(Scoring.lengthMultiplier(6), 3);
      expect(Scoring.lengthMultiplier(7), 5);
      expect(Scoring.lengthMultiplier(8), 5);
    });

    test('word score is letter values x length multiplier', () {
      // C3 + A1 + T1 = 5, x1.
      expect(Scoring.wordScore('CAT', english), 5);
      // 5 + S1 = 6, x1.5.
      expect(Scoring.wordScore('CATS', english), 9);
      // Q10 + U1 + I1 + Z10 = 22, x1.5.
      expect(Scoring.wordScore('QUIZ', english), 33);
    });

    test('chain multiplies the word score', () {
      expect(Scoring.wordScore('CAT', english, chain: 3), 15);
    });

    test('Turkish letters use Turkish values', () {
      // K1 + E1 + D3 + İ1 = 6, x1.5.
      expect(Scoring.wordScore('KEDİ', turkish), 9);
      // D3 + A1 + Ğ8 = 12.
      expect(Scoring.wordScore('DAĞ', turkish), 12);
    });
  });

  group('resolveBoard', () {
    final finder = WordFinder(Dictionary(['CAT', 'DOG', 'SUN', 'ART']));

    test('removedByCell maps every cleared cell to its tile', () {
      // CAT along the top row and ART down the middle column share the A.
      final board = Board.fromRows(['CAT', '.R.', '.T.']);
      final before = {
        for (final cell in board.occupiedCells) cell: board.tileAt(cell)!,
      };
      final cleared = resolveBoard(
        board,
        finder,
        english,
      ).events.whereType<WordsCleared>().single;

      expect(cleared.words.map((w) => w.word), unorderedEquals(['CAT', 'ART']));
      expect(cleared.removed, hasLength(5));
      expect(cleared.removedByCell, before);
    });

    test('does nothing on a board without words', () {
      final board = Board.fromRows(['...', 'XYZ']);
      final result = resolveBoard(board, finder, english);
      expect(result.events, isEmpty);
      expect(result.score, 0);
      expect(result.chains, 0);
      expect(board.toRows(), ['...', 'XYZ']);
    });

    test('clears a word and reports the removed tiles', () {
      final board = Board.fromRows(['....', 'CATX']);
      final result = resolveBoard(board, finder, english);

      expect(board.toRows(), ['....', '...X']);
      expect(result.chains, 1);
      expect(result.words, ['CAT']);
      expect(result.score, 5);
      final cleared = result.events.single as WordsCleared;
      expect(cleared.chain, 1);
      expect(cleared.removed.map((t) => t.letter).join(), 'CAT');
    });

    test('tiles above a cleared word fall', () {
      final board = Board.fromRows(['.Q..', 'CATX']);
      final result = resolveBoard(board, finder, english);

      expect(board.toRows(), ['....', '.Q.X']);
      expect(result.events, hasLength(2));
      final fell = result.events[1] as TilesFell;
      expect(fell.moves.single.tile.letter, 'Q');
      expect(fell.moves.single.to, const Cell(1, 1));
    });

    test('a fall that forms a new word continues the chain', () {
      // Clearing the vertical CAT drops D next to O and G, forming DOG.
      final board = Board.fromRows(['D..', 'C..', 'A..', 'TOG']);
      expect(finder.findAll(board).map((m) => m.word), ['CAT']);

      final result = resolveBoard(board, finder, english);

      expect(result.words, ['CAT', 'DOG']);
      expect(result.chains, 2);
      // CAT = 5 at chain 1; DOG = (2 + 1 + 2) x chain 2 = 10.
      expect(result.score, 15);
      expect(board.isEmpty, isTrue);

      final steps = result.events.whereType<WordsCleared>().toList();
      expect(steps.map((s) => s.chain), [1, 2]);
      expect(steps[1].score, 10);
      expect(result.events[1], isA<TilesFell>());
    });

    test('crossing words clear together and share a tile once', () {
      final board = Board.fromRows(['C..', 'ART', 'T..']);
      final result = resolveBoard(board, finder, english);

      expect(result.chains, 1);
      expect(result.words.toSet(), {'CAT', 'ART'});
      final step = result.events.first as WordsCleared;
      expect(step.removed, hasLength(5));
      expect(board.isEmpty, isTrue);
    });

    test('leaves a settled board with nothing left to clear', () {
      final board = Board.fromRows(['S.A.', 'U.R.', 'NCAT', 'DOGT']);
      resolveBoard(board, finder, english);
      expect(board.isSettled, isTrue);
      expect(finder.findClearable(board), isEmpty);
    });
  });
}
