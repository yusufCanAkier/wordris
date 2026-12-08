/// Everything the rules need to know about one playable language.
///
/// Letters are always single upper-case characters taken from [alphabet].
/// Case conversion goes through the explicit tables in [normalize] and never
/// through `String.toUpperCase`, which is not locale aware (Turkish `i` must
/// become `İ`, not `I`).
class Language {
  Language({
    required this.code,
    required this.name,
    required String lowerCase,
    required String upperCase,
    required String vowels,
    required this.letterCounts,
    required this.letterScores,
    Map<String, String> folds = const {},
    String lockPool = '',
  }) : alphabet = List.unmodifiable(upperCase.split('')),
       lockPool = List.unmodifiable(
         lockPool.isEmpty
             ? _mostCommon(upperCase.split(''), letterCounts, 8)
             : lockPool.split(''),
       ),
       vowels = Set.unmodifiable(vowels.split('')),
       _charMap = _buildCharMap(lowerCase, upperCase, folds) {
    for (final letter in alphabet) {
      if (!letterCounts.containsKey(letter)) {
        throw ArgumentError('$code: no bag count for $letter');
      }
      if (!letterScores.containsKey(letter)) {
        throw ArgumentError('$code: no score for $letter');
      }
    }
  }

  /// ISO 639-1 code, e.g. `tr`.
  final String code;

  /// Name of the language in that language.
  final String name;

  final List<String> alphabet;
  final Set<String> vowels;

  /// How many of each letter go into one bag of the letter generator.
  final Map<String, int> letterCounts;

  /// Points per letter; rarer letters are worth more.
  final Map<String, int> letterScores;

  /// The letters a locked tile may carry: the most common ones, so a lock
  /// can always be worked into a word.
  final List<String> lockPool;

  static List<String> _mostCommon(
    List<String> alphabet,
    Map<String, int> counts,
    int count,
  ) {
    final sorted = [...alphabet]
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    return sorted.take(count).toList();
  }

  /// The alphabet, most common letter first (alphabet order on a tie): the
  /// order in which a wild letter is tried out.
  late final List<String> commonFirst = () {
    final order = {
      for (final (index, letter) in alphabet.indexed) letter: index,
    };
    return List<String>.unmodifiable(
      [...alphabet]..sort((a, b) {
        final byCount = letterCounts[b]!.compareTo(letterCounts[a]!);
        return byCount != 0 ? byCount : order[a]!.compareTo(order[b]!);
      }),
    );
  }();

  final Map<String, String> _charMap;

  bool isVowel(String letter) => vowels.contains(letter);

  int scoreOf(String letter) => letterScores[letter] ?? 0;

  /// Converts [raw] to this language's tile alphabet (upper case, accents the
  /// game does not use folded away). Returns null when [raw] contains a
  /// character that has no tile.
  String? normalize(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.runes) {
      final mapped = _charMap[String.fromCharCode(rune)];
      if (mapped == null) return null;
      buffer.write(mapped);
    }
    return buffer.toString();
  }

  static Map<String, String> _buildCharMap(
    String lowerCase,
    String upperCase,
    Map<String, String> folds,
  ) {
    final lower = lowerCase.split('');
    final upper = upperCase.split('');
    if (lower.length != upper.length) {
      throw ArgumentError('lower and upper case alphabets differ in length');
    }
    return {
      for (var i = 0; i < upper.length; i++) ...{
        lower[i]: upper[i],
        upper[i]: upper[i],
      },
      ...folds,
    };
  }

  static Language? byCode(String code) {
    for (final language in all) {
      if (language.code == code) return language;
    }
    return null;
  }

  static final List<Language> all = List.unmodifiable([turkish, english]);

  // Bag counts and scores below start from the Scrabble tile sets of each
  // language (blanks left out). They are a starting point; the plan is to
  // derive them from the game dictionary once the dictionary pipeline exists.

  static final Language english = Language(
    code: 'en',
    name: 'English',
    lowerCase: 'abcdefghijklmnopqrstuvwxyz',
    upperCase: 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    vowels: 'AEIOU',
    lockPool: 'EAIONRTS',
    letterCounts: const {
      'A': 9,
      'B': 2,
      'C': 2,
      'D': 4,
      'E': 12,
      'F': 2,
      'G': 3,
      'H': 2,
      'I': 9,
      'J': 1,
      'K': 1,
      'L': 4,
      'M': 2,
      'N': 6,
      'O': 8,
      'P': 2,
      'Q': 1,
      'R': 6,
      'S': 4,
      'T': 6,
      'U': 4,
      'V': 2,
      'W': 2,
      'X': 1,
      'Y': 2,
      'Z': 1,
    },
    letterScores: const {
      'A': 1,
      'B': 3,
      'C': 3,
      'D': 2,
      'E': 1,
      'F': 4,
      'G': 2,
      'H': 4,
      'I': 1,
      'J': 8,
      'K': 5,
      'L': 1,
      'M': 3,
      'N': 1,
      'O': 1,
      'P': 3,
      'Q': 10,
      'R': 1,
      'S': 1,
      'T': 1,
      'U': 1,
      'V': 4,
      'W': 4,
      'X': 8,
      'Y': 4,
      'Z': 10,
    },
  );

  static final Language turkish = Language(
    code: 'tr',
    name: 'Türkçe',
    // Index-aligned on purpose: ı -> I and i -> İ.
    lowerCase: 'abcçdefgğhıijklmnoöprsştuüvyz',
    upperCase: 'ABCÇDEFGĞHIİJKLMNOÖPRSŞTUÜVYZ',
    vowels: 'AEIİOÖUÜ',
    lockPool: 'AEİKLRNT',
    // Circumflexed vowels are written without the circumflex (KÂR -> KAR).
    folds: const {'â': 'A', 'Â': 'A', 'î': 'İ', 'Î': 'İ', 'û': 'U', 'Û': 'U'},
    letterCounts: const {
      'A': 12,
      'B': 2,
      'C': 2,
      'Ç': 2,
      'D': 2,
      'E': 8,
      'F': 1,
      'G': 1,
      'Ğ': 1,
      'H': 1,
      'I': 4,
      'İ': 7,
      'J': 1,
      'K': 7,
      'L': 7,
      'M': 4,
      'N': 5,
      'O': 3,
      'Ö': 1,
      'P': 1,
      'R': 6,
      'S': 3,
      'Ş': 2,
      'T': 5,
      'U': 3,
      'Ü': 2,
      'V': 1,
      'Y': 2,
      'Z': 2,
    },
    letterScores: const {
      'A': 1,
      'B': 3,
      'C': 4,
      'Ç': 4,
      'D': 3,
      'E': 1,
      'F': 7,
      'G': 5,
      'Ğ': 8,
      'H': 5,
      'I': 2,
      'İ': 1,
      'J': 10,
      'K': 1,
      'L': 1,
      'M': 2,
      'N': 1,
      'O': 2,
      'Ö': 7,
      'P': 5,
      'R': 1,
      'S': 2,
      'Ş': 4,
      'T': 1,
      'U': 2,
      'Ü': 3,
      'V': 7,
      'Y': 3,
      'Z': 4,
    },
  );
}
