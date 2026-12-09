import 'dart:math' as math;

import '../board.dart';
import '../cell.dart';
import '../config.dart';
import '../events.dart';
import '../resolver.dart';
import '../rules.dart';
import '../tile.dart';
import 'game_session.dart';

/// The letter currently falling.
class FallingPiece {
  FallingPiece(this.tile, this.col, this.row);

  final Tile tile;
  int col;
  int row;

  Cell get cell => Cell(col, row);
}

/// The endless mode: one letter at a time falls from the top; the
/// player steers it sideways and may drop it at once. When it lands, words
/// clear on their own and chains continue. The fall speeds up stage by
/// stage as words are cleared, and eases off while the stack is close to
/// the top.
///
/// Time is not kept here: the caller invokes [tick] every [fallIntervalMs].
class RealtimeGame extends GameSession {
  RealtimeGame({
    required super.language,
    required super.dictionary,
    required super.seed,
    super.rules = GameRules.endless,
  }) {
    for (var i = 0; i < rules.previewCount; i++) {
      _upcoming.add(_dealTile());
    }
    _spawn();
  }

  final List<Tile> _upcoming = [];
  FallingPiece? _piece;

  /// Null only once the game is over.
  FallingPiece? get piece => _piece;

  /// Letters that will fall next, soonest first.
  List<Tile> get upcoming => List.unmodifiable(_upcoming);

  int get spawnCol => board.width ~/ 2;

  bool _continued = false;

  /// True once the one "continue" of this game has been used.
  bool get continued => _continued;

  bool get canContinue => isOver && !_continued;

  /// The stage, starting at 1; it rises with every
  /// [GameRules.wordsPerLevel] cleared words.
  int get stage => words.length ~/ rules.wordsPerLevel + 1;

  /// Speed level, starting at 0.
  int get level => stage - 1;

  /// Words still to clear before the next stage.
  int get wordsToNextStage =>
      rules.wordsPerLevel - words.length % rules.wordsPerLevel;

  /// Milliseconds per row for the current stage, before any slowdown.
  int get stageFallIntervalMs =>
      math.max(rules.minFallMs, rules.startFallMs - level * rules.fallStepMs);

  /// True while some column is within [GameRules.dangerRows] cells of the
  /// top.
  bool get inDanger {
    for (var col = 0; col < board.width; col++) {
      if (board.columnHeight(col) >= board.height - rules.dangerRows) {
        return true;
      }
    }
    return false;
  }

  /// Milliseconds the piece takes to fall one row: the stage's pace, slowed
  /// down while the stack is close to the top.
  int get fallIntervalMs => inDanger
      ? (stageFallIntervalMs * rules.dangerSlowdown).round()
      : stageFallIntervalMs;

  @override
  double get scoreMultiplier =>
      math.min(rules.maxScoreMultiplier, 1 + rules.stageScoreBonus * level);

  /// Chance of a helpful letter at the current stage.
  double get assistChance => math.max(
    math.min(rules.assistChance, rules.minAssistChance),
    rules.assistChance - rules.assistStepPerStage * level,
  );

  /// Takes a lost game back into play, once: the top letters of every
  /// column go and a new letter starts to fall.
  List<GameEvent> continueAfterLoss() {
    if (!canContinue) return const [];
    _continued = true;
    resume();
    final events = makeRoom(perColumn: GameConfig.continueTilesPerColumn);
    if (!_spawn()) events.add(end(GameOverReason.columnOverflow));
    return events;
  }

  /// The columns where the falling letter or one of the next ones would
  /// complete a word.
  @override
  int countMixOpenings(Board arranged) {
    final columns = <int>{};
    dropOpenings(arranged, [
      if (_piece != null) _piece!.tile,
      ..._upcoming,
    ]).values.forEach(columns.addAll);
    return columns.length;
  }

  /// The falling letter stays as it is; the next one to fall can go.
  @override
  List<Tile> get mixHand => upcoming;

  @override
  void replaceInHand(int index, Tile tile) => _upcoming[index] = tile;

  /// The wild letter joker: the falling letter becomes a wild letter; the
  /// letter it was is gone. Empty when no joker may be used or the falling
  /// letter is wild already.
  List<GameEvent> turnPieceWild() {
    final piece = _piece;
    if (piece == null || !canUseWild || piece.tile.isWild) return const [];
    final wild = newTile('', TileKind.wild);
    _piece = FallingPiece(wild, piece.col, piece.row);
    countWild();
    return [PieceTurnedWild(piece.tile, wild)];
  }

  /// The columns the falling letter can still be steered into.
  List<int> get reachableColumns {
    final piece = _piece;
    if (piece == null) return const [];
    var from = piece.col;
    while (from > 0 && board.isEmptyAt(Cell(from - 1, piece.row))) {
      from--;
    }
    var to = piece.col;
    while (to < board.width - 1 && board.isEmptyAt(Cell(to + 1, piece.row))) {
      to++;
    }
    return [for (var col = from; col <= to; col++) col];
  }

  /// The hint joker: the column, of those the falling letter can reach,
  /// where it makes the longest word (the one that scores most on a tie).
  /// Null, and nothing is used, when no joker may be used or the letter
  /// makes no word anywhere.
  int? takeHint() {
    final piece = _piece;
    if (piece == null || !canUseJoker) return null;
    int? best;
    var bestLength = 0;
    var bestScore = 0;
    for (final col in reachableColumns) {
      final outcome = previewDrop(board, col, piece.tile, finder, language);
      if (outcome == null || outcome.chains == 0) continue;
      if (outcome.words.any(dictionary.isHidden)) continue;
      var longest = 0;
      for (final word in outcome.words) {
        if (word.length > longest) longest = word.length;
      }
      if (best == null ||
          longest > bestLength ||
          (longest == bestLength && outcome.score > bestScore)) {
        best = col;
        bestLength = longest;
        bestScore = outcome.score;
      }
    }
    if (best != null) countJoker();
    return best;
  }

  /// Moves the piece one column left (-1) or right (+1). Returns false when a
  /// wall or a tile is in the way.
  bool move(int direction) {
    final piece = _piece;
    if (piece == null || isOver) return false;
    final target = Cell(piece.col + direction.sign, piece.row);
    if (!board.contains(target) || !board.isEmptyAt(target)) return false;
    piece.col = target.col;
    return true;
  }

  /// Moves the piece towards [col] as far as it can get. Returns true if it
  /// moved at all.
  bool moveTowards(int col) {
    final piece = _piece;
    if (piece == null) return false;
    var moved = false;
    while (piece.col != col && move(col - piece.col)) {
      moved = true;
    }
    return moved;
  }

  /// The row the piece would land in if dropped now.
  int? get landingRow {
    final piece = _piece;
    if (piece == null) return null;
    return board.landingRowFrom(piece.col, piece.row);
  }

  /// Advances time by one step: the piece falls one row, or lands if it
  /// cannot. Returns events only when it lands.
  List<GameEvent> tick() {
    final piece = _piece;
    if (piece == null || isOver) return const [];
    final below = Cell(piece.col, piece.row + 1);
    if (board.contains(below) && board.isEmptyAt(below)) {
      piece.row++;
      return const [];
    }
    return _land(piece);
  }

  /// Drops the piece straight down and lands it.
  List<GameEvent> hardDrop() {
    final piece = _piece;
    if (piece == null || isOver) return const [];
    piece.row = board.landingRowFrom(piece.col, piece.row)!;
    return _land(piece);
  }

  List<GameEvent> _land(FallingPiece piece) {
    board.setTile(piece.cell, piece.tile);
    _piece = null;
    countMove();
    final events = <GameEvent>[TilePlaced(piece.tile, piece.cell), ...settle()];
    if (!_spawn()) events.add(end(GameOverReason.columnOverflow));
    return events;
  }

  bool _spawn() {
    final cell = Cell(spawnCol, 0);
    if (!board.isEmptyAt(cell)) return false;
    _piece = FallingPiece(_upcoming.removeAt(0), cell.col, cell.row);
    _upcoming.add(_dealTile());
    return true;
  }

  Tile _dealTile() => newTile(
    generator.nextFor(
      board,
      finder,
      assistChance: assistChance,
      crowdedBoardAssist: rules.crowdedBoardAssist,
      hand: [
        if (_piece != null) _piece!.tile.letter,
        for (final tile in _upcoming) tile.letter,
      ],
    ),
  );
}
