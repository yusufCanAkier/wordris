import 'dart:math' as math;

import '../cell.dart';
import '../events.dart';
import '../tile.dart';
import 'game_session.dart';

/// The letter currently falling.
class FallingPiece {
  FallingPiece(this.tile, this.col, this.row);

  final Tile tile;
  int col;
  int row;

  Cell get cell => Cell(col, row);
}

/// The endless mode: one letter at a time falls from the top; the
/// player steers it sideways and may drop it at once. When it lands, words
/// clear on their own and chains continue. The fall speeds up as words are
/// cleared.
///
/// Time is not kept here: the caller invokes [tick] every [fallIntervalMs].
class RealtimeGame extends GameSession {
  RealtimeGame({
    required super.language,
    required super.dictionary,
    required super.seed,
    super.rules,
  }) {
    for (var i = 0; i < rules.previewCount; i++) {
      _upcoming.add(_dealTile());
    }
    _spawn();
  }

  final List<Tile> _upcoming = [];
  FallingPiece? _piece;

  /// Null only once the game is over.
  FallingPiece? get piece => _piece;

  /// Letters that will fall next, soonest first.
  List<Tile> get upcoming => List.unmodifiable(_upcoming);

  int get spawnCol => board.width ~/ 2;

  /// Speed level, starting at 0.
  int get level => words.length ~/ rules.wordsPerLevel;

  /// Milliseconds the piece takes to fall one row.
  int get fallIntervalMs =>
      math.max(rules.minFallMs, rules.startFallMs - level * rules.fallStepMs);

  /// Moves the piece one column left (-1) or right (+1). Returns false when a
  /// wall or a tile is in the way.
  bool move(int direction) {
    final piece = _piece;
    if (piece == null || isOver) return false;
    final target = Cell(piece.col + direction.sign, piece.row);
    if (!board.contains(target) || !board.isEmptyAt(target)) return false;
    piece.col = target.col;
    return true;
  }

  /// Moves the piece towards [col] as far as it can get. Returns true if it
  /// moved at all.
  bool moveTowards(int col) {
    final piece = _piece;
    if (piece == null) return false;
    var moved = false;
    while (piece.col != col && move(col - piece.col)) {
      moved = true;
    }
    return moved;
  }

  /// The row the piece would land in if dropped now.
  int? get landingRow {
    final piece = _piece;
    if (piece == null) return null;
    return board.landingRowFrom(piece.col, piece.row);
  }

  /// Advances time by one step: the piece falls one row, or lands if it
  /// cannot. Returns events only when it lands.
  List<GameEvent> tick() {
    final piece = _piece;
    if (piece == null || isOver) return const [];
    final below = Cell(piece.col, piece.row + 1);
    if (board.contains(below) && board.isEmptyAt(below)) {
      piece.row++;
      return const [];
    }
    return _land(piece);
  }

  /// Drops the piece straight down and lands it.
  List<GameEvent> hardDrop() {
    final piece = _piece;
    if (piece == null || isOver) return const [];
    piece.row = board.landingRowFrom(piece.col, piece.row)!;
    return _land(piece);
  }

  List<GameEvent> _land(FallingPiece piece) {
    board.setTile(piece.cell, piece.tile);
    _piece = null;
    countMove();
    final events = <GameEvent>[TilePlaced(piece.tile, piece.cell), ...settle()];
    if (!_spawn()) events.add(end(GameOverReason.columnOverflow));
    return events;
  }

  bool _spawn() {
    final cell = Cell(spawnCol, 0);
    if (!board.isEmptyAt(cell)) return false;
    _piece = FallingPiece(_upcoming.removeAt(0), cell.col, cell.row);
    _upcoming.add(_dealTile());
    return true;
  }

  Tile _dealTile() => newTile(
    generator.nextFor(
      board,
      finder,
      assistChance: rules.assistChance,
      crowdedBoardAssist: rules.crowdedBoardAssist,
      hand: [
        if (_piece != null) _piece!.tile.letter,
        for (final tile in _upcoming) tile.letter,
      ],
    ),
  );
}
