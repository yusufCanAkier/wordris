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
    this.wilds = 0,
  });

  final String word;
  final List<Cell> cells;
  final WordAxis axis;
  final int score;

  /// How many of the word's letters were wild letters.
  final int wilds;

  bool get usesWild => wilds > 0;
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

/// What a word clearing next to an obstacle did to it.
class ObstacleHit {
  const ObstacleHit(this.cell, this.before, this.after);

  final Cell cell;
  final Tile before;

  /// The tile left in [cell]; null when the obstacle was destroyed.
  final Tile? after;

  /// True when the hit removed the obstacle for good: a stone destroyed or
  /// the last layer of ice broken.
  bool get cleared => after == null || !after!.isObstacle;
}

/// Obstacles damaged by the words of the chain step just before. Happens at
/// the same moment as the clear, before anything falls.
class ObstaclesHit extends GameEvent {
  const ObstaclesHit(this.hits);

  final List<ObstacleHit> hits;
}

/// Tiles taken off the board without a word: the room a "continue" makes,
/// or the top row of a level that cannot be lost.
class TilesRemoved extends GameEvent {
  const TilesRemoved(this.removed);

  final Map<Cell, Tile> removed;
}

/// The tray was dealt afresh (after a "continue").
class TrayDealt extends GameEvent {
  const TrayDealt(this.tiles);

  final List<Tile> tiles;
}

/// The free letters changed places among themselves (the Mixer). Nothing
/// clears and nothing falls.
class TilesMixed extends GameEvent {
  const TilesMixed(this.moves);

  final List<TileMove> moves;
}

/// A letter in the player's hand (the tray, or the letters about to fall)
/// was exchanged for another.
class HandLetterSwapped extends GameEvent {
  const HandLetterSwapped(this.before, this.after);

  final Tile before;
  final Tile after;
}

/// Bonus round: no word is left on the board, and a mix could still bring
/// some. The round waits for the player to mix or to end it.
class WordsRanOut extends GameEvent {
  const WordsRanOut();
}

/// The eraser took [tile] off the board. What falls and clears because of
/// it follows.
class TileErased extends GameEvent {
  const TileErased(this.cell, this.tile);

  final Cell cell;
  final Tile tile;
}

/// A wild letter was put in the tray as an extra letter, at [slot].
class WildOffered extends GameEvent {
  const WildOffered(this.tile, this.slot);

  final Tile tile;
  final int slot;
}

/// The wild letter on offer was taken back unused.
class WildWithdrawn extends GameEvent {
  const WildWithdrawn(this.tile);

  final Tile tile;
}

/// The falling letter was exchanged for a wild letter.
class PieceTurnedWild extends GameEvent {
  const PieceTurnedWild(this.before, this.after);

  final Tile before;
  final Tile after;
}

/// Every goal of the level has been met; the level is won.
class GoalsCompleted extends GameEvent {
  const GoalsCompleted();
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

  /// Bonus round: no word is left on the board.
  noWordsLeft,

  /// Bonus round: the player chose to stop.
  stopped,

  /// Duel: both sides have had all their turns.
  turnsDone,
}

class GameEnded extends GameEvent {
  const GameEnded(this.reason);

  final GameOverReason reason;
}
