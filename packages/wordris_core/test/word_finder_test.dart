import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

void main() {
  final dictionary = Dictionary([
    'CAT', 'CATS', 'ATS', 'TAR', 'ART', 'CAR', 'RAT', 'OAT', 'COT', 'STAR', //
    'TO', 'KEDİ', 'EDİ',
  ]);
  final finder = WordFinder(dictionary);

  List<String> words(List<WordMatch> matches) =>
      matches.map((m) => m.word).toList()..sort();

  group('findAll', () {
    test('finds a horizontal word read left to right', () {
      final board = Board.fromRows(['....', 'CAT.']);
      final matches = finder.findAll(board);
      expect(words(matches), ['CAT']);
      expect(matches.single.axis, WordAxis.horizontal);
      expect(matches.single.cells, const [Cell(0, 1), Cell(1, 1), Cell(2, 1)]);
    });

    test('does not read right to left or bottom to top', () {
      expect(finder.findAll(Board.fromRows(['TAC.'])), isEmpty);
      expect(finder.findAll(Board.fromRows(['T', 'A', 'C'])), isEmpty);
    });

    test('finds a vertical word read top to bottom', () {
      final board = Board.fromRows(['C.', 'A.', 'T.']);
      final matches = finder.findAll(board);
      expect(words(matches), ['CAT']);
      expect(matches.single.axis, WordAxis.vertical);
    });

    test('finds words inside a longer run of letters', () {
      final board = Board.fromRows(['XCATSX']);
      expect(words(finder.findAll(board)), ['ATS', 'CAT', 'CATS']);
    });

    test('a gap splits a run', () {
      expect(finder.findAll(Board.fromRows(['CA.T'])), isEmpty);
    });

    test('ignores words shorter than minLength', () {
      expect(finder.findAll(Board.fromRows(['TO..'])), isEmpty);
      final lenient = WordFinder(dictionary, minLength: 2);
      expect(words(lenient.findAll(Board.fromRows(['TO..']))), ['TO']);
    });

    test('handles Turkish letters', () {
      expect(words(finder.findAll(Board.fromRows(['KEDİ']))), ['EDİ', 'KEDİ']);
    });
  });

  group('findThrough', () {
    test('returns only words that use the cell', () {
      final board = Board.fromRows(['CAT.RAT']);
      expect(words(finder.findThrough(board, const Cell(0, 0))), ['CAT']);
      expect(words(finder.findThrough(board, const Cell(5, 0))), ['RAT']);
      expect(finder.findThrough(board, const Cell(3, 0)), isEmpty);
    });
  });

  group('findClearable', () {
    test('prefers the longest word on a line', () {
      final board = Board.fromRows(['CATS..']);
      expect(words(finder.findClearable(board)), ['CATS']);
    });

    test('keeps two words on one line when they do not overlap', () {
      final board = Board.fromRows(['CATXRAT']);
      expect(words(finder.findClearable(board)), ['CAT', 'RAT']);
    });

    test('clears a horizontal and a vertical word that cross', () {
      final board = Board.fromRows(['C..', 'ART', 'T..']);
      final matches = finder.findClearable(board);
      expect(words(matches), ['ART', 'CAT']);
      final shared = matches[0].cells.toSet().intersection(
        matches[1].cells.toSet(),
      );
      expect(shared, {const Cell(0, 1)});
    });

    test('is empty when there is nothing to clear', () {
      expect(finder.findClearable(Board.fromRows(['XYZ', 'QQQ'])), isEmpty);
    });
  });
}
