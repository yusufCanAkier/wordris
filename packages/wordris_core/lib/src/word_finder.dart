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
/// bottom). Empty cells and tiles that cannot be read (stones, ice) end a
/// run of letters.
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
    if (!_readable(board, cell)) return matches;
    _scanThrough(board, cell, 1, 0, WordAxis.horizontal, matches);
    _scanThrough(board, cell, 0, 1, WordAxis.vertical, matches);
    return matches;
  }

  /// Adds the words through [cell] along the line with step
  /// ([dCol], [dRow]).
  void _scanThrough(
    Board board,
    Cell cell,
    int dCol,
    int dRow,
    WordAxis axis,
    List<WordMatch> out,
  ) {
    var before = 0;
    while (board.letterAt(
          cell.col - (before + 1) * dCol,
          cell.row - (before + 1) * dRow,
        ) !=
        null) {
      before++;
    }
    var after = 0;
    while (board.letterAt(
          cell.col + (after + 1) * dCol,
          cell.row + (after + 1) * dRow,
        ) !=
        null) {
      after++;
    }
    final length = before + 1 + after;
    if (length < minLength) return;
    final startCol = cell.col - before * dCol;
    final startRow = cell.row - before * dRow;
    final text = StringBuffer();
    for (var i = 0; i < length; i++) {
      text.write(board.letterAt(startCol + i * dCol, startRow + i * dRow));
    }
    final letters = text.toString();
    for (var from = 0; from <= before; from++) {
      final firstEnd = from + minLength > before + 1
          ? from + minLength
          : before + 1;
      for (var to = firstEnd; to <= length; to++) {
        final word = letters.substring(from, to);
        if (dictionary.contains(word)) {
          out.add(
            WordMatch(word, [
              for (var i = from; i < to; i++)
                Cell(startCol + i * dCol, startRow + i * dRow),
            ], axis),
          );
        }
      }
    }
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
      if (!_readable(board, line[start])) {
        start++;
        continue;
      }
      var end = start;
      while (end < line.length && _readable(board, line[end])) {
        end++;
      }
      _scanRun(board, line.sublist(start, end), axis, out);
      start = end;
    }
  }

  static bool _readable(Board board, Cell cell) =>
      board.tileAt(cell)?.isReadable ?? false;

  void _scanRun(
    Board board,
    List<Cell> run,
    WordAxis axis,
    List<WordMatch> out,
  ) {
    if (run.length < minLength) return;
    // Every letter is one UTF-16 unit, so substrings line up with cells.
    final letters = [for (final cell in run) board.tileAt(cell)!.letter].join();
    for (var from = 0; from + minLength <= run.length; from++) {
      for (var to = from + minLength; to <= run.length; to++) {
        final word = letters.substring(from, to);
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
