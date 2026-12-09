import 'board.dart';
import 'cell.dart';
import 'dictionary.dart';
import 'language.dart';
import 'rng.dart';
import 'tile.dart';
import 'word_finder.dart';

/// How the letters a player gets are chosen.
enum LetterDealing {
  /// The first prototype's dealer: a shuffled bag with the language's fixed
  /// tile counts, plus a flat chance of a letter that completes a word. Kept
  /// as the baseline the newer dealer is measured against.
  bag,

  /// Bag counts follow the letter frequencies of the game's own word list,
  /// and each letter is chosen with the board and the player's other letters
  /// in view, so that there is usually a move worth making.
  boardAware,
}

/// Deals letters: the same seed always deals the same letters for the same
/// sequence of calls.
///
/// Letters come from a shuffled bag (so droughts and gluts are bounded) and a
/// sliding window keeps the vowel share within a band. See [LetterDealing]
/// for what else is taken into account.
class LetterGenerator {
  LetterGenerator({
    required this.language,
    required int seed,
    this.dealing = LetterDealing.bag,
    Dictionary? dictionary,
    this.windowSize = 8,
    this.minVowels = 2,
    this.maxVowels = 5,
  }) : _rng = SeededRng(seed),
       _bagCounts = dealing == LetterDealing.boardAware && dictionary != null
           ? countsFromDictionary(language, dictionary)
           : language.letterCounts;

  /// Word lists smaller than this (hand-written lists in tests) say too
  /// little about letter frequency; the language's fixed counts are used.
  static const minWordsForFrequencies = 1000;

  /// Tiles in one bag when the counts come from the word list. Large enough
  /// that the rarest letters still get one tile.
  static const derivedBagSize = 200;

  /// Bag letters the board-aware dealer looks at before choosing one.
  static const candidateCount = 4;

  final Language language;
  final LetterDealing dealing;

  /// The vowel band: among any [windowSize] consecutive letters there are at
  /// least [minVowels] and at most [maxVowels] vowels.
  final int windowSize;
  final int minVowels;
  final int maxVowels;

  final SeededRng _rng;
  final Map<String, int> _bagCounts;
  final List<String> _bag = [];
  final List<String> _recent = [];

  /// Random source tied to the same seed, for other seeded choices of the
  /// session (e.g. which columns the rain falls into).
  SeededRng get rng => _rng;

  /// How many of each letter one bag holds.
  Map<String, int> get bagCounts => Map.unmodifiable(_bagCounts);

  /// Bag counts in proportion to how often each letter occurs in the short
  /// words of [dictionary]; every letter of the alphabet keeps one tile.
  static Map<String, int> countsFromDictionary(
    Language language,
    Dictionary dictionary,
  ) {
    if (dictionary.length < minWordsForFrequencies) {
      return language.letterCounts;
    }
    final occurrences = dictionary.letterOccurrences();
    var total = 0;
    for (final letter in language.alphabet) {
      total += occurrences[letter] ?? 0;
    }
    if (total == 0) return language.letterCounts;
    return {
      for (final letter in language.alphabet)
        letter: _atLeastOne(
          ((occurrences[letter] ?? 0) * derivedBagSize / total).round(),
        ),
    };
  }

  static int _atLeastOne(int count) => count < 1 ? 1 : count;

  /// Next letter from the bag, respecting the vowel band.
  String next() => _remember(_draw(_bandConstraint()));

  /// Next letter for a tile that will be dropped onto [board].
  ///
  /// [hand] holds the letters the player already has (the rest of the tray,
  /// or the falling and upcoming letters). With [LetterDealing.bag] it is
  /// ignored and a word-completing letter comes with probability
  /// [assistChance]. With [LetterDealing.boardAware]:
  ///
  /// - a hand of only consonants gets a vowel and the other way round;
  /// - when no letter in the hand completes a word, one that does is dealt
  ///   with probability [assistChance]; [crowdedBoardAssist] (0 to 1) raises
  ///   that towards certain as the board fills;
  /// - otherwise, of a few letters from the bag, the one that best continues
  ///   the letters already on the board is dealt.
  ///
  /// [helpfulTiers] replaces "completes a word" with the caller's own idea
  /// of a helpful letter: sets of letters, most wanted first. The first set
  /// that is not empty is the one the hand is checked against; the letter
  /// comes from the first set that has one the vowel band allows.
  ///
  /// The vowel band can leave no helpful letter to deal (a run of vowels,
  /// then only a vowel helps). With [mustHelp] the band gives way in that
  /// case; pass an [assistChance] of 1 with it.
  String nextFor(
    Board board,
    WordFinder finder, {
    required double assistChance,
    double crowdedBoardAssist = 1,
    List<String> hand = const [],
    Iterable<List<String>> Function()? helpfulTiers,
    bool mustHelp = false,
  }) {
    if (dealing == LetterDealing.bag) {
      return _nextWithFlatAssist(board, finder, assistChance);
    }

    final wantVowel = _bandConstraint() ?? _handConstraint(hand);
    if (assistChance > 0) {
      final fill = board.tileCount / (board.width * board.height);
      final chance =
          assistChance + (1 - assistChance) * fill * crowdedBoardAssist;
      final helpful = helpfulTiers == null
          ? _wordTier(board, finder, hand, chance)
          : _firstUsableTier(
              helpfulTiers(),
              hand,
              chance,
              wantVowel,
              mustHelp: mustHelp,
            );
      final matching = _matching(helpful, wantVowel);
      if (matching.isNotEmpty) return _remember(_pickWeighted(matching));
      if (mustHelp && helpful.isNotEmpty) {
        return _remember(_pickWeighted(helpful));
      }
    }
    return _remember(_drawBestFit(board, finder.dictionary, wantVowel, hand));
  }

  /// The letters that complete a word, or nothing when the hand already
  /// holds one or the dice say no.
  List<String> _wordTier(
    Board board,
    WordFinder finder,
    List<String> hand,
    double chance,
  ) {
    if (hand.any((letter) => _completesWord(board, finder, letter))) {
      return const [];
    }
    if (_rng.nextDouble() >= chance) return const [];
    return helpfulLetters(board, finder);
  }

  List<String> _firstUsableTier(
    Iterable<List<String>> tiers,
    List<String> hand,
    double chance,
    bool? wantVowel, {
    bool mustHelp = false,
  }) {
    var decided = false;
    List<String>? first;
    for (final tier in tiers) {
      if (tier.isEmpty) continue;
      if (!decided) {
        if (hand.any(tier.contains)) return const [];
        if (_rng.nextDouble() >= chance) return const [];
        decided = true;
        first = tier;
      }
      if (_matching(tier, wantVowel).isNotEmpty) return tier;
    }
    return mustHelp && first != null ? first : const [];
  }

  String _nextWithFlatAssist(
    Board board,
    WordFinder finder,
    double assistChance,
  ) {
    if (assistChance > 0 && _rng.nextDouble() < assistChance) {
      final helpful = _matching(
        helpfulLetters(board, finder),
        _bandConstraint(),
      );
      if (helpful.isNotEmpty) return _remember(_pickWeighted(helpful));
    }
    return next();
  }

  List<String> _matching(List<String> letters, bool? wantVowel) => [
    for (final letter in letters)
      if (wantVowel == null || language.isVowel(letter) == wantVowel) letter,
  ];

  /// Whether the next letter has to be a vowel (true), has to be a consonant
  /// (false) or may be either (null) to keep the window within the band.
  bool? _bandConstraint() {
    final vowels = _recent.where(language.isVowel).length;
    if (vowels >= maxVowels) return false;
    final openSlots = windowSize - _recent.length;
    if (minVowels - vowels >= openSlots) return true;
    return null;
  }

  /// A hand of two or more letters of one kind asks for the other kind.
  bool? _handConstraint(List<String> hand) {
    if (hand.length < 2) return null;
    final vowels = hand.where(language.isVowel).length;
    if (vowels == 0) return true;
    if (vowels == hand.length) return false;
    return null;
  }

  /// Letters that would complete at least one word if dropped into some
  /// column, in alphabet order.
  List<String> helpfulLetters(Board board, WordFinder finder) {
    final helpful = <String>[];
    for (final letter in language.alphabet) {
      if (_completesWord(board, finder, letter)) helpful.add(letter);
    }
    return helpful;
  }

  /// Bag letter chosen in proportion to the bag counts, without taking it
  /// from the bag; for filling a level's board. [pool] narrows the choice.
  static String weightedLetter(
    SeededRng rng,
    Map<String, int> counts,
    List<String> pool,
  ) {
    final total = pool.fold(0, (sum, letter) => sum + counts[letter]!);
    var pick = rng.nextInt(total);
    for (final letter in pool) {
      pick -= counts[letter]!;
      if (pick < 0) return letter;
    }
    return pool.last;
  }

  bool _completesWord(Board board, WordFinder finder, String letter) {
    for (var col = 0; col < board.width; col++) {
      final row = board.landingRow(col);
      if (row == null) continue;
      final cell = Cell(col, row);
      board.setTile(cell, Tile(-1, letter));
      final found = finder.findThrough(board, cell).isNotEmpty;
      board.setTile(cell, null);
      if (found) return true;
    }
    return false;
  }

  String _pickWeighted(List<String> letters) {
    final total = letters.fold(0, (sum, l) => sum + _bagCounts[l]!);
    var pick = _rng.nextInt(total);
    for (final letter in letters) {
      pick -= _bagCounts[letter]!;
      if (pick < 0) return letter;
    }
    return letters.last;
  }

  /// Takes the bag letter, out of the next few, that fits the board best.
  /// Letters the hand already holds are passed over while there is a choice.
  String _drawBestFit(
    Board board,
    Dictionary dictionary,
    bool? wantVowel,
    List<String> hand,
  ) {
    if (_bag.length < candidateCount * 4) _refill();
    int? bestIndex;
    var bestFit = -1;
    var seen = 0;
    for (var i = _bag.length - 1; i >= 0 && seen < candidateCount; i--) {
      final letter = _bag[i];
      if (wantVowel != null && language.isVowel(letter) != wantVowel) continue;
      if (hand.contains(letter)) continue;
      seen++;
      final fit = fitOf(letter, board, dictionary);
      if (fit > bestFit) {
        bestFit = fit;
        bestIndex = i;
      }
    }
    if (bestIndex == null) return _draw(wantVowel);
    return _bag.removeAt(bestIndex);
  }

  /// How well [letter] continues the letters on [board]: the best over all
  /// columns of how close the row and the column through the landing cell
  /// come to a word (3 = one letter short, 1 = start or end of a word).
  static int fitOf(String letter, Board board, Dictionary dictionary) {
    var best = 0;
    for (var col = 0; col < board.width; col++) {
      final row = board.landingRow(col);
      if (row == null) continue;
      final fit = fitAt(letter, Cell(col, row), board, dictionary);
      if (fit > best) best = fit;
    }
    return best;
  }

  /// [fitOf] for one landing cell.
  static int fitAt(
    String letter,
    Cell cell,
    Board board,
    Dictionary dictionary,
  ) {
    var fit = 0;

    // The row: the letters touching the cell on either side.
    var from = cell.col;
    while (board.letterAt(from - 1, cell.row) != null) {
      from--;
    }
    var to = cell.col;
    while (board.letterAt(to + 1, cell.row) != null) {
      to++;
    }
    if (to > from) {
      final run = StringBuffer();
      for (var col = from; col <= to; col++) {
        run.write(col == cell.col ? letter : board.letterAt(col, cell.row)!);
      }
      final letters = run.toString();
      final roomRight = _canBeFilledNext(board, to + 1, cell.row);
      final roomLeft = _canBeFilledNext(board, from - 1, cell.row);
      if ((roomRight && dictionary.isOneShortAtEnd(letters)) ||
          (roomLeft && dictionary.isOneShortAtStart(letters))) {
        fit += 3;
      } else if ((roomRight && dictionary.isWordStart(letters)) ||
          (roomLeft && dictionary.isWordEnd(letters))) {
        fit += 1;
      }
    }

    // The column: a word reads downwards, so the letters under the cell are
    // its end and the next letter dropped here would be its start.
    if (cell.row > 0) {
      final stack = StringBuffer(letter);
      for (
        var row = cell.row + 1;
        row < board.height && stack.length < 4;
        row++
      ) {
        final below = board.letterAt(cell.col, row);
        if (below == null) break;
        stack.write(below);
        final letters = stack.toString();
        if (dictionary.isOneShortAtStart(letters)) {
          fit += 3;
          break;
        }
        if (stack.length == 2 && dictionary.isWordEnd(letters)) fit += 1;
      }
    }
    return fit;
  }

  /// True when ([col], [row]) is empty and a letter dropped into the column
  /// would come to rest there.
  static bool _canBeFilledNext(Board board, int col, int row) {
    if (col < 0 || col >= board.width) return false;
    return board.landingRow(col) == row;
  }

  String _draw(bool? wantVowel) {
    if (_bag.isEmpty) _refill();
    if (wantVowel == null) return _bag.removeLast();
    for (var attempt = 0; attempt < 2; attempt++) {
      for (var i = _bag.length - 1; i >= 0; i--) {
        if (language.isVowel(_bag[i]) == wantVowel) return _bag.removeAt(i);
      }
      _refill();
    }
    return _bag.removeLast();
  }

  void _refill() {
    final fresh = <String>[
      for (final letter in language.alphabet)
        for (var i = 0; i < _bagCounts[letter]!; i++) letter,
    ];
    _rng.shuffle(fresh);
    _bag.insertAll(0, fresh);
  }

  String _remember(String letter) {
    _recent.add(letter);
    if (_recent.length > windowSize - 1) _recent.removeAt(0);
    return letter;
  }
}
