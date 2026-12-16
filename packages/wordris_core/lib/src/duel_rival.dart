import 'board.dart';
import 'cell.dart';
import 'config.dart';
import 'letter_generator.dart';
import 'modes/duel_game.dart';
import 'resolver.dart';
import 'rng.dart';
import 'tile.dart';

/// How well a rival plays a duel.
class RivalSkill {
  const RivalSkill({required this.notice, required this.care});

  /// Chance, per move that completes a word, that the rival sees it.
  final double notice;

  /// Chance, per turn, that the rival weighs what its move leaves the
  /// other side: a word the letters left in the tray complete, or one a
  /// new letter may.
  final double care;
}

/// A move in a duel: tray letter [slot] into [col].
class DuelMove {
  const DuelMove(this.slot, this.col);

  final int slot;
  final int col;

  @override
  String toString() => 'DuelMove($slot, $col)';
}

/// The computer's side of a duel.
///
/// Each turn it looks at every tray letter in every column. Of the moves
/// that complete a word it plays the one it gains most by, among those it
/// notices; it never plays for a word the game must not show. With no word
/// to make it sets one up when it is careless, and puts its letter where
/// the other side gets least out of it when it is careful.
///
/// The same seed and the same game give the same moves.
class DuelRival {
  DuelRival(this.skill, {required int seed}) : _rng = SeededRng(seed);

  final RivalSkill skill;
  final SeededRng _rng;

  /// The move for the side whose turn it is; null when there is none.
  DuelMove? choose(DuelGame game) {
    if (game.isOver) return null;
    final board = game.board;
    final tray = game.tray;
    final careful = _rng.nextDouble() < skill.care;

    DuelMove? best;
    var bestValue = double.negativeInfinity;
    // Moves it would rather not make: a word it did not see, or one the
    // game does not show.
    DuelMove? reluctant;
    for (var slot = 0; slot < tray.length; slot++) {
      for (var col = 0; col < board.width; col++) {
        if (!game.canDrop(col)) continue;
        final move = DuelMove(slot, col);
        final cell = Cell(col, board.landingRow(col)!);
        final after = board.copy()..setTile(cell, tray[slot]);
        final scores = game.finder.findThrough(after, cell).isNotEmpty;

        var value = 0.0;
        if (scores) {
          final outcome = resolveBoard(after, game.finder, game.language);
          final shown = !outcome.words.any(game.dictionary.isHidden);
          if (!shown || _rng.nextDouble() >= skill.notice) {
            reluctant ??= move;
            continue;
          }
          value = outcome.score.toDouble();
        } else if (!careful) {
          // Builds towards a word, low on the board; never worth more
          // than the smallest word.
          final fit = LetterGenerator.fitAt(
            tray[slot].letter,
            cell,
            board,
            game.dictionary,
          );
          value = 0.4 * fit - 0.1 * (board.height - 1 - cell.row);
        }
        if (careful) value -= _threat(game, after, slot);
        value += _rng.nextDouble() * 0.5;
        if (value > bestValue) {
          best = move;
          bestValue = value;
        }
      }
    }
    return best ?? reluctant;
  }

  /// What the other side can be expected to gain on [after], the board as
  /// the move leaves it: the best word a letter left in the tray completes,
  /// or else what a new letter that completes a word would bring, as often
  /// as the dealer hands one out.
  double _threat(DuelGame game, Board after, int usedSlot) {
    var known = 0;
    final tray = game.tray;
    for (var slot = 0; slot < tray.length; slot++) {
      if (slot == usedSlot) continue;
      final gain = _bestGain(game, after, tray[slot]);
      if (gain > known) known = gain;
    }
    if (known > 0) return known.toDouble();

    var total = 0;
    var helpful = 0;
    for (final letter in game.language.alphabet) {
      final gain = _bestGain(game, after, Tile(-1, letter));
      if (gain == 0) continue;
      total += gain;
      helpful++;
    }
    if (helpful == 0) return 0;
    return game.rules.assistChance * total / helpful;
  }

  int _bestGain(DuelGame game, Board board, Tile tile) {
    var best = 0;
    for (var col = 0; col < board.width; col++) {
      final outcome = previewDrop(board, col, tile, game.finder, game.language);
      if (outcome != null && outcome.score > best) best = outcome.score;
    }
    return best;
  }
}

/// The seed of a rival's choices in a game with letter seed [gameSeed].
int rivalSeed(int gameSeed, int rival) =>
    SeededRng((gameSeed ^ (rival * 40503)) & 0xFFFFFFFF).nextUint32();

/// The skill of rival [number], from 1; the last rival's for any number
/// past the end.
RivalSkill rivalSkill(int number) {
  const rivals = GameConfig.duelRivals;
  return rivals[(number - 1).clamp(0, rivals.length - 1)];
}
