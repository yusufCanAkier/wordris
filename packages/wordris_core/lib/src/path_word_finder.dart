import 'board.dart';
import 'cell.dart';
import 'dictionary.dart';

/// Finds words that can be spelled along a path of touching tiles
/// (diagonals count, no tile twice): the words a tap-select player can make.
///
/// It looks for the words of the play layer that the game may show: what a
/// hint, a mix or a bot works with. With [everyAccepted] it looks for every
/// word that would be accepted instead, the wide layer and hidden words
/// included; that answers whether anything is left to spell and must not
/// be shown.
class PathWordFinder {
  const PathWordFinder(
    this.dictionary, {
    this.minLength = 3,
    this.everyAccepted = false,
  });

  final Dictionary dictionary;
  final int minLength;
  final bool everyAccepted;

  bool hasWord(Board board) => findWords(board, limit: 1).isNotEmpty;

  /// The different words on [board], stopping once [limit] have been found.
  /// Each word comes with one path that spells it.
  Map<String, List<Cell>> findWords(Board board, {int limit = 1 << 20}) {
    final found = <String, List<Cell>>{};
    final path = <Cell>[];
    final visited = <Cell>{};
    final isWord = everyAccepted ? dictionary.accepts : dictionary.contains;
    final isStart = everyAccepted
        ? dictionary.isAcceptedStart
        : dictionary.isWordStart;

    void extend(Cell cell, String letters) {
      if (found.length >= limit) return;
      path.add(cell);
      visited.add(cell);
      if (path.length >= minLength && isWord(letters)) {
        found.putIfAbsent(letters, () => List.of(path));
      }
      if (isStart(letters)) {
        for (var dRow = -1; dRow <= 1; dRow++) {
          for (var dCol = -1; dCol <= 1; dCol++) {
            if (dRow == 0 && dCol == 0) continue;
            final next = Cell(cell.col + dCol, cell.row + dRow);
            if (!board.contains(next) || visited.contains(next)) continue;
            final tile = board.tileAt(next);
            if (tile == null) continue;
            extend(next, letters + tile.letter);
          }
        }
      }
      visited.remove(cell);
      path.removeLast();
    }

    for (final cell in board.occupiedCells.toList()) {
      if (found.length >= limit) break;
      extend(cell, board.tileAt(cell)!.letter);
    }
    return found;
  }
}
