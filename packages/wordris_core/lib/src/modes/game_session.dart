import 'package:meta/meta.dart';

import '../board.dart';
import '../cell.dart';
import '../dictionary.dart';
import '../events.dart';
import '../language.dart';
import '../letter_generator.dart';
import '../resolver.dart';
import '../rules.dart';
import '../tile.dart';
import '../word_finder.dart';

/// State every prototype mechanic shares: a board, a score and the list of
/// words made so far. Subclasses add their own way of getting letters onto
/// the board.
abstract class GameSession {
  GameSession({
    required this.language,
    required this.dictionary,
    required this.seed,
    this.rules = const GameRules(),
  }) : board = Board(rules.width, rules.height),
       finder = WordFinder(dictionary, minLength: rules.minWordLength),
       generator = LetterGenerator(
         language: language,
         seed: seed,
         dealing: rules.dealing,
         dictionary: dictionary,
       );

  final Language language;
  final Dictionary dictionary;
  final int seed;
  final GameRules rules;
  final Board board;
  final WordFinder finder;
  final LetterGenerator generator;

  int _score = 0;
  int _bestChain = 0;
  int _moves = 0;
  int _streak = 0;
  int _bestStreak = 0;
  bool _isOver = false;
  int _nextTileId = 1;
  final List<String> _words = [];

  int get score => _score;

  /// Longest chain reaction so far (1 = a single clear).
  int get bestChain => _bestChain;

  /// Letters the player has put on the board, or turns taken.
  int get moves => _moves;

  /// Moves in a row, up to now, that each cleared at least one word.
  int get streak => _streak;

  int get bestStreak => _bestStreak;

  bool get isOver => _isOver;

  /// Every word cleared so far, oldest first.
  List<String> get words => List.unmodifiable(_words);

  String? get longestWord {
    String? longest;
    for (final word in _words) {
      if (longest == null || word.length > longest.length) longest = word;
    }
    return longest;
  }

  /// The result of the most recent [settle].
  Resolution? lastResolution;

  /// Scales the score of every word; 1 unless a mode says otherwise.
  double get scoreMultiplier => 1;

  @protected
  Tile newTile(String letter, [TileKind kind = TileKind.letter]) =>
      kind == TileKind.stone
      ? Tile.stone(_nextTileId++)
      : Tile(_nextTileId++, letter, kind);

  /// Starts from the tiles of [start] (a level's board); they get ids of
  /// this session.
  @protected
  void adoptBoard(Board start) {
    if (start.width != board.width || start.height != board.height) {
      throw ArgumentError('the starting board has the wrong size');
    }
    if (!start.isSettled) {
      throw ArgumentError('the starting board leaves tiles in the air');
    }
    for (final cell in start.occupiedCells) {
      final tile = start.tileAt(cell)!;
      board.setTile(cell, newTile(tile.letter, tile.kind));
    }
  }

  @protected
  void countMove() => _moves++;

  /// Books whether the move just made cleared a word.
  @protected
  void trackStreak({required bool scored}) {
    _streak = scored ? _streak + 1 : 0;
    if (_streak > _bestStreak) _bestStreak = _streak;
  }

  /// Puts letters on the board before play starts. [rows] are text rows, top
  /// row first, `.` for an empty cell; fewer rows than the board's height
  /// fill it from the bottom.
  @protected
  void placeStartingRows(List<String> rows) {
    if (rows.length > board.height) {
      throw ArgumentError('more starting rows than the board has rows');
    }
    final offset = board.height - rows.length;
    for (var index = 0; index < rows.length; index++) {
      final letters = rows[index].split('');
      if (letters.length != board.width) {
        throw ArgumentError(
          'starting row "${rows[index]}" has the wrong width',
        );
      }
      for (var col = 0; col < letters.length; col++) {
        if (letters[col] == '.' || letters[col] == ' ') continue;
        board.setTile(Cell(col, offset + index), newTile(letters[col]));
      }
    }
    if (!board.isSettled) {
      throw ArgumentError('starting rows leave letters hanging in the air');
    }
  }

  @protected
  void addScore(int points, {required List<String> words, int chains = 1}) {
    _score += points;
    _words.addAll(words);
    if (chains > _bestChain) _bestChain = chains;
  }

  /// Runs the clear / fall chain reaction and books the result. Pass
  /// [isMove] false when it is not the player's move that is settling.
  @protected
  List<GameEvent> settle({bool isMove = true}) {
    final resolution = resolveBoard(
      board,
      finder,
      language,
      scoreMultiplier: scoreMultiplier,
    );
    lastResolution = resolution;
    if (isMove) trackStreak(scored: resolution.chains > 0);
    if (resolution.chains > 0) {
      addScore(
        resolution.score,
        words: resolution.words,
        chains: resolution.chains,
      );
    }
    return resolution.events;
  }

  @protected
  GameEnded end(GameOverReason reason) {
    _isOver = true;
    return GameEnded(reason);
  }

  /// Ends the session without a [GameEnded] event (a level that was won).
  @protected
  void finish() => _isOver = true;

  /// Takes a lost game back into play (after a "continue").
  @protected
  void resume() => _isOver = false;

  /// Makes room on a full board: removes the top [perColumn] plain letters
  /// of every column (obstacles stay), lets the rest fall and clears any
  /// word that forms.
  @protected
  List<GameEvent> makeRoom({required int perColumn}) {
    final removed = <Cell, Tile>{};
    for (var col = 0; col < board.width; col++) {
      var taken = 0;
      for (var row = 0; row < board.height && taken < perColumn; row++) {
        final tile = board.at(col, row);
        if (tile == null || tile.kind != TileKind.letter) continue;
        removed[Cell(col, row)] = tile;
        taken++;
      }
    }
    return _removeAndSettle(removed);
  }

  /// Removes every tile of [row] and lets the rest fall.
  @protected
  List<GameEvent> clearRow(int row) => _removeAndSettle({
    for (var col = 0; col < board.width; col++)
      if (board.at(col, row) != null) Cell(col, row): board.at(col, row)!,
  });

  List<GameEvent> _removeAndSettle(Map<Cell, Tile> removed) {
    if (removed.isEmpty) return [];
    removed.keys.forEach(board.removeTile);
    final moves = board.applyGravity();
    return [
      TilesRemoved(removed),
      if (moves.isNotEmpty) TilesFell(moves),
      ...settle(isMove: false),
    ];
  }
}
