import 'package:meta/meta.dart';

import '../board.dart';
import '../cell.dart';
import '../events.dart';
import '../resolver.dart';
import '../tile.dart';
import 'game_session.dart';

/// The main mode: a tray offers a few letters; the player picks one and
/// drops it into a column. Words clear on their own, tiles above fall, and
/// new words formed by the fall continue the chain. No timer.
class TurnBasedGame extends GameSession {
  /// [startingRows] puts letters on the board before the first move (see
  /// [GameSession.placeStartingRows]); [startingBoard] does the same with a
  /// board that may hold obstacles. [openingLetters] are dealt, in order,
  /// before any generated letter.
  TurnBasedGame({
    required super.language,
    required super.dictionary,
    required super.seed,
    super.rules,
    List<String> startingRows = const [],
    List<String> openingLetters = const [],
    Board? startingBoard,
  }) : _scripted = List.of(openingLetters) {
    if (startingBoard != null) {
      adoptBoard(startingBoard);
    } else {
      placeStartingRows(startingRows);
    }
    for (var i = 0; i < rules.traySize; i++) {
      _tray.add(_dealTile());
    }
  }

  final List<String> _scripted;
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
    _tray[trayIndex] = _dealTile(slot: trayIndex);
    events.addAll(afterMove());
    return events;
  }

  /// What dropping tray letter [trayIndex] into [col] would do; null when
  /// the move is not allowed. Nothing changes.
  Resolution? preview(int trayIndex, int col) {
    if (trayIndex < 0 || trayIndex >= _tray.length || !canDrop(col)) {
      return null;
    }
    return previewDrop(board, col, _tray[trayIndex], finder, language);
  }

  /// Decides how the game stands once a move has played out. The free game
  /// ends when the board is full.
  @protected
  List<GameEvent> afterMove() => [
    if (board.isFull) end(GameOverReason.boardFull),
  ];

  /// Deals every tray slot afresh; [assistChance] overrides the rules' for
  /// these letters.
  @protected
  TrayDealt redealTray({double? assistChance}) {
    _scripted.clear();
    for (var slot = 0; slot < _tray.length; slot++) {
      _tray[slot] = _dealTile(slot: slot, assistChance: assistChance);
    }
    return TrayDealt(tray);
  }

  /// The letter for tray slot [slot], given the letters in [hand].
  @protected
  String chooseLetter(List<String> hand, {double? assistChance}) =>
      generator.nextFor(
        board,
        finder,
        assistChance: assistChance ?? rules.assistChance,
        crowdedBoardAssist: rules.crowdedBoardAssist,
        hand: hand,
      );

  Tile _dealTile({int? slot, double? assistChance}) {
    if (_scripted.isNotEmpty) return newTile(_scripted.removeAt(0));
    return newTile(
      chooseLetter([
        for (var i = 0; i < _tray.length; i++)
          if (i != slot) _tray[i].letter,
      ], assistChance: assistChance),
    );
  }
}
