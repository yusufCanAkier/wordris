import 'language.dart';

/// The words of a language, in two layers.
///
/// The play layer holds common, familiar words: they clear on their own
/// when they appear on the board, the letter dealer steers towards them and
/// hints show them. The wide layer adds the rarer words that only count
/// when the player spells them out ([accepts]).
///
/// A hidden word (a swear word, a slur) counts like any other of its layer
/// but the game never suggests or displays it ([isHidden]).
///
/// Words are stored in the tile alphabet of their language (see
/// [Language.normalize]).
class Dictionary {
  Dictionary(
    Iterable<String> words, {
    Iterable<String> wide = const [],
    Iterable<String> hidden = const [],
  }) : _words = Set.of(words),
       _wide = Set.of(wide),
       _hidden = Set.of(hidden);

  /// Parses a word list with one already-normalized word per line; [wide]
  /// is the list of the wide layer in the same format. Blank lines and
  /// lines starting with `#` are skipped; a word after [hiddenMark] is
  /// hidden.
  factory Dictionary.fromLines(String text, {String wide = ''}) {
    final hidden = <String>{};
    Set<String> parse(String lines) {
      final words = <String>{};
      for (final rawLine in lines.split('\n')) {
        var line = rawLine.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        if (line.startsWith(hiddenMark)) {
          line = line.substring(hiddenMark.length);
          hidden.add(line);
        }
        words.add(line);
      }
      return words;
    }

    return Dictionary(parse(text), wide: parse(wide), hidden: hidden);
  }

  /// Builds a dictionary from words in any case, e.g. hand-written lists in
  /// tests. Words that cannot be written with [language]'s tiles are dropped.
  factory Dictionary.normalized(
    Iterable<String> words,
    Language language, {
    Iterable<String> wide = const [],
    Iterable<String> hidden = const [],
  }) {
    Iterable<String> normalize(Iterable<String> list) =>
        list.map(language.normalize).whereType<String>();
    return Dictionary(
      normalize(words),
      wide: normalize(wide),
      hidden: normalize(hidden),
    );
  }

  /// Marks a hidden word in a word list file.
  static const hiddenMark = '!';

  final Set<String> _words;
  final Set<String> _wide;
  final Set<String> _hidden;

  /// The number of words in the play layer.
  int get length => _words.length;

  /// The play layer.
  Iterable<String> get words => _words;

  /// The words only the wide layer has.
  Iterable<String> get wideWords => _wide.where((word) => !contains(word));

  /// True for a word of the play layer.
  bool contains(String word) => _words.contains(word);

  /// True for a word the player may spell: one of either layer.
  bool accepts(String word) => _words.contains(word) || _wide.contains(word);

  /// True for a word the game must not suggest or display.
  bool isHidden(String word) => _hidden.contains(word);

  /// The play layer without its hidden words: what the game may lead the
  /// player towards.
  late final List<String> _shown = [
    for (final word in _words)
      if (!_hidden.contains(word)) word,
  ];

  /// True when [letters] is the start of a longer word (`KED` for `KEDİ`).
  bool isWordStart(String letters) => _starts.contains(letters);

  /// True when [letters] is the start of a longer word the player may
  /// spell: one of either layer, hidden or not.
  bool isAcceptedStart(String letters) => _acceptedStarts.contains(letters);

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
    for (final word in _shown) {
      final letters = word.split('');
      if (letters.length > maxWordLength) continue;
      for (final letter in letters) {
        counts[letter] = (counts[letter] ?? 0) + 1;
      }
    }
    return counts;
  }

  // The fragment sets are only needed by the letter dealer and the path
  // search, so they are built on first use. Hidden words are left out: the
  // dealer does not help to complete them.
  late final Set<String> _starts = {
    for (final word in _shown)
      for (var end = 1; end < word.length; end++) word.substring(0, end),
  };

  // Only the mode where the player spells the words asks for this, and
  // only once the play layer has nothing left on the board.
  late final Set<String> _acceptedStarts = {
    for (final layer in [_words, _wide])
      for (final word in layer)
        for (var end = 1; end < word.length; end++) word.substring(0, end),
  };

  late final Set<String> _ends = {
    for (final word in _shown)
      for (var start = 1; start < word.length; start++) word.substring(start),
  };

  late final Set<String> _missingLast = {
    for (final word in _shown) word.substring(0, word.length - 1),
  };

  late final Set<String> _missingFirst = {
    for (final word in _shown) word.substring(1),
  };
}
