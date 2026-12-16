import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flame/game.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/scheduler.dart';
import 'package:wordris_core/wordris_core.dart';

import '../feedback/game_feedback.dart';
import '../l10n/texts.dart';
import '../feedback/haptics.dart';
import '../feedback/sound.dart';
import '../score_display.dart';
import '../theme.dart';
import 'board_component.dart';
import 'effects.dart';
import 'tile_component.dart';

/// One queued piece of animation. [start] kicks it off and returns how long
/// to wait before the next step.
typedef AnimationStep = double Function();

/// How long the shared animations take, in seconds. Short on purpose: the
/// player should never wait for the board.
abstract final class Pace {
  static double fall(double rows) => (0.04 + 0.022 * rows).clamp(0.05, 0.2);
  static const land = 0.03;

  /// The word stands framed for this long before it bursts: the moment that
  /// shows what counted.
  static const wordShown = 0.3;
  static const letterStagger = 0.04;
  static const burst = 0.14;
  static double gravity(int rows) => 0.05 + 0.025 * rows;
  static const gameOverPause = 0.35;
}

/// What the three game modes share on screen: the board, the tile
/// components, and playing back the rule events as animation, sound and
/// vibration.
///
/// The rules ([session]) change state at once; this class shows the change
/// step by step. Pointer input arrives from the surrounding widget through
/// the `pointer*` methods, in canvas coordinates.
abstract class PrototypeGame extends FlameGame {
  PrototypeGame(this.session, {required this.feedback});

  final GameSession session;
  final GameFeedback feedback;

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

  /// True once the goals of a level are met and that has been shown.
  bool won = false;

  /// True once the player has made a move; the screen hides the hint then.
  bool hasInteracted = false;

  late final BoardComponent board;
  final TableComponent _table = TableComponent();

  /// True once [board] exists and has its place on the canvas.
  bool laidOut = false;

  final Queue<AnimationStep> _steps = Queue();
  double _wait = 0;

  final Vector2 _boardOrigin = Vector2.zero();
  double _shakeTime = 0;
  double _shakeStrength = 0;
  WordBanner? _banner;

  /// Room above and below the grid, in cells, for tiles that are not on the
  /// grid yet.
  double get topCells => 0.35;
  double get bottomCells => 0.2;

  /// How far down the grid the found word is announced, as a share of the
  /// grid's height.
  double get bannerHeight => 0.3;

  /// True while queued animation is still playing.
  bool get busy => _steps.isNotEmpty || _wait > 0;

  @override
  Color backgroundColor() => WordrisColors.ground;

  @override
  Future<void> onLoad() async {
    board = BoardComponent(
      columns: session.board.width,
      rows: session.board.height,
      language: session.language,
    );
    add(_table);
    add(board);
    _layout();
  }

  final Vector2 _laidOutSize = Vector2.zero();

  // The game widget reports its size every time it is rebuilt, which is
  // whenever [notify] is called; the board is only laid out again when the
  // size has changed, or an animation in progress would be cut short.
  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded && size != _laidOutSize) _layout();
  }

  void _layout() {
    _laidOutSize.setFrom(size);
    _table.size.setFrom(size);
    const margin = 6.0;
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
    _boardOrigin.setValues(
      (size.x - columns * cell) / 2,
      margin + topCells * cell + spareHeight / 2,
    );
    board.layout(_boardOrigin, cell);
    laidOut = true;
    _finishAnimations();
    arrange();
    // Widgets laid over the canvas follow the board.
    notify();
  }

  /// Puts every tile where the rules say it is, without animation.
  /// Subclasses add the tiles that are off the grid.
  @mustCallSuper
  void arrange() {
    for (final cell in session.board.occupiedCells) {
      final center = board.centerOf(cell);
      final tile = session.board.tileAt(cell)!;
      board.ensureTile(tile, center)
        ..snapTo(center)
        ..kind = tile.kind
        ..look = TileLook.normal;
    }
    _updateDanger();
  }

  /// Called when queued animation has finished and the screen matches the
  /// rules again.
  void onSettled() {}

  /// Called for a rejected word; only the bonus mode produces these.
  void onWordRejected(WordRejected event) {}

  /// Called when the tray has been dealt afresh; only the turn-based modes
  /// have one.
  void onTrayDealt(TrayDealt event) {}

  /// Where a tile that enters the grid starts its fall when it has no
  /// component yet.
  Vector2 entryPoint(TilePlaced event) =>
      board.centerAt(event.cell.col.toDouble(), -0.75);

  void pointerDown(Vector2 canvasPoint) {}
  void pointerMove(Vector2 canvasPoint) {}
  void pointerUp(Vector2 canvasPoint) {}
  void pointerCancel() {}

  /// Board coordinates of a canvas point.
  Vector2 toBoard(Vector2 canvasPoint) => canvasPoint - _boardOrigin;

  /// Canvas coordinates of a board point.
  Vector2 toCanvas(Vector2 boardPoint) => boardPoint + _boardOrigin;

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

  /// Queues the animation for the [events] of one move, in order.
  void play(List<GameEvent> events) {
    // The rules have already booked the move, so the streak is current.
    var streak = session.streak;
    for (final event in events) {
      switch (event) {
        case TilePlaced():
          _queueFall([event]);
        case TilesRained():
          _queueFall(event.tiles);
        case WordsCleared():
          _queueClear(event, streak: event.chain == 1 ? streak : 0);
          streak = 0;
        case TilesFell():
          _queueGravity(event);
        case WordRejected():
          onWordRejected(event);
        case ObstaclesHit():
          _queueObstacleHits(event);
        case TilesRemoved():
          _queueRemoval(event);
        case TrayDealt():
          onTrayDealt(event);
        case TilesMixed():
          _queueMix(event);
        case HandLetterSwapped():
          onHandLetterSwapped(event);
        case TileErased():
          _queueErase(event);
        case WildOffered() || WildWithdrawn() || PieceTurnedWild():
          // Shown at once by the view that asked for it.
          break;
        case WordsRanOut():
          // The screen offers a mix once the word has played out.
          enqueue(() {
            notify();
            return 0;
          });
        case GoalsCompleted():
          enqueue(() => Pace.gameOverPause);
          enqueue(() {
            finished = true;
            won = true;
            feedback
              ..play(SoundKind.streak, step: 3)
              ..buzz(HapticStrength.heavy);
            notify();
            return 0;
          });
        case GameEnded():
          enqueue(() => Pace.gameOverPause);
          enqueue(() {
            finished = true;
            // A bonus round just ends; anything else is a defeat.
            if (event.reason == GameOverReason.boardFull ||
                event.reason == GameOverReason.columnOverflow) {
              feedback
                ..play(SoundKind.gameOver)
                ..buzz(HapticStrength.heavy);
            }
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
        final duration = Pace.fall(rowsToFall);
        tile.moveTo(target, duration: duration);
        longest = math.max(longest, duration);
      }
      return longest;
    });
    enqueue(() {
      for (final placement in placements) {
        board.tileFor(placement.tile)?.bump();
        board.add(
          Burst(
            center:
                board.centerOf(placement.cell) + Vector2(0, board.cell * 0.42),
            color: WordrisColors.stoneEdge,
            reach: board.cell * 0.45,
            count: 5,
            lifetime: 0.28,
            particleSize: board.cell * 0.09,
            upwardOnly: true,
          ),
        );
      }
      feedback
        ..play(SoundKind.land)
        ..buzz(HapticStrength.light);
      _updateDanger();
      return Pace.land;
    });
  }

  void _queueClear(WordsCleared event, {required int streak}) {
    final frames = <WordFrame>[];
    enqueue(() {
      var longest = 0;
      for (final word in event.words) {
        longest = math.max(longest, word.cells.length);
        if (word.axis != WordAxis.path) {
          final first = board.centerOf(word.cells.first);
          final last = board.centerOf(word.cells.last);
          final frame = WordFrame(
            bounds: Rect.fromPoints(
              first.toOffset(),
              last.toOffset(),
            ).inflate(board.cell / 2),
            cell: board.cell,
            lifetime: Pace.wordShown + Pace.burst,
          );
          frames.add(frame);
          board.add(frame);
        }
        lastWord = word.word;
        lastWordScore = word.score;
      }
      // Light the letters up in reading order, word by word. A wild
      // letter shows the letter it stands for.
      final tiles = event.removedByCell;
      final lit = <Cell>{};
      for (final word in event.words) {
        final letters = word.word.runes.toList();
        for (var i = 0; i < word.cells.length; i++) {
          if (!lit.add(word.cells[i])) continue;
          final tile = tiles[word.cells[i]]!;
          board.tileFor(tile)
            ?..look = TileLook.matched
            ..standsFor = tile.isWild && i < letters.length
                ? String.fromCharCode(letters[i])
                : null
            ..pulse(delay: i * Pace.letterStagger);
        }
      }

      final String? headline;
      if (event.chain > 1) {
        headline = texts.chain(event.chain);
        _shake(0.25 + 0.1 * event.chain);
        feedback
          ..play(SoundKind.chain, step: event.chain - 1)
          ..buzz(HapticStrength.heavy);
      } else if (streak > 1) {
        headline = texts.streak(streak);
        feedback
          ..play(SoundKind.streak, step: streak - 2)
          ..buzz(HapticStrength.heavy);
      } else {
        headline = null;
        feedback.buzz(HapticStrength.medium);
      }
      feedback.play(SoundKind.word, step: event.chain - 1, letters: longest);
      _showBanner(event, headline);
      notify();
      return Pace.wordShown;
    });
    enqueue(() {
      for (final MapEntry(key: cell, value: tile)
          in event.removedByCell.entries) {
        final component = board.release(tile);
        if (component == null) continue;
        // The letter bursts where the rules had it, even if a slow frame
        // kept its fall from finishing on screen.
        final center = board.centerOf(cell);
        component
          ..snapTo(center)
          ..pop(Pace.burst);
        board.add(
          Burst(
            center: center,
            color: WordrisColors.matched,
            reach: board.cell * 1.1,
            particleSize: board.cell * 0.13,
          ),
        );
      }
      feedback.play(SoundKind.burst, step: event.chain - 1);
      displayedScore += event.score;
      notify();
      return Pace.burst;
    });
  }

  /// Obstacles beside the cleared word crack: a stone goes, ice thins or
  /// frees its letter.
  void _queueObstacleHits(ObstaclesHit event) {
    enqueue(() {
      for (final hit in event.hits) {
        final center = board.centerOf(hit.cell);
        final after = hit.after;
        if (after == null) {
          board.release(hit.before)
            ?..snapTo(center)
            ..pop(Pace.burst);
        } else {
          board.tileFor(hit.before)
            ?..kind = after.kind
            ..pulse();
        }
        board.add(
          Burst(
            center: center,
            color: hit.before.kind == TileKind.stone
                ? WordrisColors.stoneEdge
                : WordrisColors.frost,
            reach: board.cell * 0.8,
            count: 8,
            particleSize: board.cell * 0.11,
          ),
        );
      }
      feedback
        ..play(SoundKind.burst, step: 2)
        ..buzz(HapticStrength.medium);
      notify();
      return Pace.burst;
    });
  }

  /// Tiles leave the board without a word (room made by a "continue").
  void _queueRemoval(TilesRemoved event) {
    enqueue(() {
      for (final MapEntry(key: cell, value: tile) in event.removed.entries) {
        board.release(tile)
          ?..snapTo(board.centerOf(cell))
          ..pop(Pace.burst);
      }
      feedback.play(SoundKind.burst);
      return Pace.burst;
    });
  }

  /// Called when a joker has done its work: the screen takes it out of the
  /// stock.
  void Function(JokerKind kind)? onJokerUsed;

  /// Called when the eraser was pointed at something it cannot take.
  void Function()? onEraseRefused;

  /// True while the eraser waits for a letter to be tapped.
  bool get erasing => _erasing;
  bool _erasing = false;

  /// Starts waiting for the letter the eraser should take. False when no
  /// joker may be used right now.
  bool startErasing() {
    if (_erasing) return true;
    if (busy || finished || !session.canUseJoker) return false;
    pointerCancel();
    _erasing = true;
    board.picking = true;
    onErasingChanged();
    notify();
    return true;
  }

  /// Stops waiting; the eraser was not used.
  void stopErasing() {
    if (!_erasing) return;
    _erasing = false;
    board.picking = false;
    onErasingChanged();
    notify();
  }

  /// Called when the eraser starts or stops waiting for a letter.
  void onErasingChanged() {}

  /// Erases the letter under [canvasPoint], if the eraser can take it. An
  /// obstacle shakes its head and the eraser keeps waiting.
  bool eraseAt(Vector2 canvasPoint) {
    if (!_erasing || busy) return false;
    final cell = board.cellAt(toBoard(canvasPoint));
    final tile = cell == null ? null : session.board.tileAt(cell);
    if (cell == null || tile == null) return false;
    if (!session.canErase(cell)) {
      board.tileFor(tile)?.shake();
      feedback.buzz(HapticStrength.light);
      onEraseRefused?.call();
      return false;
    }
    final events = session.erase(cell);
    if (events.isEmpty) return false;
    _erasing = false;
    board.picking = false;
    play(events);
    onJokerUsed?.call(JokerKind.eraser);
    onErasingChanged();
    notify();
    return true;
  }

  /// The erased letter bursts where it stood.
  void _queueErase(TileErased event) {
    enqueue(() {
      final center = board.centerOf(event.cell);
      board.release(event.tile)
        ?..snapTo(center)
        ..pop(Pace.burst);
      board.add(
        Burst(
          center: center,
          color: WordrisColors.wildEdge,
          reach: board.cell * 0.9,
          count: 8,
          particleSize: board.cell * 0.12,
        ),
      );
      feedback
        ..play(SoundKind.burst)
        ..buzz(HapticStrength.medium);
      return Pace.burst;
    });
  }

  /// True from the moment a mix is carried out until its animation has
  /// played; the board takes no input meanwhile.
  bool get mixing => _mixing;
  bool _mixing = false;

  /// Carries out a mix that was worked out earlier ([GameSession.planMix]).
  /// False when the plan no longer fits the game.
  bool mix(MixPlan plan) {
    final events = session.applyMix(plan);
    if (events.isEmpty) return false;
    _mixing = true;
    pointerCancel();
    onMixStarted();
    play(events);
    enqueue(() {
      _mixing = false;
      return 0;
    });
    notify();
    return true;
  }

  /// Called when a mix starts, before its animation is queued.
  void onMixStarted() {}

  /// Called for a letter of the player's hand that a mix exchanged.
  void onHandLetterSwapped(HandLetterSwapped event) {}

  /// The letters lift off, turn and settle in their new cells.
  void _queueMix(TilesMixed event) {
    enqueue(() {
      for (final move in event.moves) {
        board.tileFor(move.tile)
          ?..look = TileLook.normal
          ..moveTo(
            board.centerOf(move.to),
            duration: GameConfig.mixSeconds * 0.9,
            curve: Curves.easeInOut,
          )
          ..whirl(GameConfig.mixSeconds);
      }
      feedback
        ..play(SoundKind.mix)
        ..buzz(HapticStrength.medium);
      return GameConfig.mixSeconds;
    });
    enqueue(() {
      for (final move in event.moves) {
        board.tileFor(move.tile)
          ?..snapTo(board.centerOf(move.to))
          ..bump();
      }
      feedback.play(SoundKind.land);
      return Pace.land;
    });
  }

  /// Takes a finished game back into play (after a "continue").
  void reopen() {
    finished = false;
    won = false;
    notify();
  }

  void _showBanner(WordsCleared event, String? headline) {
    _banner?.dismiss();
    final banner = WordBanner(
      // A hidden word still scores, but the game does not write it out.
      words: [
        for (final word in event.words)
          if (!session.dictionary.isHidden(word.word)) (word.word, word.axis),
      ],
      points: shownPoints(event.score),
      headline: headline,
      center: Vector2(board.size.x / 2, board.size.y * bannerHeight),
      cell: board.cell,
      maxWidth: board.size.x,
    );
    _banner = banner;
    board.add(banner);
  }

  void _shake(double strength) {
    _shakeTime = 0.3;
    _shakeStrength = strength;
  }

  void _queueGravity(TilesFell event) {
    enqueue(() {
      var longest = 0.0;
      for (final move in event.moves) {
        final rows = (move.to.row - move.from.row).abs();
        final duration = Pace.gravity(rows);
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
      feedback.play(SoundKind.land);
      return Pace.land;
    });
  }

  /// The longest step of game time one frame may take. After a stalled
  /// frame the animation carries on from where it was instead of skipping
  /// ahead, so the player still sees what happened.
  static const maxFrameSeconds = 0.1;

  @override
  void update(double dt) {
    final step = math.min(dt, maxFrameSeconds);
    super.update(step);
    _updateShake(step);
    if (!busy) return;
    _wait -= step;
    while (_wait <= 0 && _steps.isNotEmpty) {
      _wait += _steps.removeFirst()();
    }
    if (_wait <= 0 && _steps.isEmpty) {
      _wait = 0;
      _settle();
    }
  }

  void _updateShake(double dt) {
    if (_shakeTime <= 0) return;
    _shakeTime -= dt;
    if (_shakeTime <= 0) {
      board.position.setFrom(_boardOrigin);
      return;
    }
    final swing = board.cell * 0.08 * _shakeStrength * (_shakeTime / 0.3);
    board.position.setValues(
      _boardOrigin.x + math.sin(_shakeTime * 90) * swing,
      _boardOrigin.y + math.cos(_shakeTime * 70) * swing,
    );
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

  /// False on a board that cannot be lost: no warning is drawn when the
  /// stack is high.
  bool get warnsOfDanger => true;

  void _updateDanger() {
    final grid = session.board;
    var tallest = 0;
    for (var col = 0; col < grid.width; col++) {
      tallest = math.max(tallest, grid.columnHeight(col));
    }
    board.danger = warnsOfDanger && tallest >= grid.height - 1;
  }
}
