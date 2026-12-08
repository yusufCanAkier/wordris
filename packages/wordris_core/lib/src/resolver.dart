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
    this.obstaclesCleared = 0,
    this.obstacleHits = 0,
  });

  final List<GameEvent> events;
  final int score;

  /// Number of chain steps; 0 when nothing cleared.
  final int chains;
  final List<String> words;

  /// Obstacles removed for good: stones destroyed, ice broken through and
  /// locks cleared with their word.
  final int obstaclesCleared;

  /// Every hit an obstacle took, the first layer of double ice included,
  /// plus the locks cleared.
  final int obstacleHits;
}

const _neighbours = [(1, 0), (-1, 0), (0, 1), (0, -1)];

/// Clears words, applies gravity and repeats until the board is stable.
///
/// Each pass clears every word [WordFinder.findClearable] returns, damages
/// the obstacles beside the cleared letters (once per pass at most), then
/// lets tiles fall. Words formed by the fall, or with a letter freed from
/// ice, clear in the next pass with a higher chain multiplier.
///
/// [scoreMultiplier] scales every word's score (the endless mode's stage
/// multiplier).
Resolution resolveBoard(
  Board board,
  WordFinder finder,
  Language language, {
  double scoreMultiplier = 1,
}) {
  final events = <GameEvent>[];
  final words = <String>[];
  var score = 0;
  var chain = 0;
  var obstaclesCleared = 0;
  var obstacleHits = 0;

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
          wilds: match.wilds.length,
          score:
              (Scoring.wordScore(
                        match.word,
                        language,
                        chain: chain,
                        wilds: match.wilds,
                      ) *
                      scoreMultiplier)
                  .round(),
        ),
    ];
    final cells = <Cell>{for (final match in matches) ...match.cells};

    // Damage is worked out against the board as it stood when the words
    // cleared.
    final struck = <Cell>{};
    for (final cell in cells) {
      for (final (dCol, dRow) in _neighbours) {
        final beside = Cell(cell.col + dCol, cell.row + dRow);
        if (!board.contains(beside) || cells.contains(beside)) continue;
        if (board.tileAt(beside)?.breaksWhenHit ?? false) struck.add(beside);
      }
    }

    final removed = <Tile>[];
    for (final cell in cells) {
      final tile = board.removeTile(cell)!;
      if (tile.kind == TileKind.lock) {
        obstaclesCleared++;
        obstacleHits++;
      }
      removed.add(tile);
    }
    final step = WordsCleared(chain: chain, words: cleared, removed: removed);
    events.add(step);
    score += step.score;
    words.addAll(matches.map((m) => m.word));

    if (struck.isNotEmpty) {
      final hits = <ObstacleHit>[];
      for (final cell in struck) {
        final before = board.tileAt(cell)!;
        final after = before.hit();
        board.setTile(cell, after);
        final hit = ObstacleHit(cell, before, after);
        hits.add(hit);
        obstacleHits++;
        if (hit.cleared) obstaclesCleared++;
      }
      events.add(ObstaclesHit(hits));
    }

    final moves = board.applyGravity();
    if (moves.isNotEmpty) events.add(TilesFell(moves));
  }

  return Resolution(
    events: events,
    score: score,
    chains: chain,
    words: words,
    obstaclesCleared: obstaclesCleared,
    obstacleHits: obstacleHits,
  );
}

/// What dropping [tile] into [col] would do, without touching [board]. Null
/// when the column is full.
Resolution? previewDrop(
  Board board,
  int col,
  Tile tile,
  WordFinder finder,
  Language language,
) {
  final row = board.landingRow(col);
  if (row == null) return null;
  final cell = Cell(col, row);
  board.setTile(cell, tile);
  final completes = finder.findThrough(board, cell).isNotEmpty;
  if (!completes) {
    board.setTile(cell, null);
    return const Resolution(events: [], score: 0, chains: 0, words: []);
  }
  final trial = board.copy();
  board.setTile(cell, null);
  return resolveBoard(trial, finder, language);
}
