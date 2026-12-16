import 'package:flame/components.dart';
import 'package:wordris_core/wordris_core.dart';

import '../theme.dart';
import '../l10n/texts.dart';

import '../feedback/haptics.dart';
import '../feedback/sound.dart';
import 'board_component.dart';
import 'effects.dart';
import 'prototype_game.dart';
import 'tile_component.dart';

/// The bonus mode: spell a word by tapping touching tiles, or by sliding a
/// finger across them, then submit it. Nothing clears on its own.
class TapSelectView extends PrototypeGame {
  TapSelectView(TapSelectGame super.session, {required super.feedback});

  /// How much smaller the letters waiting above the grid are drawn.
  static const waitingScale = 0.7;

  TapSelectGame get game => session as TapSelectGame;

  final SelectionPath _path = SelectionPath();

  Vector2? _pressPoint;
  Cell? _pressCell;
  bool _sliding = false;

  // A bonus round cannot be lost, and its board starts full.
  @override
  bool get warnsOfDanger => false;

  // Room for the letters waiting above the grid; a bonus round has none.
  @override
  double get topCells => session.rules.rainPerTurn == 0 ? 0.35 : 0.9;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    board.add(_path);
  }

  /// Where an announced letter waits above its column.
  Vector2 waitingPoint(int column) => board.centerAt(column.toDouble(), -0.95);

  @override
  Vector2 entryPoint(TilePlaced event) => waitingPoint(event.cell.col);

  @override
  void arrange() {
    super.arrange();
    _showIncoming(animate: false);
    _showSelection();
  }

  void _showIncoming({required bool animate}) {
    for (final incoming in game.incoming) {
      final center = waitingPoint(incoming.col);
      final existing = board.tileFor(incoming.tile);
      if (existing != null) {
        existing
          ..snapTo(center)
          ..baseScale = waitingScale;
      } else {
        final tile = board.addTile(incoming.tile, center)
          ..look = TileLook.falling
          ..baseScale = waitingScale;
        if (animate) tile.appear();
      }
    }
  }

  /// Colours the selected tiles and draws the line through them.
  void _showSelection() {
    final selection = game.selection;
    final isWord = game.isCurrentWordValid;
    final selected = {
      for (final cell in selection) session.board.tileAt(cell)!.id,
    };
    for (final tile in board.tiles) {
      // Letters still waiting above the grid keep their own look.
      if (tile.isPopping || tile.look == TileLook.falling) continue;
      tile.look = !selected.contains(tile.tile.id)
          ? TileLook.normal
          : (isWord ? TileLook.matched : TileLook.selected);
    }
    _path
      ..points = [for (final cell in selection) board.centerOf(cell)]
      ..color = isWord ? WordrisColors.matchedEdge : WordrisColors.coralEdge
      ..thickness = board.cell * 0.24;
    notify();
  }

  @override
  void onSettled() => _showSelection();

  @override
  void pointerDown(Vector2 canvasPoint) {
    if (session.isOver || busy) return;
    final point = toBoard(canvasPoint);
    _pressPoint = point;
    _pressCell = _tileCellAt(point, reach: 1);
    _sliding = false;
  }

  @override
  void pointerMove(Vector2 canvasPoint) {
    final press = _pressPoint;
    if (press == null || session.isOver) return;
    final point = toBoard(canvasPoint);
    if (!_sliding) {
      if (point.distanceTo(press) < board.cell * 0.3) return;
      _sliding = true;
      _startSlide();
    }
    final cell = _tileCellAt(point, reach: 0.72);
    if (cell != null && game.dragOver(cell)) _selectionChanged();
  }

  void _selectionChanged() {
    feedback
      ..play(SoundKind.select, step: game.selection.length)
      ..buzz(HapticStrength.light);
    _showSelection();
  }

  /// A slide continues the selection when it starts on its last tile or on a
  /// tile touching it; anywhere else it starts a new word.
  void _startSlide() {
    final start = _pressCell;
    if (start == null) return;
    final selection = game.selection;
    final continues =
        selection.isNotEmpty &&
        (selection.last == start ||
            (!selection.contains(start) && selection.last.isAdjacentTo(start)));
    if (!continues) game.clearSelection();
    game.dragOver(start);
    markInteracted();
    _selectionChanged();
  }

  @override
  void pointerUp(Vector2 canvasPoint) {
    final press = _pressPoint;
    _pressPoint = null;
    if (press == null || session.isOver) return;
    if (_sliding) {
      // Lifting the finger after a slide submits, like saying the word.
      if (game.selection.length >= session.rules.minWordLength) submit();
      return;
    }
    final cell = _tileCellAt(toBoard(canvasPoint), reach: 1);
    if (cell != null && cell == _pressCell && game.tap(cell)) {
      markInteracted();
      _selectionChanged();
    }
  }

  @override
  void pointerCancel() => _pressPoint = null;

  Cell? _tileCellAt(Vector2 point, {required double reach}) {
    final cell = board.cellAt(point, reach: reach);
    return cell != null && !session.board.isEmptyAt(cell) ? cell : null;
  }

  /// Submits the selected letters as a word.
  void submit() {
    if (busy || session.isOver || game.selection.isEmpty) return;
    final cells = game.selection;
    final events = game.submit();
    markInteracted();
    if (events.first is WordRejected) {
      for (final cell in cells) {
        board.tileFor(session.board.tileAt(cell)!)?.shake();
      }
      board.add(
        PopupText(
          texts.notAWord,
          center:
              cells.map(board.centerOf).reduce((a, b) => a + b) /
              cells.length.toDouble(),
          fontSize: board.cell * 0.36,
          color: WordrisColors.danger,
          lifetime: 0.9,
          rise: board.cell * 0.6,
        ),
      );
      feedback
        ..play(SoundKind.reject)
        ..buzz(HapticStrength.medium);
      _showSelection();
      return;
    }
    _playTurn(events);
  }

  /// Gives up the turn: the announced letters fall without a word.
  void pass() {
    if (busy || session.isOver) return;
    markInteracted();
    _playTurn(game.pass());
  }

  /// Ends a bonus round at the player's wish.
  void stop() {
    final round = game;
    if (round is! BonusGame || busy || session.isOver) return;
    game.clearSelection();
    _playTurn(round.stop());
  }

  /// Ends a bonus round that ran out of words and is not being mixed.
  void endOutOfWords() {
    final round = game;
    if (round is! BonusGame || busy) return;
    final events = round.endOutOfWords();
    if (events.isNotEmpty) _playTurn(events);
  }

  // The rules drop the selection when the letters change places.
  @override
  void onMixStarted() => _showSelection();

  void clearSelection() {
    game.clearSelection();
    _showSelection();
  }

  void _playTurn(List<GameEvent> events) {
    _showSelection();
    play(events);
    enqueue(() {
      _showIncoming(animate: true);
      return 0.15;
    });
  }
}
