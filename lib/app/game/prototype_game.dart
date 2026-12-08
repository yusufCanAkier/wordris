import 'dart:collection';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/scheduler.dart';
import 'package:wordris_core/wordris_core.dart';

import '../theme.dart';
import 'board_component.dart';
import 'popup_text.dart';
import 'tile_component.dart';

/// One queued piece of animation. [start] kicks it off and returns how long
/// to wait before the next step.
typedef AnimationStep = double Function();

/// What the three mechanic prototypes share on screen: the board, the tile
/// components, and playing back the rule events as animation.
///
/// The rules ([session]) change state at once; this class shows the change
/// step by step. Pointer input arrives from the surrounding widget through
/// the `pointer*` methods, in canvas coordinates.
abstract class PrototypeGame extends FlameGame {
  PrototypeGame(this.session);

  final GameSession session;

  /// Bumped whenever something the Flutter widgets show has changed.
  final ValueNotifier<int> revision = ValueNotifier(0);

  /// Score as far as the animation has got; trails [GameSession.score] while
  /// a chain is still playing.
  int displayedScore = 0;

  /// The most recent cleared word and what it scored.
  String? lastWord;
  int lastWordScore = 0;

  /// True once the game is over and the last animation has played.
  bool finished = false;

  /// True once the player has made a move; the screen hides the hint then.
  bool hasInteracted = false;

  late final BoardComponent board;

  final Queue<AnimationStep> _steps = Queue();
  double _wait = 0;

  /// Room above and below the grid, in cells, for tiles that are not on the
  /// grid yet.
  double get topCells => 1.1;
  double get bottomCells => 0.2;

  /// True while queued animation is still playing.
  bool get busy => _steps.isNotEmpty || _wait > 0;

  @override
  Color backgroundColor() => WordrisColors.background;

  @override
  Future<void> onLoad() async {
    board = BoardComponent(
      columns: session.board.width,
      rows: session.board.height,
      language: session.language,
    );
    add(board);
    _layout();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _layout();
  }

  void _layout() {
    const margin = 10.0;
    final columns = session.board.width;
    final rows = session.board.height;
    final cellsHigh = rows + topCells + bottomCells;
    final cell = math
        .min(
          (size.x - 2 * margin) / (columns + 0.3),
          (size.y - 2 * margin) / cellsHigh,
        )
        .clamp(12.0, 96.0);
    final spareHeight = math.max(0.0, size.y - 2 * margin - cellsHigh * cell);
    board.layout(
      Vector2(
        (size.x - columns * cell) / 2,
        margin + topCells * cell + spareHeight / 2,
      ),
      cell,
    );
    _finishAnimations();
    arrange();
  }

  /// Puts every tile where the rules say it is, without animation.
  /// Subclasses add the tiles that are off the grid.
  @mustCallSuper
  void arrange() {
    for (final cell in session.board.occupiedCells) {
      final center = board.centerOf(cell);
      board.ensureTile(session.board.tileAt(cell)!, center)
        ..snapTo(center)
        ..look = TileLook.normal;
    }
    _updateDanger();
  }

  /// Called when queued animation has finished and the screen matches the
  /// rules again.
  void onSettled() {}

  /// Called for a rejected word; only tap-select produces these.
  void onWordRejected(WordRejected event) {}

  /// Where a tile that enters the grid starts its fall when it has no
  /// component yet.
  Vector2 entryPoint(TilePlaced event) =>
      board.centerAt(event.cell.col.toDouble(), -0.75);

  void pointerDown(Vector2 canvasPoint) {}
  void pointerMove(Vector2 canvasPoint) {}
  void pointerUp(Vector2 canvasPoint) {}
  void pointerCancel() {}

  /// Board coordinates of a canvas point.
  Vector2 toBoard(Vector2 canvasPoint) => canvasPoint - board.position;

  /// Tells the surrounding widgets to rebuild.
  void notify() {
    // A resize reaches the game while Flutter is laying out; widgets cannot
    // be marked dirty then, so the rebuild waits for the frame to end.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => revision.value++);
    } else {
      revision.value++;
    }
  }

  void markInteracted() {
    if (hasInteracted) return;
    hasInteracted = true;
    notify();
  }

  /// Queues the animation for [events], in order.
  void play(List<GameEvent> events) {
    for (final event in events) {
      switch (event) {
        case TilePlaced():
          _queueFall([event]);
        case TilesRained():
          _queueFall(event.tiles);
        case WordsCleared():
          _queueClear(event);
        case TilesFell():
          _queueGravity(event);
        case WordRejected():
          onWordRejected(event);
        case GameEnded():
          enqueue(() => 0.5);
          enqueue(() {
            finished = true;
            notify();
            return 0;
          });
      }
    }
  }

  /// Adds a custom step after everything queued so far.
  void enqueue(AnimationStep step) => _steps.add(step);

  void _queueFall(List<TilePlaced> placements) {
    enqueue(() {
      var longest = 0.0;
      for (final placement in placements) {
        final target = board.centerOf(placement.cell);
        final tile = board.ensureTile(placement.tile, entryPoint(placement))
          ..look = TileLook.normal
          ..baseScale = 1;
        final rowsToFall = (target.y - tile.position.y).abs() / board.cell;
        final duration = (0.06 + 0.035 * rowsToFall).clamp(0.06, 0.32);
        tile.moveTo(target, duration: duration);
        longest = math.max(longest, duration);
      }
      return longest;
    });
    enqueue(() {
      for (final placement in placements) {
        board.tileFor(placement.tile)?.bump();
      }
      _updateDanger();
      return 0.05;
    });
  }

  void _queueClear(WordsCleared event) {
    enqueue(() {
      for (final tile in event.removed) {
        board.tileFor(tile)?.look = TileLook.matched;
      }
      for (final word in event.words) {
        final center =
            word.cells.map(board.centerOf).reduce((a, b) => a + b) /
            word.cells.length.toDouble();
        board.add(
          PopupText(
            '${word.word}  +${word.score}',
            center: center,
            fontSize: board.cell * 0.42,
            rise: board.cell * 0.9,
          ),
        );
        lastWord = word.word;
        lastWordScore = word.score;
      }
      if (event.chain > 1) {
        board.add(
          PopupText(
            'Zincir x${event.chain}!',
            center: Vector2(board.size.x / 2, board.size.y * 0.3),
            fontSize: board.cell * 0.6,
            color: WordrisColors.accent,
            lifetime: 1.2,
            rise: board.cell * 0.6,
          ),
        );
      }
      notify();
      return 0.32;
    });
    enqueue(() {
      for (final tile in event.removed) {
        board.release(tile)?.pop(0.2);
      }
      displayedScore += event.score;
      notify();
      return 0.2;
    });
  }

  void _queueGravity(TilesFell event) {
    enqueue(() {
      var longest = 0.0;
      for (final move in event.moves) {
        final rows = (move.to.row - move.from.row).abs();
        final duration = 0.08 + 0.035 * rows;
        board
            .tileFor(move.tile)
            ?.moveTo(
              board.centerOf(move.to),
              duration: duration,
              curve: Curves.easeIn,
            );
        longest = math.max(longest, duration);
      }
      return longest;
    });
    enqueue(() {
      for (final move in event.moves) {
        board.tileFor(move.tile)?.bump();
      }
      return 0.05;
    });
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!busy) return;
    _wait -= dt;
    while (_wait <= 0 && _steps.isNotEmpty) {
      _wait += _steps.removeFirst()();
    }
    if (_wait <= 0 && _steps.isEmpty) {
      _wait = 0;
      _settle();
    }
  }

  /// Runs every queued step at once, e.g. before a resize re-lays the board.
  void _finishAnimations() {
    if (!busy) return;
    while (_steps.isNotEmpty) {
      _steps.removeFirst()();
    }
    _wait = 0;
    _settle();
  }

  void _settle() {
    displayedScore = session.score;
    _updateDanger();
    onSettled();
    notify();
  }

  void _updateDanger() {
    final grid = session.board;
    var tallest = 0;
    for (var col = 0; col < grid.width; col++) {
      tallest = math.max(tallest, grid.columnHeight(col));
    }
    board.danger = tallest >= grid.height - 1;
  }
}
