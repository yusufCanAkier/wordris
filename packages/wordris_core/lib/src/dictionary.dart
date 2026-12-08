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
}
