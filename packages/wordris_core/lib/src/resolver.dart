import 'board.dart';
import 'cell.dart';
import 'events.dart';
import 'language.dart';
import 'scoring.dart';
import 'tile.dart';
import 'word_finder.dart';

/// Result of settling a board: the chain reaction that played out.
class Resolution {
  const Resolution({
    required this.events,
    required this.score,
    required this.chains,
    required this.words,
  });

  final List<GameEvent> events;
  final int score;

  /// Number of chain steps; 0 when nothing cleared.
  final int chains;
  final List<String> words;
}

/// Clears words, applies gravity and repeats until the board is stable.
///
/// Each pass clears every word [WordFinder.findClearable] returns, then lets
/// tiles fall. Words formed by the fall clear in the next pass with a higher
/// chain multiplier.
Resolution resolveBoard(Board board, WordFinder finder, Language language) {
  final events = <GameEvent>[];
  final words = <String>[];
  var score = 0;
  var chain = 0;

  while (true) {
    final matches = finder.findClearable(board);
    if (matches.isEmpty) break;
    chain++;

    final cleared = [
      for (final match in matches)
        ClearedWord(
          word: match.word,
          cells: match.cells,
          axis: match.axis,
          score: Scoring.wordScore(match.word, language, chain: chain),
        ),
    ];
    final cells = <Cell>{for (final match in matches) ...match.cells};
    final removed = <Tile>[for (final cell in cells) board.removeTile(cell)!];

    final step = WordsCleared(chain: chain, words: cleared, removed: removed);
    events.add(step);
    score += step.score;
    words.addAll(matches.map((m) => m.word));

    final moves = board.applyGravity();
    if (moves.isNotEmpty) events.add(TilesFell(moves));
  }

  return Resolution(events: events, score: score, chains: chain, words: words);
}
