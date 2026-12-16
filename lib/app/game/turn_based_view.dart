import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:wordris_core/wordris_core.dart';

import '../feedback/haptics.dart';
import '../feedback/sound.dart';
import '../tutorial.dart';
import 'prototype_game.dart';
import 'tile_component.dart';

/// Where the player is within one guided tutorial move.
enum GuidePhase {
  /// Waiting for the pointed-out tray letter to be picked.
  pickLetter,

  /// Waiting for the pointed-out column to be chosen.
  pickColumn,

  /// The move is playing out.
  watching,

  /// The lesson of the move is on screen, waiting for "continue".
  lesson,
}

/// The main mode: pick a tray letter, drop it into a column. Tap a letter
/// and then a column, or drag the letter onto the column.
///
/// With a [tutorial] only the pointed-out letter and column respond until
/// its last lesson has been read; the game then carries on as usual.
/// [guide] is the standing help of the early levels: see [GuideLevel].
class TurnBasedView extends PrototypeGame {
  TurnBasedView(
    TurnBasedGame super.session, {
    required super.feedback,
    this.tutorial,
    this.guide = GuideLevel.none,
  }) : guidePhase = tutorial == null || tutorial.steps.isEmpty
           ? null
           : GuidePhase.pickLetter;

  TurnBasedGame get game => session as TurnBasedGame;

  final Tutorial? tutorial;
  final GuideLevel guide;

  /// Seconds since the player last did something.
  double _idle = 0;

  /// The move being pointed out after a long pause, and how many times
  /// that has happened in this game.
  SuggestedMove? _suggested;
  int _suggestions = 0;

  /// True while a suggested move is on screen.
  bool get isSuggesting => _suggested != null;

  /// The move the hint joker is showing, and the seconds it still has.
  SuggestedMove? _hint;
  double _hintLeft = 0;

  /// The move a hint is pointing out, while it is on screen.
  SuggestedMove? get hint => _hint;

  /// The hint joker: points out a move that makes a word, until the player
  /// moves or [GameConfig.hintSeconds] have passed. False, and nothing is
  /// used, when there is no such move.
  bool showHint() {
    if (busy || session.isOver) return false;
    final move = game.takeHint();
    if (move == null) return false;
    _hint = move;
    _hintLeft = GameConfig.hintSeconds;
    _suggested = null;
    selectedSlot = move.slot;
    feedback.play(SoundKind.select);
    _styleTray();
    onJokerUsed?.call(JokerKind.hint);
    notify();
    return true;
  }

  void _clearHint() {
    if (_hint == null) return;
    _hint = null;
    _styleTray();
    notify();
  }

  /// The wild letter joker: puts a wild letter in the tray, selected, or
  /// takes the one that is there back. True when the tray changed.
  bool toggleWild() {
    if (busy || session.isOver) return false;
    final offered = game.offeredWild;
    if (offered != null) {
      if (game.withdrawWild().isEmpty) return false;
      board.release(offered)?.pop(Pace.burst);
      if (selectedSlot >= game.tray.length) selectedSlot = 0;
    } else {
      final events = game.offerWild();
      if (events.isEmpty) return false;
      final slot = (events.single as WildOffered).slot;
      board.addTile(game.tray[slot], slotCenter(slot)).appear();
      selectedSlot = slot;
      // A lesson that waited for the wild letter goes on to its column.
      if (guidePhase == GuidePhase.pickLetter && slot == _guideSlot) {
        guidePhase = GuidePhase.pickColumn;
      }
    }
    _clearHint();
    _settleTray();
    feedback.play(SoundKind.select);
    _styleTray();
    notify();
    return true;
  }

  /// Slides the tray letters to their slots, after one came or went.
  void _settleTray() {
    for (var slot = 0; slot < game.tray.length; slot++) {
      board
          .tileFor(game.tray[slot])
          ?.moveTo(slotCenter(slot), duration: 0.12, curve: Curves.easeOut);
    }
    _shownTray = [...game.tray];
  }

  /// The tray tiles that have a component; the tray is replaced as a whole
  /// after a "continue".
  List<Tile> _shownTray = const [];

  /// Index into [Tutorial.steps] of the move being taught.
  int guideIndex = 0;

  /// Null when no tutorial is running (or it has been completed).
  GuidePhase? guidePhase;

  TutorialStep? get guideStep {
    final steps = tutorial?.steps;
    if (steps == null || guidePhase == null) return null;
    return steps[guideIndex];
  }

  /// True once the last lesson has been read.
  bool get tutorialDone => tutorial != null && guidePhase == null;

  /// Tray slot whose letter the next column tap drops.
  int selectedSlot = 0;

  int? _heldSlot;
  Vector2? _pressPoint;
  bool _dragging = false;

  @override
  double get bottomCells => 1.75;

  // The tutorial card covers the top of the grid.
  @override
  double get bannerHeight => guidePhase == null ? 0.3 : 0.58;

  /// While true the board and the tray take no input: a lesson waits for
  /// something else to be done first.
  bool inputLocked = false;

  /// Side of the squares kept free at the ends of the tray row for the
  /// joker button (left) and the Mixer button (right), which the screen
  /// lays over the canvas.
  double get mixerSize => (board.cell * 0.95).clamp(48.0, 64.0);

  /// How far the tray row reaches past the grid on either side: a narrow
  /// board leaves the canvas room there.
  double get _rowOverhang => math.max(0, toCanvas(Vector2.zero()).x - 8);

  /// Centre of the Mixer button in canvas coordinates; null until the
  /// board has been laid out.
  Vector2? get mixerSpot => laidOut
      ? toCanvas(
          Vector2(
            board.size.x + _rowOverhang - mixerSize / 2,
            board.size.y + board.cell,
          ),
        )
      : null;

  /// Centre of the joker button in canvas coordinates; null until the
  /// board has been laid out.
  Vector2? get jokerSpot => laidOut
      ? toCanvas(
          Vector2(mixerSize / 2 - _rowOverhang, board.size.y + board.cell),
        )
      : null;

  /// Centre of tray slot [index], below the grid. The tray sits in the
  /// middle of the room the two buttons leave, drawn closer together when
  /// that room is tight.
  Vector2 slotCenter(int index) {
    final room =
        board.size.x + 2 * _rowOverhang - 2 * mixerSize - board.cell * 0.2;
    final count = game.tray.length;
    final spacing = count < 2
        ? 0.0
        : math.min(board.cell * 1.4, (room - board.cell) / (count - 1));
    final middle = (count - 1) / 2;
    return Vector2(
      board.size.x / 2 + (index - middle) * spacing,
      board.size.y + board.cell * 1.0,
    );
  }

  int? get _guideSlot {
    final step = guideStep;
    if (step == null) return null;
    final slot = game.tray.indexWhere(
      (tile) => step.letter == Tile.wildMark
          ? tile.isWild
          : tile.isFree && tile.letter == step.letter,
    );
    return slot < 0 ? null : slot;
  }

  @override
  void arrange() {
    super.arrange();
    for (var slot = 0; slot < game.tray.length; slot++) {
      final center = slotCenter(slot);
      board.ensureTile(game.tray[slot], center).snapTo(center);
    }
    _shownTray = [...game.tray];
    _styleTray();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_hint != null) {
      _hintLeft -= dt;
      if (_hintLeft <= 0) _clearHint();
    }
    if (guide == GuideLevel.none ||
        guidePhase != null ||
        _suggested != null ||
        _hint != null ||
        erasing ||
        inputLocked ||
        busy ||
        session.isOver) {
      return;
    }
    _idle += dt;
    final patient = guide == GuideLevel.full;
    final wait = patient
        ? GameConfig.fullGuideIdleSeconds
        : GameConfig.idleGuideSeconds;
    if (_idle < wait) return;
    if (!patient && _suggestions >= GameConfig.idleGuideLimit) return;
    final move = MoveAdvisor.bestMove(game);
    if (move == null) return;
    _suggested = move;
    _suggestions++;
    _styleTray();
    notify();
  }

  void _playerActed() {
    _idle = 0;
    if (_suggested == null) return;
    _suggested = null;
    _styleTray();
    notify();
  }

  /// The first levels show where the selected letter would complete a word;
  /// a hint shows the word it is about.
  void _showCompletions() {
    final hint = _hint;
    if (hint != null) {
      final row = session.board.landingRow(hint.col);
      board.hintCells = {
        if (row != null && hint.words.isNotEmpty)
          Cell(hint.col, row): hint.words.first,
      };
      return;
    }
    if (guide != GuideLevel.full ||
        guidePhase != null ||
        busy ||
        session.isOver) {
      board.hintCells = const {};
      return;
    }
    board.hintCells = {
      for (final MapEntry(key: column, value: words) in MoveAdvisor.completions(
        game,
        selectedSlot,
      ).entries)
        Cell(column, session.board.landingRow(column)!): words.first,
    };
  }

  void _styleTray() {
    // A scripted move whose letter is not in the tray cannot be made; the
    // player is not left waiting for it.
    if (guideStep != null &&
        _guideSlot == null &&
        !inputLocked &&
        guidePhase != GuidePhase.watching &&
        guidePhase != GuidePhase.lesson) {
      guidePhase = null;
    }
    final guideSlot = _guideSlot;
    final suggested = _hint ?? _suggested;
    for (var slot = 0; slot < game.tray.length; slot++) {
      final tile = board.tileFor(game.tray[slot]);
      if (tile == null) continue;
      // While the tutorial waits for a letter to be picked, none looks
      // picked already.
      final isSelected =
          slot == selectedSlot && guidePhase != GuidePhase.pickLetter;
      tile
        ..look = isSelected ? TileLook.selected : TileLook.normal
        ..baseScale = isSelected ? 1.15 : 1.0
        ..beckon =
            (guidePhase == GuidePhase.pickLetter && slot == guideSlot) ||
            suggested?.slot == slot;
    }
    final column = guidePhase == GuidePhase.pickColumn
        ? guideStep?.column
        : suggested?.col;
    board.beckonCell = column != null
        ? Cell(column, session.board.landingRow(column) ?? 0)
        : null;
    _showCompletions();
  }

  int? _slotAt(Vector2 point) {
    for (var slot = 0; slot < game.tray.length; slot++) {
      if (slotCenter(slot).distanceTo(point) <= board.cell * 0.75) return slot;
    }
    return null;
  }

  /// The column under a tap at [point]: anywhere from above the grid down to
  /// its bottom edge.
  int? _columnAt(Vector2 point) {
    if (point.y > board.size.y + board.cell * 0.2) return null;
    return board.columnAt(point.x);
  }

  /// Where the dragged letter is drawn for a finger at [finger]: lifted
  /// above the finger so it stays visible, the more the further it has been
  /// dragged.
  Vector2 _heldTileCenter(Vector2 finger) {
    final dragged = finger.distanceTo(_pressPoint!);
    return finger - Vector2(0, math.min(board.cell * 0.9, dragged));
  }

  /// The column the dragged letter would fall into: the one its drawn
  /// centre is over, once that centre is on or above the grid.
  int? _dragColumnAt(Vector2 finger) {
    final center = _heldTileCenter(finger);
    if (center.y > board.size.y) return null;
    final column = board.columnAt(center.x);
    return column != null && _mayDrop(column) ? column : null;
  }

  bool _mayPick(int slot) =>
      guidePhase == null ||
      (slot == _guideSlot &&
          (guidePhase == GuidePhase.pickLetter ||
              guidePhase == GuidePhase.pickColumn));

  bool _mayDrop(int column) {
    if (!game.canDrop(column)) return false;
    final step = guideStep;
    if (step == null) return guidePhase == null;
    return guidePhase != GuidePhase.watching &&
        guidePhase != GuidePhase.lesson &&
        column == step.column;
  }

  void _showLanding(int? column) {
    board
      ..highlightColumn = column
      ..ghostCell = column == null
          ? null
          : Cell(column, session.board.landingRow(column)!);
  }

  @override
  void pointerDown(Vector2 canvasPoint) {
    if (erasing) {
      eraseAt(canvasPoint);
      return;
    }
    if (session.isOver || inputLocked || mixing) return;
    _playerActed();
    final point = toBoard(canvasPoint);
    _pressPoint = point;
    _dragging = false;
    final slot = _slotAt(point);
    if (slot != null) {
      if (!_mayPick(slot)) {
        _pressPoint = null;
        return;
      }
      _heldSlot = slot;
      if (selectedSlot != slot) feedback.play(SoundKind.select);
      _select(slot);
    } else {
      final column = _columnAt(point);
      _showLanding(column != null && _mayTap(column) ? column : null);
    }
  }

  /// A column tap drops the selected letter; in the tutorial that has to be
  /// the pointed-out letter.
  bool _mayTap(int column) =>
      _mayDrop(column) && (guidePhase == null || selectedSlot == _guideSlot);

  void _select(int slot) {
    selectedSlot = slot;
    if (guidePhase == GuidePhase.pickLetter && slot == _guideSlot) {
      guidePhase = GuidePhase.pickColumn;
      notify();
    }
    _styleTray();
  }

  @override
  void pointerMove(Vector2 canvasPoint) {
    final press = _pressPoint;
    if (press == null || session.isOver) return;
    final point = toBoard(canvasPoint);
    final slot = _heldSlot;
    if (slot == null) {
      final column = _columnAt(point);
      _showLanding(column != null && _mayTap(column) ? column : null);
      return;
    }
    if (!_dragging && point.distanceTo(press) < board.cell * 0.2) return;
    _dragging = true;
    board.tileFor(game.tray[slot])
      ?..snapTo(_heldTileCenter(point))
      ..priority = 5;
    _showLanding(_dragColumnAt(point));
  }

  @override
  void pointerUp(Vector2 canvasPoint) {
    if (_pressPoint == null) return;
    final point = toBoard(canvasPoint);
    final slot = _heldSlot;
    final wasDragging = _dragging;
    final dragColumn = slot != null && wasDragging
        ? _dragColumnAt(point)
        : null;
    final tapColumn = slot == null ? _columnAt(point) : null;
    _reset();
    if (session.isOver) return;

    if (tapColumn != null) {
      if (_mayTap(tapColumn)) dropSelected(tapColumn);
    } else if (dragColumn != null) {
      _drop(slot!, dragColumn, released: true);
    } else if (wasDragging) {
      board.tileFor(game.tray[slot!])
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
    _showLanding(null);
  }

  /// Drops the selected tray letter into [column], if there is room.
  void dropSelected(int column) => _drop(selectedSlot, column, released: false);

  /// Makes tray letter [slot] the selected one, as a tap on it does.
  void selectSlot(int slot) => _select(slot);

  /// Shows where a letter dropped into [column] would land; null shows
  /// nothing.
  void showLanding(int? column) => _showLanding(column);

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
        ..beckon = false
        ..priority = 0;
    }

    markInteracted();
    _playerActed();
    _hint = null;
    if (guidePhase != null) guidePhase = GuidePhase.watching;
    board.hintCells = const {};
    play(events);
    if (placed.isWild) {
      // The wild letter was an extra one: the tray closes up again.
      if (selectedSlot >= game.tray.length) selectedSlot = 0;
      _settleTray();
      onJokerUsed?.call(JokerKind.wild);
    } else if (!events.any((event) => event is TrayDealt)) {
      // After a "continue" the whole tray is new; that is shown when its
      // turn comes in the animation.
      board.addTile(game.tray[slot], slotCenter(slot)).appear();
      _shownTray = [...game.tray];
    }
    _styleTray();
    notify();
  }

  @override
  void onTrayDealt(TrayDealt event) {
    enqueue(() {
      for (final tile in _shownTray) {
        if (session.board.occupiedCells.every(
          (cell) => session.board.tileAt(cell)!.id != tile.id,
        )) {
          board.removeTile(tile);
        }
      }
      for (var slot = 0; slot < event.tiles.length; slot++) {
        board.ensureTile(event.tiles[slot], slotCenter(slot))
          ..snapTo(slotCenter(slot))
          ..appear();
      }
      _shownTray = [...event.tiles];
      selectedSlot = 0;
      _styleTray();
      return 0.2;
    });
  }

  @override
  void onMixStarted() {
    _playerActed();
    _hint = null;
    board.hintCells = const {};
  }

  /// The exchanged tray letter bursts and the new one grows in its slot.
  @override
  void onHandLetterSwapped(HandLetterSwapped event) {
    enqueue(() {
      board.release(event.before)?.pop(Pace.burst);
      final slot = game.tray.indexWhere((tile) => tile.id == event.after.id);
      if (slot >= 0) {
        board.ensureTile(event.after, slotCenter(slot))
          ..snapTo(slotCenter(slot))
          ..appear();
      }
      _shownTray = [...game.tray];
      _styleTray();
      return 0.2;
    });
  }

  /// Takes a lost level back into play, if the rules still allow it.
  bool continueAfterLoss() {
    final level = game;
    if (level is! LevelGame || !level.canContinue) return false;
    final events = level.continueAfterLoss();
    reopen();
    _playerActed();
    play(events);
    return true;
  }

  @override
  void onSettled() {
    if (guidePhase == GuidePhase.watching) {
      guidePhase = GuidePhase.lesson;
    }
    _styleTray();
  }

  /// Moves on from the lesson on screen to the next guided move, or ends
  /// the tutorial after the last one.
  void continueTutorial() {
    if (guidePhase != GuidePhase.lesson) return;
    feedback.buzz(HapticStrength.light);
    if (guideIndex + 1 < tutorial!.steps.length) {
      guideIndex++;
      guidePhase = selectedSlot == _guideSlot
          ? GuidePhase.pickColumn
          : GuidePhase.pickLetter;
    } else {
      guidePhase = null;
    }
    _styleTray();
    notify();
  }
}
