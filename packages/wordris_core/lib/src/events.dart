import 'board.dart';
import 'cell.dart';
import 'tile.dart';
import 'word_finder.dart';

/// What happened during a move, in order. The rules update the board
/// immediately; the presentation layer replays these to animate the change.
sealed class GameEvent {
  const GameEvent();
}

/// A tile entered the board and came to rest in [cell].
class TilePlaced extends GameEvent {
  const TilePlaced(this.tile, this.cell);

  final Tile tile;
  final Cell cell;
}

/// One cleared word and the tiles it removed.
class ClearedWord {
  const ClearedWord({
    required this.word,
    required this.cells,
    required this.axis,
    required this.score,
  });

  final String word;
  final List<Cell> cells;
  final WordAxis axis;
  final int score;
}

/// One step of a chain reaction: all words that cleared together.
class WordsCleared extends GameEvent {
  const WordsCleared({
    required this.chain,
    required this.words,
    required this.removed,
  });

  /// 1 for the words formed by the move itself, 2 for the words formed after
  /// the first fall, and so on.
  final int chain;
  final List<ClearedWord> words;

  /// Every tile that left the board in this step, in the order of the cells
  /// of [words]; a tile shared by two words appears once, at its first cell.
  final List<Tile> removed;

  /// [removed], keyed by the cell each tile was in.
  Map<Cell, Tile> get removedByCell {
    final cells = <Cell>{for (final word in words) ...word.cells};
    var index = 0;
    return {for (final cell in cells) cell: removed[index++]};
  }

  int get score => words.fold(0, (sum, word) => sum + word.score);
}

/// Tiles dropped after the tiles below them were cleared.
class TilesFell extends GameEvent {
  const TilesFell(this.moves);

  final List<TileMove> moves;
}

/// New tiles fell in from above (tap-select mode).
class TilesRained extends GameEvent {
  const TilesRained(this.tiles);

  final List<TilePlaced> tiles;
}

/// The player submitted something that is not a word.
class WordRejected extends GameEvent {
  const WordRejected(this.word);

  final String word;
}

enum GameOverReason {
  /// No empty cell is left.
  boardFull,

  /// A new tile had nowhere to go in its column.
  columnOverflow,
}

class GameEnded extends GameEvent {
  const GameEnded(this.reason);

  final GameOverReason reason;
}
