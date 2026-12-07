import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show FontWeight, TextStyle;
import 'package:wordris_core/wordris_core.dart';

import '../theme.dart';
import 'prototype_game.dart';
import 'tile_component.dart';

/// Mechanic B: letters fall one at a time. Tap a column to steer the letter
/// there, tap its own column (or swipe down) to drop it at once.
class RealtimeView extends PrototypeGame {
  RealtimeView(RealtimeGame super.session);

  RealtimeGame get game => session as RealtimeGame;

  double _fallClock = 0;
  Vector2? _pressPoint;
  bool _moved = false;
  bool _droppedThisGesture = false;

  late final TextComponent _nextLabel;

  @override
  double get topCells => 1.25;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _nextLabel = TextComponent(text: 'SIRADAKİ', anchor: Anchor.centerRight);
    board.add(_nextLabel);
    _placeLabel();
  }

  /// Centre of preview slot [index]; slot 0 is the next letter to fall.
  Vector2 previewCenter(int index) => board.centerAt(
    board.columns - 0.9 - (game.upcoming.length - 1 - index) * 0.8,
    -0.8,
  );

  void _placeLabel() {
    _nextLabel
      ..textRenderer = TextPaint(
        style: TextStyle(
          fontFamily: wordrisFont,
          fontWeight: FontWeight.w600,
          fontSize: board.cell * 0.22,
          letterSpacing: 1,
          color: WordrisColors.textMuted,
        ),
      )
      ..position = previewCenter(0) - Vector2(board.cell * 0.5, 0);
  }

  @override
  void arrange() {
    super.arrange();
    if (isLoaded) _placeLabel();
    _showPieceAndPreview(animate: false);
  }

  /// Brings the falling letter and the preview in line with the rules.
  void _showPieceAndPreview({required bool animate}) {
    final piece = game.piece;
    if (piece != null) {
      final target = board.centerOf(piece.cell);
      final tile = board.ensureTile(piece.tile, target)
        ..look = TileLook.falling
        ..baseScale = 1;
      if (animate) {
        tile.moveTo(target, duration: 0.12, curve: Curves.easeOut);
      } else {
        tile.snapTo(target);
      }
    }
    for (var index = 0; index < game.upcoming.length; index++) {
      final center = previewCenter(index);
      final upcoming = game.upcoming[index];
      final existing = board.tileFor(upcoming);
      if (existing == null) {
        final tile = board.addTile(upcoming, center)..baseScale = 0.7;
        if (animate) tile.appear();
      } else if (animate) {
        existing.moveTo(center, duration: 0.12, curve: Curves.easeOut);
      } else {
        existing
          ..snapTo(center)
          ..baseScale = 0.7;
      }
    }
    _updateGuides();
  }

  void _updateGuides() {
    final piece = game.piece;
    final landing = game.landingRow;
    board
      ..highlightColumn = piece?.col
      ..ghostCell = piece != null && landing != null && landing != piece.row
          ? Cell(piece.col, landing)
          : null;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (busy || session.isOver) return;
    _fallClock += dt * 1000;
    if (_fallClock >= game.fallIntervalMs) {
      _fallClock = 0;
      _advance(game.tick());
    }
  }

  /// Steers the falling letter one column left (-1) or right (+1).
  void steer(int direction) {
    if (game.move(direction)) _afterSteer();
  }

  /// Steers the falling letter towards [column] as far as it can go.
  void steerTowards(int column) {
    if (game.moveTowards(column)) _afterSteer();
  }

  void _afterSteer() {
    markInteracted();
    final piece = game.piece;
    if (piece == null || busy) return;
    board
        .tileFor(piece.tile)
        ?.moveTo(
          board.centerOf(piece.cell),
          duration: 0.06,
          curve: Curves.easeOut,
        );
    _updateGuides();
  }

  /// Drops the falling letter straight down.
  void dropNow() {
    // While the last landing is still playing out, the next letter is not on
    // screen yet; dropping it unseen would be confusing.
    if (busy || session.isOver) return;
    markInteracted();
    _fallClock = 0;
    _advance(game.hardDrop());
  }

  /// Shows the result of a tick or drop: either the letter moved down a row,
  /// or it landed and [events] describe what followed.
  void _advance(List<GameEvent> events) {
    if (events.isEmpty) {
      final piece = game.piece;
      if (piece != null) {
        board
            .tileFor(piece.tile)
            ?.moveTo(
              board.centerOf(piece.cell),
              duration: 0.08,
              curve: Curves.linear,
            );
      }
      _updateGuides();
      return;
    }
    board.ghostCell = null;
    play(events);
    enqueue(() {
      _showPieceAndPreview(animate: true);
      return 0.12;
    });
  }

  @override
  void onSettled() => _updateGuides();

  @override
  void pointerDown(Vector2 canvasPoint) {
    _pressPoint = toBoard(canvasPoint);
    _moved = false;
    _droppedThisGesture = false;
  }

  @override
  void pointerMove(Vector2 canvasPoint) {
    final press = _pressPoint;
    if (press == null || session.isOver) return;
    final point = toBoard(canvasPoint);
    final delta = point - press;
    if (!_moved && delta.length < board.cell * 0.3) return;
    _moved = true;

    final isSwipeDown =
        delta.y > board.cell * 1.2 && delta.y > delta.x.abs() * 1.5;
    if (isSwipeDown) {
      if (!_droppedThisGesture) {
        _droppedThisGesture = true;
        dropNow();
      }
      return;
    }
    if (_droppedThisGesture) return;
    final column = board.columnAt(point.x);
    if (column != null) steerTowards(column);
  }

  @override
  void pointerUp(Vector2 canvasPoint) {
    final press = _pressPoint;
    _pressPoint = null;
    if (press == null || _moved || session.isOver) return;
    final column = board.columnAt(toBoard(canvasPoint).x);
    final piece = game.piece;
    if (column == null || piece == null) return;
    if (column == piece.col) {
      dropNow();
    } else {
      steerTowards(column);
    }
  }

  @override
  void pointerCancel() => _pressPoint = null;
}
