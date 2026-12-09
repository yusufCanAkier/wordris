import 'cell.dart';
import 'events.dart';
import 'letter_generator.dart';
import 'modes/level_game.dart';
import 'modes/turn_based_game.dart';
import 'resolver.dart';

/// A move the game can point out: tray letter [slot] into [col].
class SuggestedMove {
  const SuggestedMove(this.slot, this.col, this.words);

  final int slot;
  final int col;

  /// The words the move clears at once; empty for a move that only sets
  /// one up.
  final List<String> words;

  bool get scores => words.isNotEmpty;
}

/// Finds the moves the guidance of the early levels shows.
abstract final class MoveAdvisor {
  /// The columns where tray letter [slot] completes a word, with the words
  /// of the first chain step.
  static Map<int, List<String>> completions(TurnBasedGame game, int slot) {
    final columns = <int, List<String>>{};
    for (var col = 0; col < game.board.width; col++) {
      final outcome = game.preview(slot, col);
      if (outcome == null || outcome.chains == 0) continue;
      columns[col] = _firstStepWords(outcome);
    }
    return columns;
  }

  static List<String> _firstStepWords(Resolution outcome) {
    for (final event in outcome.events) {
      if (event is WordsCleared) {
        return [for (final word in event.words) word.word];
      }
    }
    return const [];
  }

  /// The move worth pointing out: the one that does most for the level's
  /// goal, or, when no move scores, the one that best sets a word up.
  static SuggestedMove? bestMove(TurnBasedGame game) {
    final level = game is LevelGame ? game : null;
    final wantsObstacles =
        level != null && level.level.hasObstacleGoal && level.obstaclesLeft > 0;
    final longLength = level?.level.longWordLength ?? 0;

    SuggestedMove? best;
    var bestValue = 0.0;
    for (var slot = 0; slot < game.tray.length; slot++) {
      for (var col = 0; col < game.board.width; col++) {
        final outcome = game.preview(slot, col);
        if (outcome == null || outcome.chains == 0) continue;
        var value = outcome.score.toDouble();
        if (wantsObstacles) value += 40 * outcome.obstacleHits;
        if (longLength > 0) {
          for (final word in outcome.words) {
            if (word.runes.length >= longLength) value += 60;
          }
        }
        if (best == null || value > bestValue) {
          best = SuggestedMove(slot, col, _firstStepWords(outcome));
          bestValue = value;
        }
      }
    }
    if (best != null) return best;

    for (var slot = 0; slot < game.tray.length; slot++) {
      final letter = game.tray[slot].letter;
      for (var col = 0; col < game.board.width; col++) {
        final row = game.board.landingRow(col);
        if (row == null) continue;
        final fit = LetterGenerator.fitAt(
          letter,
          Cell(col, row),
          game.board,
          game.dictionary,
        );
        // Prefer low columns: a letter high up is in the way sooner.
        final value = 1 + fit - 0.35 * (game.board.height - 1 - row);
        if (best == null || value > bestValue) {
          best = SuggestedMove(slot, col, const []);
          bestValue = value;
        }
      }
    }
    return best;
  }
}
