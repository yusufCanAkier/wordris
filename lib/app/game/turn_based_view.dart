import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:wordris_core/wordris_core.dart';

import 'prototype_game.dart';
import 'tile_component.dart';

/// Mechanic A: pick a tray letter, drop it into a column. Tap a letter and
/// then a column, or drag the letter onto the column.
class TurnBasedView extends PrototypeGame {
  TurnBasedView(TurnBasedGame super.session);

  TurnBasedGame get game => session as TurnBasedGame;

  /// Tray slot whose letter the next column tap drops.
  int selectedSlot = 0;

  int? _heldSlot;
  Vector2? _pressPoint;
  bool _dragging = false;

  @override
  double get bottomCells => 1.75;

  /// Centre of tray slot [index], below the grid.
  Vector2 slotCenter(int index) {
    final spacing = board.cell * 1.4;
    final middle = (game.tray.length - 1) / 2;
    return Vector2(
      board.size.x / 2 + (index - middle) * spacing,
      board.size.y + board.cell * 1.0,
    );
  }

  @override
  void arrange() {
    super.arrange();
    for (var slot = 0; slot < game.tray.length; slot++) {
      final center = slotCenter(slot);
      board.ensureTile(game.tray[slot], center).snapTo(center);
    }
    _styleTray();
  }

  void _styleTray() {
    for (var slot = 0; slot < game.tray.length; slot++) {
      final tile = board.tileFor(game.tray[slot]);
      if (tile == null) continue;
      final isSelected = slot == selectedSlot;
      tile.look = isSelected ? TileLook.selected : TileLook.normal;
      tile.baseScale = isSelected ? 1.15 : 1.0;
    }
  }

  int? _slotAt(Vector2 point) {
    for (var slot = 0; slot < game.tray.length; slot++) {
      if (slotCenter(slot).distanceTo(point) <= board.cell * 0.75) return slot;
    }
    return null;
  }

  /// The column a letter released at [point] goes into: any point above the
  /// tray counts, including the strip above the grid.
  int? _dropColumnAt(Vector2 point) {
    if (point.y > board.size.y + board.cell * 0.2) return null;
    return board.columnAt(point.x);
  }

  @override
  void pointerDown(Vector2 canvasPoint) {
    if (session.isOver) return;
    final point = toBoard(canvasPoint);
    _pressPoint = point;
    _dragging = false;
    _heldSlot = _slotAt(point);
    if (_heldSlot != null) {
      selectedSlot = _heldSlot!;
      _styleTray();
    } else {
      board.highlightColumn = _dropColumnAt(point);
    }
  }

  @override
  void pointerMove(Vector2 canvasPoint) {
    final press = _pressPoint;
    if (press == null || session.isOver) return;
    final point = toBoard(canvasPoint);
    final slot = _heldSlot;
    if (slot == null) {
      board.highlightColumn = _dropColumnAt(point);
      return;
    }
    if (!_dragging && point.distanceTo(press) < board.cell * 0.2) return;
    _dragging = true;
    // Hold the letter a little above the finger so it stays visible.
    board.tileFor(game.tray[slot])
      ?..snapTo(point - Vector2(0, board.cell * 0.7))
      ..priority = 5;
    final column = _dropColumnAt(point);
    board.highlightColumn = column != null && game.canDrop(column)
        ? column
        : null;
  }

  @override
  void pointerUp(Vector2 canvasPoint) {
    if (_pressPoint == null) return;
    final point = toBoard(canvasPoint);
    final slot = _heldSlot;
    final wasDragging = _dragging;
    final column = _dropColumnAt(point);
    _reset();
    if (session.isOver) return;

    if (slot == null) {
      // A tap on the grid drops the selected letter.
      if (column != null) dropSelected(column);
    } else if (wasDragging && column != null && game.canDrop(column)) {
      _drop(slot, column, released: true);
    } else if (wasDragging) {
      board.tileFor(game.tray[slot])
        ?..moveTo(slotCenter(slot), duration: 0.12, curve: Curves.easeOut)
        ..priority = 0;
    }
  }

  @override
  void pointerCancel() {
    final slot = _heldSlot;
    if (slot != null) {
      board.tileFor(game.tray[slot])
        ?..snapTo(slotCenter(slot))
        ..priority = 0;
    }
    _reset();
  }

  void _reset() {
    _pressPoint = null;
    _heldSlot = null;
    _dragging = false;
    board.highlightColumn = null;
  }

  /// Drops the selected tray letter into [column], if there is room.
  void dropSelected(int column) => _drop(selectedSlot, column, released: false);

  void _drop(int slot, int column, {required bool released}) {
    if (!game.canDrop(column)) return;
    final placed = game.tray[slot];
    final events = game.drop(slot, column);
    final landing = (events.first as TilePlaced).cell;

    final tile = board.tileFor(placed);
    if (tile != null) {
      // A dragged letter falls from where it was let go; a tapped one from
      // above its column.
      final startRow = released
          ? (tile.position.y / board.cell - 0.5).clamp(
              -0.75,
              landing.row.toDouble(),
            )
          : -0.75;
      tile
        ..snapTo(board.centerAt(column.toDouble(), startRow))
        ..look = TileLook.normal
        ..baseScale = 1
        ..priority = 0;
    }

    markInteracted();
    play(events);
    board.addTile(game.tray[slot], slotCenter(slot)).appear();
    _styleTray();
  }
}
