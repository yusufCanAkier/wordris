import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show FontWeight, TextStyle;
import 'package:wordris_core/wordris_core.dart';

import '../theme.dart';
import '../l10n/texts.dart';

import '../feedback/haptics.dart';
import '../feedback/sound.dart';
import 'prototype_game.dart';
import 'tile_component.dart';

/// The endless mode: letters fall one at a time and the fall speeds up as
/// words are made.
///
/// Touch works like the main mode: put a finger on a column and the letter
/// goes there, slide to change column, lift to drop. Sliding off the board
/// before lifting leaves the letter falling at its own pace.
class RealtimeView extends PrototypeGame {
  RealtimeView(RealtimeGame super.session, {required super.feedback});

  RealtimeGame get game => session as RealtimeGame;

  /// How much smaller the upcoming letters are drawn than board tiles.
  static const previewScale = 0.6;

  double _fallClock = 0;
  bool _pressed = false;
  late int _shownLevel = game.level;

  /// While true nothing falls and touches do nothing: the walk-through or
  /// the countdown after a "continue" is on screen.
  bool get onHold => _onHold;
  bool _onHold = false;

  set onHold(bool value) {
    if (_onHold == value) return;
    _onHold = value;
    _fallClock = 0;
    _pressed = false;
  }

  /// Seconds the fall still waits for a hint to be read, and seconds the
  /// hinted column stays lit.
  double _pauseLeft = 0;
  double _hintLeft = 0;

  /// The column a hint is pointing out, while it is on screen.
  int? get hintColumn => _hintColumn;
  int? _hintColumn;

  /// The hint joker: lights the column where the falling letter makes a
  /// word, and the fall waits [GameConfig.endlessHintHoldSeconds]. False,
  /// and nothing is used, when no column does.
  bool showHint() {
    if (busy || session.isOver) return false;
    final column = game.takeHint();
    if (column == null) return false;
    _hintColumn = column;
    _hintLeft = GameConfig.hintSeconds;
    _pauseLeft = GameConfig.endlessHintHoldSeconds;
    _fallClock = 0;
    board.beckonCell = Cell(column, session.board.landingRow(column) ?? 0);
    feedback.play(SoundKind.select);
    onJokerUsed?.call(JokerKind.hint);
    notify();
    return true;
  }

  void _clearHint() {
    if (_hintColumn == null) return;
    _hintColumn = null;
    _hintLeft = 0;
    _pauseLeft = 0;
    board.beckonCell = null;
    notify();
  }

  /// The wild letter joker: the falling letter turns into a wild letter.
  /// False when it cannot.
  bool turnWild() {
    if (busy || session.isOver) return false;
    final events = game.turnPieceWild();
    if (events.isEmpty) return false;
    final turned = events.single as PieceTurnedWild;
    board.release(turned.before)?.pop(Pace.burst);
    board.addTile(turned.after, board.centerOf(game.piece!.cell))
      ..look = TileLook.falling
      ..appear();
    _clearHint();
    feedback
      ..play(SoundKind.select)
      ..buzz(HapticStrength.medium);
    onJokerUsed?.call(JokerKind.wild);
    notify();
    return true;
  }

  // The letter waits in the air while one on the board is chosen.
  @override
  void onErasingChanged() => onHold = erasing;

  late final TextComponent _nextLabel;

  @override
  double get topCells => 0.85;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _nextLabel = TextComponent(
      text: texts.endless.next,
      anchor: Anchor.centerRight,
    );
    board.add(_nextLabel);
    _placeLabel();
  }

  /// Centre of preview slot [index]; slot 0 is the next letter to fall.
  Vector2 previewCenter(int index) => board.centerAt(
    board.columns - 0.85 - (game.upcoming.length - 1 - index) * 0.7,
    -0.92,
  );

  void _placeLabel() {
    _nextLabel
      ..textRenderer = TextPaint(
        style: TextStyle(
          fontFamily: wordrisFont,
          fontWeight: FontWeight.w700,
          fontSize: board.cell * 0.22,
          letterSpacing: 1,
          color: WordrisColors.inkMuted,
        ),
      )
      ..position = previewCenter(0) - Vector2(board.cell * 0.45, 0);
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
        tile.moveTo(target, duration: 0.1, curve: Curves.easeOut);
      } else {
        tile.snapTo(target);
      }
    }
    for (var index = 0; index < game.upcoming.length; index++) {
      final center = previewCenter(index);
      final upcoming = game.upcoming[index];
      final existing = board.tileFor(upcoming);
      if (existing == null) {
        final tile = board.addTile(upcoming, center)..baseScale = previewScale;
        if (animate) tile.appear();
      } else if (animate) {
        existing.moveTo(center, duration: 0.1, curve: Curves.easeOut);
      } else {
        existing
          ..snapTo(center)
          ..baseScale = previewScale;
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
    if (busy || session.isOver || _onHold) return;
    final step = math.min(dt, PrototypeGame.maxFrameSeconds);
    if (_hintLeft > 0) {
      _hintLeft -= step;
      if (_hintLeft <= 0) _clearHint();
    }
    if (_pauseLeft > 0) {
      _pauseLeft -= step;
      return;
    }
    _fallClock += step * 1000;
    if (_fallClock >= game.fallIntervalMs) {
      _fallClock = 0;
      _advance(game.tick());
    }
  }

  /// Steers the falling letter one column left (-1) or right (+1).
  void steer(int direction) {
    if (_onHold) return;
    if (game.move(direction)) _afterSteer();
  }

  /// Steers the falling letter towards [column] as far as it can go.
  void steerTowards(int column) {
    if (_onHold) return;
    if (game.moveTowards(column)) _afterSteer();
  }

  void _afterSteer() {
    markInteracted();
    feedback.play(SoundKind.select);
    final piece = game.piece;
    if (piece == null || busy) return;
    board
        .tileFor(piece.tile)
        ?.moveTo(
          board.centerOf(piece.cell),
          duration: 0.05,
          curve: Curves.easeOut,
        );
    _updateGuides();
  }

  /// Drops the falling letter straight down.
  void dropNow() {
    // While the last landing is still playing out, the next letter is not on
    // screen yet; dropping it unseen would be confusing.
    if (busy || session.isOver || _onHold) return;
    markInteracted();
    _fallClock = 0;
    _advance(game.hardDrop());
  }

  /// The letters stand still through the mix and for a moment after it.
  @override
  bool mix(MixPlan plan) {
    if (!super.mix(plan)) return false;
    onHold = true;
    enqueue(() {
      _showPieceAndPreview(animate: true);
      return GameConfig.endlessMixResumeSeconds;
    });
    enqueue(() {
      onHold = false;
      return 0;
    });
    return true;
  }

  /// The exchanged letter of the queue bursts; the new one is shown with
  /// the rest of the queue.
  @override
  void onHandLetterSwapped(HandLetterSwapped event) {
    enqueue(() {
      board.release(event.before)?.pop(Pace.burst);
      _showPieceAndPreview(animate: true);
      return 0.2;
    });
  }

  /// Takes a lost game back into play, paused; the caller counts down and
  /// then clears [onHold].
  bool continueAfterLoss() {
    if (!game.canContinue) return false;
    final events = game.continueAfterLoss();
    reopen();
    onHold = true;
    play(events);
    enqueue(() {
      _showPieceAndPreview(animate: true);
      return 0.1;
    });
    return true;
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
    _clearHint();
    play(events);
    enqueue(() {
      _showPieceAndPreview(animate: true);
      if (game.level > _shownLevel && !session.isOver) {
        _shownLevel = game.level;
        feedback
          ..play(SoundKind.speedUp)
          ..buzz(HapticStrength.medium);
        notify();
      }
      return 0.1;
    });
  }

  @override
  void onSettled() => _updateGuides();

  /// The column under a finger at [point], or null when it is off the board.
  int? _columnAt(Vector2 point) {
    if (point.y < -board.cell * topCells ||
        point.y > board.size.y + board.cell * 0.2) {
      return null;
    }
    return board.columnAt(point.x);
  }

  @override
  void pointerDown(Vector2 canvasPoint) {
    if (erasing) {
      eraseAt(canvasPoint);
      return;
    }
    if (session.isOver || _onHold) return;
    _pressed = true;
    final column = _columnAt(toBoard(canvasPoint));
    if (column != null) steerTowards(column);
  }

  @override
  void pointerMove(Vector2 canvasPoint) {
    if (!_pressed || session.isOver) return;
    final column = _columnAt(toBoard(canvasPoint));
    if (column != null) steerTowards(column);
  }

  @override
  void pointerUp(Vector2 canvasPoint) {
    if (!_pressed) return;
    _pressed = false;
    if (session.isOver) return;
    final column = _columnAt(toBoard(canvasPoint));
    // Only a letter that made it to the chosen column drops; one held back
    // by a taller stack stays in the player's hands.
    if (column != null && column == game.piece?.col) dropNow();
  }

  @override
  void pointerCancel() => _pressed = false;
}
