import '../board.dart';
import '../cell.dart';
import '../dictionary.dart';
import '../level.dart';
import '../mixer.dart';
import '../modes/level_game.dart';
import '../resolver.dart';
import '../rng.dart';

/// Every run of two or more letters that occurs inside a word: what the bot
/// takes for "this could become a word".
class FragmentIndex {
  FragmentIndex(Dictionary dictionary) {
    for (final word in dictionary.words) {
      for (var from = 0; from < word.length; from++) {
        for (var to = from + 2; to <= word.length; to++) {
          _fragments.add(word.substring(from, to));
        }
      }
    }
  }

  final Set<String> _fragments = {};

  bool contains(String letters) => _fragments.contains(letters);
}

class BotOutcome {
  const BotOutcome({
    required this.won,
    required this.moves,
    required this.score,
    required this.words,
  });

  final bool won;
  final int moves;
  final int score;
  final int words;
}

/// The bot the level numbers are tuned against.
///
/// Each turn it looks at every tray letter in every column. A move that
/// scores is noticed with probability [notice] (0.4: a casual player, 0.8:
/// a careful one). Of the moves it notices it plays the one worth most for
/// the level's goal; when it notices none it sets a word up: it puts a
/// letter where it extends the longest run that occurs inside some word,
/// preferring low columns. It never uses "continue".
///
/// Told to, it also uses the Mixer and the jokers: when it notices no
/// scoring move and the board has two rows or less of room left. It takes
/// the free mix first, then a hint, a wild letter and an eraser, and the
/// mixes that cost an ad last. It looks at a joker with care: the wild
/// letter goes where it scores most, and the eraser takes the letter whose
/// going clears most or opens most words.
class LevelBot {
  LevelBot(this.fragments, {this.notice = 0.4, this.moveCap = 250});

  final FragmentIndex fragments;
  final double notice;

  /// A game that takes longer counts as lost.
  final int moveCap;

  /// Plays [game] to its end. With [mixes] the bot may mix the board that
  /// many times; [onMix] hears of every try, with null for a mix that
  /// would not have helped. [mixCandidates] is for trying another setting
  /// of [GameConfig.mixCandidates]. [hints], [wilds] and [erasers] are the
  /// jokers it holds; the game lets it use two.
  BotOutcome play(
    LevelGame game,
    SeededRng rng, {
    int mixes = 0,
    int? mixCandidates,
    int hints = 0,
    int wilds = 0,
    int erasers = 0,
    void Function(MixPlan? plan)? onMix,
  }) {
    var mixesLeft = mixes;
    var hintsLeft = hints;
    var wildsLeft = wilds;
    var erasersLeft = erasers;
    int? triedMixAt;

    bool mix() {
      if (mixesLeft == 0 || triedMixAt == game.moves || !game.canMix) {
        return false;
      }
      triedMixAt = game.moves;
      final plan = game.planMix(candidates: mixCandidates);
      onMix?.call(plan);
      if (plan == null) return false;
      game.applyMix(plan);
      mixesLeft--;
      return true;
    }

    final level = game.level;
    final wantsObstacles = level.hasObstacleGoal;
    LongWordsGoal? longGoal;
    for (final goal in level.goals) {
      if (goal is LongWordsGoal) longGoal ??= goal;
    }

    while (!game.isOver && game.moves < moveCap) {
      final board = game.board;
      final options = [
        for (var slot = 0; slot < game.tray.length; slot++)
          for (var col = 0; col < board.width; col++)
            if (game.canDrop(col)) (slot, col),
      ];
      final crowded = board.emptyCount <= 6;
      final longPending =
          longGoal != null &&
          game.wordsOfLength(longGoal.minLen) < longGoal.count;

      (int, int)? best;
      var bestValue = 0;
      final noticed = <(int, int)>{};
      for (final option in options) {
        final outcome = game.preview(option.$1, option.$2)!;
        if (outcome.score <= 0 || rng.nextDouble() >= notice) continue;
        var value = outcome.score;
        if (wantsObstacles) value += 40 * outcome.obstaclesCleared;
        if (longPending) {
          for (final word in outcome.words) {
            value += word.runes.length >= longGoal.minLen
                ? 60
                : (crowded ? 0 : -30);
          }
        }
        noticed.add(option);
        // Ties go to the later option, as in the original measurements.
        if (best == null || value >= bestValue) {
          best = option;
          bestValue = value;
        }
      }

      if (best != null && (bestValue > 0 || crowded)) {
        game.drop(best.$1, best.$2);
        continue;
      }

      if (board.emptyCount <= 2 * board.width) {
        if (game.mixCost == MixCost.free && mix()) continue;
        if (hintsLeft > 0) {
          final move = game.takeHint();
          if (move != null) {
            hintsLeft--;
            game.drop(move.slot, move.col);
            continue;
          }
        }
        if (wildsLeft > 0 && game.offerWild().isNotEmpty) {
          final slot = game.tray.length - 1;
          int? column;
          var most = 0;
          for (var col = 0; col < board.width; col++) {
            final score = game.preview(slot, col)?.score ?? 0;
            if (score > most) {
              column = col;
              most = score;
            }
          }
          if (column != null) {
            wildsLeft--;
            game.drop(slot, column);
            continue;
          }
          game.withdrawWild();
        }
        if (erasersLeft > 0 && game.canUseJoker) {
          final cell = _eraserTarget(game);
          if (cell != null) {
            erasersLeft--;
            game.erase(cell);
            continue;
          }
        }
        if (mix()) continue;
      }

      final unnoticed = [
        for (final option in options)
          if (!noticed.contains(option)) option,
      ];
      final pool = unnoticed.isEmpty ? options : unnoticed;
      (int, int)? chosen;
      var chosenValue = double.negativeInfinity;
      for (final option in pool) {
        final value =
            _setupValue(game, option.$1, option.$2, wantsObstacles) +
            rng.nextDouble() * 0.5;
        if (value > chosenValue) {
          chosen = option;
          chosenValue = value;
        }
      }
      game.drop(chosen!.$1, chosen.$2);
    }
    return BotOutcome(
      won: game.isWon,
      moves: game.moves,
      score: game.score,
      words: game.words.length,
    );
  }

  /// The letter the eraser should take: the one whose going clears most,
  /// or else opens most words for the tray; on a board with a row or less
  /// of room, failing both, the top of the tallest column.
  Cell? _eraserTarget(LevelGame game) {
    final board = game.board;
    Cell? best;
    var bestValue = 0;
    Cell? highest;
    for (final cell in board.occupiedCells) {
      if (!game.canErase(cell)) continue;
      if (highest == null || cell.row < highest.row) highest = cell;
      final after = board.copy()..removeTile(cell);
      after.applyGravity();
      var value = 1000 * resolveBoard(after, game.finder, game.language).score;
      for (final tile in game.tray) {
        for (var col = 0; col < after.width; col++) {
          final outcome = previewDrop(
            after,
            col,
            tile,
            game.finder,
            game.language,
          );
          if (outcome != null && outcome.score > 0) value++;
        }
      }
      if (value > bestValue) {
        best = cell;
        bestValue = value;
      }
    }
    if (best != null) return best;
    return board.emptyCount <= board.width ? highest : null;
  }

  double _setupValue(LevelGame game, int slot, int col, bool wantsObstacles) {
    final board = game.board;
    final letter = game.tray[slot].letter;
    final row = board.landingRow(col)!;

    var from = col;
    while (board.letterAt(from - 1, row) != null) {
      from--;
    }
    var to = col;
    while (board.letterAt(to + 1, row) != null) {
      to++;
    }
    final line = [
      for (var c = from; c <= to; c++)
        c == col ? letter : board.letterAt(c, row)!,
    ];
    var across = 1;
    for (var i = 0; i <= col - from; i++) {
      for (var j = col - from; j < line.length; j++) {
        final length = j - i + 1;
        if (length > across &&
            fragments.contains(line.sublist(i, j + 1).join())) {
          across = length;
        }
      }
    }

    final stack = StringBuffer(letter);
    var down = 1;
    var length = 1;
    for (var r = row + 1; r < board.height; r++) {
      final below = board.letterAt(col, r);
      if (below == null) break;
      stack.write(below);
      length++;
      if (fragments.contains(stack.toString())) down = length;
    }

    var beside = 0.0;
    if (wantsObstacles) {
      for (final (dCol, dRow) in const [(1, 0), (-1, 0), (0, 1)]) {
        if (_isObstacle(board, col + dCol, row + dRow)) beside = 0.8;
      }
    }
    return across + down + beside - 0.35 * (board.height - 1 - row);
  }

  static bool _isObstacle(Board board, int col, int row) {
    if (col < 0 || col >= board.width || row < 0 || row >= board.height) {
      return false;
    }
    final tile = board.at(col, row);
    return tile != null && !tile.isReadable;
  }
}
