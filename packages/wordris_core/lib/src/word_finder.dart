import 'board.dart';
import 'cell.dart';
import 'dictionary.dart';

enum WordAxis {
  /// Read left to right along a row.
  horizontal,

  /// Read top to bottom along a column.
  vertical,

  /// Spelled by the player along a path of touching tiles.
  path,
}

/// A dictionary word found on the board.
class WordMatch {
  const WordMatch(this.word, this.cells, this.axis);

  final String word;
  final List<Cell> cells;
  final WordAxis axis;

  int get length => cells.length;

  @override
  String toString() => '$word@${cells.first}${axis.name[0]}';
}

/// Finds words written along rows (left to right) and columns (top to
/// bottom).
class WordFinder {
  const WordFinder(this.dictionary, {this.minLength = 3});

  final Dictionary dictionary;
  final int minLength;

  /// Every dictionary word on the board, overlaps included.
  List<WordMatch> findAll(Board board) {
    final matches = <WordMatch>[];
    for (var row = 0; row < board.height; row++) {
      _scanLine(
        board,
        [for (var col = 0; col < board.width; col++) Cell(col, row)],
        WordAxis.horizontal,
        matches,
      );
    }
    for (var col = 0; col < board.width; col++) {
      _scanLine(
        board,
        [for (var row = 0; row < board.height; row++) Cell(col, row)],
        WordAxis.vertical,
        matches,
      );
    }
    return matches;
  }

  /// Every dictionary word that uses [cell].
  List<WordMatch> findThrough(Board board, Cell cell) {
    final matches = <WordMatch>[];
    _scanLine(
      board,
      [for (var col = 0; col < board.width; col++) Cell(col, cell.row)],
      WordAxis.horizontal,
      matches,
    );
    _scanLine(
      board,
      [for (var row = 0; row < board.height; row++) Cell(cell.col, row)],
      WordAxis.vertical,
      matches,
    );
    return [
      for (final match in matches)
        if (match.cells.contains(cell)) match,
    ];
  }

  /// The words that clear together in one step.
  ///
  /// Longest words win. Two words on the same line may not overlap, so `CAT`
  /// inside `CATS` does not count separately. A horizontal and a vertical
  /// word may share a tile; both clear.
  List<WordMatch> findClearable(Board board) {
    final candidates = findAll(board)..sort(_byPriority);
    final taken = {WordAxis.horizontal: <Cell>{}, WordAxis.vertical: <Cell>{}};
    final selected = <WordMatch>[];
    for (final match in candidates) {
      final axisCells = taken[match.axis]!;
      if (match.cells.any(axisCells.contains)) continue;
      axisCells.addAll(match.cells);
      selected.add(match);
    }
    return selected;
  }

  void _scanLine(
    Board board,
    List<Cell> line,
    WordAxis axis,
    List<WordMatch> out,
  ) {
    var start = 0;
    while (start < line.length) {
      if (board.isEmptyAt(line[start])) {
        start++;
        continue;
      }
      var end = start;
      while (end < line.length && !board.isEmptyAt(line[end])) {
        end++;
      }
      _scanRun(board, line.sublist(start, end), axis, out);
      start = end;
    }
  }

  void _scanRun(
    Board board,
    List<Cell> run,
    WordAxis axis,
    List<WordMatch> out,
  ) {
    if (run.length < minLength) return;
    final letters = [for (final cell in run) board.tileAt(cell)!.letter];
    for (var from = 0; from + minLength <= run.length; from++) {
      final buffer = StringBuffer(
        letters.sublist(from, from + minLength - 1).join(),
      );
      for (var to = from + minLength; to <= run.length; to++) {
        buffer.write(letters[to - 1]);
        final word = buffer.toString();
        if (dictionary.contains(word)) {
          out.add(WordMatch(word, run.sublist(from, to), axis));
        }
      }
    }
  }

  static int _byPriority(WordMatch a, WordMatch b) {
    final byLength = b.length.compareTo(a.length);
    if (byLength != 0) return byLength;
    final byAxis = a.axis.index.compareTo(b.axis.index);
    if (byAxis != 0) return byAxis;
    final byRow = a.cells.first.row.compareTo(b.cells.first.row);
    if (byRow != 0) return byRow;
    return a.cells.first.col.compareTo(b.cells.first.col);
  }
}
