import 'package:meta/meta.dart';

import '../board.dart';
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
       generator = LetterGenerator(language: language, seed: seed);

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
  bool _isOver = false;
  int _nextTileId = 1;
  final List<String> _words = [];

  int get score => _score;

  /// Longest chain reaction so far (1 = a single clear).
  int get bestChain => _bestChain;

  /// Letters the player has put on the board, or turns taken.
  int get moves => _moves;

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
