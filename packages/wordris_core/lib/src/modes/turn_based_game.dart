import 'package:meta/meta.dart';

import '../advisor.dart';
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

  /// The letters on offer. A used slot is refilled in place. A wild letter
  /// on offer is an extra tile at the end.
  List<Tile> get tray => List.unmodifiable(_tray);

  Tile? _wild;

  /// The wild letter in the tray, while one is on offer.
  Tile? get offeredWild => _wild;

  @override
  int get jokersHeld => _wild == null ? 0 : 1;

  /// The wild letter joker: puts a wild letter in the tray as an extra
  /// tile. It counts as used once it has been dropped. Empty when no joker
  /// may be used or one is on offer already.
  List<GameEvent> offerWild() {
    if (!canUseJoker || _wild != null) return const [];
    final tile = _wild = newTile('', TileKind.wild);
    _tray.add(tile);
    return [WildOffered(tile, _tray.length - 1)];
  }

  /// Takes the wild letter on offer back; it was not used.
  List<GameEvent> withdrawWild() {
    final tile = _wild;
    if (tile == null) return const [];
    _tray.remove(tile);
    _wild = null;
    return [WildWithdrawn(tile)];
  }

  /// The hint joker: the move that makes a word and is most worth making
  /// ([MoveAdvisor.hint]). Null, and nothing is used, when no joker may be
  /// used or no move makes a word.
  SuggestedMove? takeHint() {
    if (!canUseJoker) return null;
    final move = MoveAdvisor.hint(this);
    if (move != null) countJoker();
    return move;
  }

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

    final wild = identical(tile, _wild);
    if (wild) {
      _wild = null;
      countJoker();
    }
    final events = <GameEvent>[TilePlaced(tile, cell), ...settle()];
    if (wild) {
      // The extra letter leaves the tray as it was.
      _tray.removeAt(trayIndex);
    } else {
      _tray[trayIndex] = _dealTile(slot: trayIndex);
    }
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

  @override
  List<GameEvent> afterJoker() => afterMove();

  /// Decides how the game stands once a move has played out. The free game
  /// ends when the board is full.
  @protected
  List<GameEvent> afterMove() => [
    if (board.isFull) end(GameOverReason.boardFull),
  ];

  @override
  int countMixOpenings(Board arranged) => dropOpenings(
    arranged,
    _tray,
  ).values.fold(0, (sum, columns) => sum + columns.length);

  @override
  List<Tile> get mixHand => tray;

  /// The tray letter worth most points goes (the first of them on a tie).
  @override
  int get mixSwapIndex {
    var index = 0;
    for (var slot = 1; slot < _tray.length; slot++) {
      if (_tray[slot].isWild) continue;
      if (language.scoreOf(_tray[slot].letter) >
          language.scoreOf(_tray[index].letter)) {
        index = slot;
      }
    }
    return index;
  }

  @override
  void replaceInHand(int index, Tile tile) => _tray[index] = tile;

  /// Deals every tray slot afresh. With [mustHelp] the new tray holds a
  /// letter that helps whenever there is one, whatever came before.
  @protected
  TrayDealt redealTray({bool mustHelp = false}) {
    _scripted.clear();
    // The letters on their way out say nothing about the new hand.
    final dealt = <String>[];
    for (var slot = 0; slot < _tray.length; slot++) {
      if (_tray[slot].isWild) continue;
      final tile = newTile(chooseLetter(dealt, mustHelp: mustHelp));
      dealt.add(tile.letter);
      _tray[slot] = tile;
    }
    return TrayDealt(tray);
  }

  /// The letter for a tray slot, given the letters in [hand].
  @protected
  String chooseLetter(List<String> hand, {bool mustHelp = false}) =>
      generator.nextFor(
        board,
        finder,
        assistChance: mustHelp ? 1 : rules.assistChance,
        crowdedBoardAssist: rules.crowdedBoardAssist,
        hand: hand,
        mustHelp: mustHelp,
      );

  Tile _dealTile({int? slot}) {
    if (_scripted.isNotEmpty) return newTile(_scripted.removeAt(0));
    return newTile(
      chooseLetter([
        for (var i = 0; i < _tray.length; i++)
          if (i != slot && !_tray[i].isWild) _tray[i].letter,
      ]),
    );
  }
}
