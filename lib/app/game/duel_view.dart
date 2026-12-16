import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:wordris_core/wordris_core.dart';

import '../feedback/sound.dart';
import 'prototype_game.dart';
import 'turn_based_view.dart';

/// A duel on screen: the board and the tray of a level, taken in turns.
///
/// With a [rival] the computer plays the side that is not [human]: it
/// waits a moment, picks its letter, shows where it will fall and drops
/// it. Without one both sides are played by hand, on the same tray.
/// Nothing can be picked up while a move is still playing out, so the
/// points of a word are seen going to the side that made it.
class DuelView extends TurnBasedView {
  DuelView(
    DuelGame super.session, {
    required super.feedback,
    this.rival,
    this.human = DuelSide.first,
  });

  DuelGame get duel => session as DuelGame;

  /// The computer's side; null when two people play.
  final DuelRival? rival;

  /// The side the player of the device has against a [rival].
  final DuelSide human;

  /// While true the rival does not move and the board takes no input: a
  /// card is being read.
  bool onHold = false;

  double _thinking = 0;
  double _holding = 0;
  DuelMove? _planned;

  /// True while it is the rival's turn.
  bool get rivalToMove =>
      rival != null && !session.isOver && duel.toMove != human;

  /// The side whose turn is on screen: the one that moved last until its
  /// move has played out.
  DuelSide get turnShown {
    final last = duel.lastMover;
    return busy && last != null ? last : duel.toMove;
  }

  /// The round on screen: the one the move still playing out belongs to.
  int get roundShown {
    final last = duel.lastMover;
    if (busy && last != null && last != duel.starts) {
      return duel.turnsTaken(last);
    }
    return duel.round;
  }

  /// The score of [side] as far as the animation has got.
  int shownScore(DuelSide side) {
    final score = duel.scoreOf(side);
    if (side != duel.lastMover) return score;
    // Only the last move can still be playing out.
    return math.max(0, score - (session.score - displayedScore));
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!rivalToMove || busy || onHold) return;
    final step = math.min(dt, PrototypeGame.maxFrameSeconds);
    final planned = _planned;
    if (planned == null) {
      _thinking += step;
      if (_thinking < GameConfig.duelRivalThinkSeconds) return;
      final move = rival!.choose(duel);
      if (move == null) return;
      _planned = move;
      _holding = 0;
      selectSlot(move.slot);
      showLanding(move.col);
      feedback.play(SoundKind.select);
      notify();
      return;
    }
    _holding += step;
    if (_holding < GameConfig.duelRivalHoldSeconds) return;
    _planned = null;
    _thinking = 0;
    showLanding(null);
    selectSlot(planned.slot);
    dropSelected(planned.col);
  }

  @override
  void pointerDown(Vector2 canvasPoint) {
    if (busy || onHold || rivalToMove) return;
    super.pointerDown(canvasPoint);
  }
}
