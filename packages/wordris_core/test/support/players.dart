import 'package:wordris_core/wordris_core.dart';

// Scripted players for measuring how the letter dealing plays out. Each
// takes a game to its end, or to `maxMoves`.

/// True when some tray letter completes a word in some column.
bool hasScoringMove(TurnBasedGame game) {
  for (final tile in game.tray) {
    for (var col = 0; col < game.board.width; col++) {
      if (_wordLengthAt(game, tile.letter, col) != null) return true;
    }
  }
  return false;
}

/// Length of the shortest word [letter] completes when dropped into [col],
/// or null when it completes none.
int? _wordLengthAt(GameSession game, String letter, int col) {
  final row = game.board.landingRow(col);
  if (row == null) return null;
  final cell = Cell(col, row);
  game.board.setTile(cell, Tile(-1, letter));
  final matches = game.finder.findThrough(game.board, cell);
  game.board.setTile(cell, null);
  if (matches.isEmpty) return null;
  return matches.map((m) => m.length).reduce((a, b) => a < b ? a : b);
}

List<int> _lowestColumns(GameSession game, int count) {
  final columns = [
    for (var col = 0; col < game.board.width; col++)
      if (game.board.landingRow(col) != null) col,
  ]..sort((a, b) => game.board.columnHeight(a) - game.board.columnHeight(b));
  return columns.take(count).toList();
}

/// Drops a random tray letter into a random column that has room.
/// [beforeMove] is called at the start of every turn.
void playTurnBasedAtRandom(
  TurnBasedGame game,
  SeededRng rng, {
  int maxMoves = 3000,
  void Function()? beforeMove,
}) {
  while (!game.isOver && game.moves < maxMoves) {
    beforeMove?.call();
    final columns = _lowestColumns(game, game.board.width);
    game.drop(
      rng.nextInt(game.tray.length),
      columns[rng.nextInt(columns.length)],
    );
  }
}

/// Plays like a casual beginner: on about every other turn (see
/// [attention]) looks for a move that completes a word of at most
/// [maxWordLength] letters and takes it; otherwise drops a random letter
/// into one of the three lowest columns.
void playTurnBasedCasually(
  TurnBasedGame game,
  SeededRng rng, {
  double attention = 0.5,
  int maxWordLength = 4,
  int maxMoves = 3000,
}) {
  while (!game.isOver && game.moves < maxMoves) {
    if (rng.nextDouble() < attention) {
      final move = _shortWordMove(game, maxWordLength);
      if (move != null) {
        game.drop(move.slot, move.col);
        continue;
      }
    }
    final low = _lowestColumns(game, 3);
    game.drop(rng.nextInt(game.tray.length), low[rng.nextInt(low.length)]);
  }
}

({int slot, int col})? _shortWordMove(TurnBasedGame game, int maxWordLength) {
  for (var slot = 0; slot < game.tray.length; slot++) {
    for (var col = 0; col < game.board.width; col++) {
      final length = _wordLengthAt(game, game.tray[slot].letter, col);
      if (length != null && length <= maxWordLength) {
        return (slot: slot, col: col);
      }
    }
  }
  return null;
}

/// Real-time: drops every letter into a random column.
void playRealtimeAtRandom(
  RealtimeGame game,
  SeededRng rng, {
  int maxMoves = 3000,
}) {
  while (!game.isOver && game.moves < maxMoves) {
    game.moveTowards(rng.nextInt(game.board.width));
    game.hardDrop();
  }
}

/// Real-time: the beginner of [playTurnBasedCasually] with one letter.
void playRealtimeCasually(
  RealtimeGame game,
  SeededRng rng, {
  double attention = 0.5,
  int maxWordLength = 4,
  int maxMoves = 3000,
}) {
  while (!game.isOver && game.moves < maxMoves) {
    final letter = game.piece!.tile.letter;
    int? target;
    if (rng.nextDouble() < attention) {
      for (var col = 0; col < game.board.width && target == null; col++) {
        final length = _wordLengthAt(game, letter, col);
        if (length != null && length <= maxWordLength) target = col;
      }
    }
    if (target == null) {
      final low = _lowestColumns(game, 3);
      target = low[rng.nextInt(low.length)];
    }
    game.moveTowards(target);
    game.hardDrop();
  }
}

/// Tap-select: submits the first word found, passes when there is none.
/// Returns how many turns began with no word on the board.
int playTapSelectSimply(TapSelectGame game, {int maxMoves = 300}) {
  final paths = PathWordFinder(
    game.dictionary,
    minLength: game.rules.minWordLength,
  );
  var stuck = 0;
  while (!game.isOver && game.moves < maxMoves) {
    final words = paths.findWords(game.board, limit: 1);
    if (words.isEmpty) {
      stuck++;
      game.pass();
      continue;
    }
    for (final cell in words.values.first) {
      game.tap(cell);
    }
    game.submit();
  }
  return stuck;
}
