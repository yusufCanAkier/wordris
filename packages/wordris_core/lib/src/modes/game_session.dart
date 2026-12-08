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

  @protected
  Tile newTile(String letter) => Tile(_nextTileId++, letter);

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

  /// Runs the clear / fall chain reaction and books the result.
  @protected
  List<GameEvent> settle() {
    final resolution = resolveBoard(board, finder, language);
    trackStreak(scored: resolution.chains > 0);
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
}
