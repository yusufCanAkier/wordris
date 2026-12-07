import 'board.dart';
import 'cell.dart';
import 'language.dart';
import 'rng.dart';
import 'tile.dart';
import 'word_finder.dart';

/// Deals letters: the same seed always deals the same letters for the same
/// sequence of calls.
///
/// Letters come from a shuffled bag (so droughts and gluts are bounded), a
/// sliding window keeps the vowel share within a band, and optionally a
/// letter is chosen because it completes a word on the board.
class LetterGenerator {
  LetterGenerator({
    required this.language,
    required int seed,
    this.windowSize = 8,
    this.minVowels = 2,
    this.maxVowels = 5,
  }) : _rng = SeededRng(seed);

  final Language language;

  /// The vowel band: among any [windowSize] consecutive letters there are at
  /// least [minVowels] and at most [maxVowels] vowels.
  final int windowSize;
  final int minVowels;
  final int maxVowels;

  final SeededRng _rng;
  final List<String> _bag = [];
  final List<String> _recent = [];

  /// Random source tied to the same seed, for other seeded choices of the
  /// session (e.g. which columns the rain falls into).
  SeededRng get rng => _rng;

  /// Next letter from the bag, respecting the vowel band.
  String next() => _remember(_draw(_bandConstraint()));

  /// Next letter for a tile that will be dropped onto [board]. With
  /// probability [assistChance] it is a letter that completes a word in at
  /// least one column; otherwise (or if no such letter fits the vowel band)
  /// it comes from the bag as usual.
  String nextFor(
    Board board,
    WordFinder finder, {
    required double assistChance,
  }) {
    if (assistChance > 0 && _rng.nextDouble() < assistChance) {
      final wantVowel = _bandConstraint();
      final helpful = [
        for (final letter in helpfulLetters(board, finder))
          if (wantVowel == null || language.isVowel(letter) == wantVowel)
            letter,
      ];
      if (helpful.isNotEmpty) {
        return _remember(_pickWeighted(helpful));
      }
    }
    return next();
  }

  /// Whether the next letter has to be a vowel (true), has to be a consonant
  /// (false) or may be either (null) to keep the window within the band.
  bool? _bandConstraint() {
    final vowels = _recent.where(language.isVowel).length;
    if (vowels >= maxVowels) return false;
    final openSlots = windowSize - _recent.length;
    if (minVowels - vowels >= openSlots) return true;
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
    final total = letters.fold(0, (sum, l) => sum + language.letterCounts[l]!);
    var pick = _rng.nextInt(total);
    for (final letter in letters) {
      pick -= language.letterCounts[letter]!;
      if (pick < 0) return letter;
    }
    return letters.last;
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
        for (var i = 0; i < language.letterCounts[letter]!; i++) letter,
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
