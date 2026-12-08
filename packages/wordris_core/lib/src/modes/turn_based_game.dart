import '../cell.dart';
import '../events.dart';
import '../tile.dart';
import 'game_session.dart';

/// Mechanic "sıra tabanlı": a tray offers a few letters; the player picks one
/// and drops it into a column. Words clear on their own, tiles above fall,
/// and new words formed by the fall continue the chain. No timer.
class TurnBasedGame extends GameSession {
  TurnBasedGame({
    required super.language,
    required super.dictionary,
    required super.seed,
    super.rules,
  }) {
    for (var i = 0; i < rules.traySize; i++) {
      _tray.add(_dealTile());
    }
  }

  final List<Tile> _tray = [];

  /// The letters on offer. A used slot is refilled in place.
  List<Tile> get tray => List.unmodifiable(_tray);

  bool canDrop(int col) =>
      !isOver && col >= 0 && col < board.width && board.landingRow(col) != null;

  /// Drops tray letter [trayIndex] into [col]. Returns what happened, or an
  /// empty list when the move is not allowed.
  List<GameEvent> drop(int trayIndex, int col) {
    if (trayIndex < 0 || trayIndex >= _tray.length || !canDrop(col)) {
      return const [];
    }
    final tile = _tray[trayIndex];
    final cell = Cell(col, board.landingRow(col)!);
    board.setTile(cell, tile);
    countMove();

    final events = <GameEvent>[TilePlaced(tile, cell), ...settle()];
    _tray[trayIndex] = _dealTile();
    if (board.isFull) events.add(end(GameOverReason.boardFull));
    return events;
  }

  Tile _dealTile() => newTile(
    generator.nextFor(board, finder, assistChance: rules.assistChance),
  );
}
