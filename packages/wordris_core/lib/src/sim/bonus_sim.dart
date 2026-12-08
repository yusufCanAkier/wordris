import '../cell.dart';
import '../dictionary.dart';
import '../language.dart';
import '../modes/bonus_game.dart';
import '../path_word_finder.dart';
import '../rng.dart';
import '../scoring.dart';

/// Scores of two simple players over many bonus boards, ascending: one
/// that takes a random short word each turn, one that always takes the
/// longest word on the board.
class BonusStats {
  BonusStats(List<int> random, List<int> greedy)
    : random = List.unmodifiable(random..sort()),
      greedy = List.unmodifiable(greedy..sort());

  final List<int> random;
  final List<int> greedy;

  static int _median(List<int> sorted) => sorted[sorted.length ~/ 2];

  int get randomMedian => _median(random);

  int get greedyMedian => _median(greedy);

  /// Bronze, silver and gold by the design's rule: 0.65 and 1.2 times the
  /// random player's median, 0.8 times the greedy player's, rounded to 5.
  List<int> get thresholds => [
    _round5(randomMedian * 0.65),
    _round5(randomMedian * 1.2),
    _round5(greedyMedian * 0.8),
  ];

  static int _round5(double value) => (value / 5).round() * 5;
}

BonusStats simulateBonus(
  Language language,
  Dictionary dictionary, {
  int boards = 40,
  int randomMaxLength = 5,
  int mixes = 0,
}) {
  final random = <int>[];
  final greedy = <int>[];
  for (var number = 1; number <= boards; number++) {
    random.add(
      _play(
        BonusGame(number: number, language: language, dictionary: dictionary),
        maxLength: randomMaxLength,
        rng: SeededRng(number * 31 + 7),
        mixes: mixes,
      ),
    );
    greedy.add(
      _play(
        BonusGame(number: number, language: language, dictionary: dictionary),
        maxLength: 8,
        mixes: mixes,
      ),
    );
  }
  return BonusStats(random, greedy);
}

/// Plays a round to its end. With [mixes] the player mixes the board that
/// many times when it has run out of words, as the round offers.
int _play(
  BonusGame game, {
  required int maxLength,
  SeededRng? rng,
  int mixes = 0,
}) {
  final finder = PathWordFinder(game.dictionary);
  var mixesLeft = mixes;
  while (!game.isOver) {
    final found = finder.findWords(game.board);
    final words = [
      for (final word in found.keys)
        if (word.runes.length <= maxLength) word,
    ]..sort();
    if (words.isEmpty) {
      // Only a board that is really out of words is mixed, not one whose
      // words are too long for this player.
      final plan = found.isEmpty && mixesLeft > 0 ? game.planMix() : null;
      if (plan == null) break;
      mixesLeft--;
      game.applyMix(plan);
      continue;
    }
    final String word;
    if (rng != null) {
      word = words[rng.nextInt(words.length)];
    } else {
      word = words.reduce((a, b) {
        final byLength = b.runes.length.compareTo(a.runes.length);
        if (byLength != 0) return byLength > 0 ? b : a;
        return Scoring.wordScore(b, game.language) >
                Scoring.wordScore(a, game.language)
            ? b
            : a;
      });
    }
    for (final Cell cell in found[word]!) {
      game.tap(cell);
    }
    game.submit();
  }
  return game.score;
}
