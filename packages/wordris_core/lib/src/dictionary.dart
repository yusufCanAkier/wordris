import 'language.dart';

/// The set of words that count. Words are stored in the tile alphabet of
/// their language (see [Language.normalize]).
class Dictionary {
  Dictionary(Iterable<String> words) : _words = Set.of(words);

  /// Parses a word list with one already-normalized word per line. Blank
  /// lines and lines starting with `#` are skipped.
  factory Dictionary.fromLines(String text) {
    final words = <String>{};
    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      words.add(line);
    }
    return Dictionary(words);
  }

  /// Builds a dictionary from words in any case, e.g. hand-written lists in
  /// tests. Words that cannot be written with [language]'s tiles are dropped.
  factory Dictionary.normalized(Iterable<String> words, Language language) {
    return Dictionary(words.map(language.normalize).whereType<String>());
  }

  final Set<String> _words;

  int get length => _words.length;

  Iterable<String> get words => _words;

  bool contains(String word) => _words.contains(word);

  /// True when [letters] is the start of a longer word (`KED` for `KEDİ`).
  bool isWordStart(String letters) => _starts.contains(letters);

  /// True when [letters] is the end of a longer word (`EDİ` for `KEDİ`).
  bool isWordEnd(String letters) => _ends.contains(letters);

  /// True when adding one letter after [letters] can make a word.
  bool isOneShortAtEnd(String letters) => _missingLast.contains(letters);

  /// True when adding one letter before [letters] can make a word.
  bool isOneShortAtStart(String letters) => _missingFirst.contains(letters);

  /// How often each letter occurs in the words of at most [maxWordLength]
  /// letters: the words players actually build on a small board.
  Map<String, int> letterOccurrences({int maxWordLength = 5}) {
    final counts = <String, int>{};
    for (final word in _words) {
      final letters = word.split('');
      if (letters.length > maxWordLength) continue;
      for (final letter in letters) {
        counts[letter] = (counts[letter] ?? 0) + 1;
      }
    }
    return counts;
  }

  // The fragment sets are only needed by the letter dealer and the path
  // search, so they are built on first use.
  late final Set<String> _starts = {
    for (final word in _words)
      for (var end = 1; end < word.length; end++) word.substring(0, end),
  };

  late final Set<String> _ends = {
    for (final word in _words)
      for (var start = 1; start < word.length; start++) word.substring(start),
  };

  late final Set<String> _missingLast = {
    for (final word in _words) word.substring(0, word.length - 1),
  };

  late final Set<String> _missingFirst = {
    for (final word in _words) word.substring(1),
  };
}
