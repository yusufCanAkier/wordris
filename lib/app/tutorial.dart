import 'package:wordris_core/wordris_core.dart';

/// One guided move of the tutorial: drop [letter] into [column].
class TutorialStep {
  const TutorialStep({
    required this.letter,
    required this.column,
    required this.word,
    required this.lesson,
  });

  final String letter;
  final int column;

  /// The word the move completes.
  final String word;

  /// What the move teaches, shown once the word has cleared.
  final String lesson;
}

/// A short scripted game of the main mode that teaches the rules by doing:
/// a fixed board, a fixed tray, and one move at a time pointed out.
class Tutorial {
  const Tutorial({
    required this.startingRows,
    required this.openingLetters,
    required this.steps,
  });

  final List<String> startingRows;
  final List<String> openingLetters;
  final List<TutorialStep> steps;

  static Tutorial forLanguage(Language language) =>
      language.code == 'tr' ? _turkish : _english;

  /// A game set up for this tutorial. The real word list is used, so the
  /// words clear by the same rules as in play.
  TurnBasedGame newGame({
    required Language language,
    required Dictionary dictionary,
  }) => TurnBasedGame(
    language: language,
    dictionary: dictionary,
    seed: 1,
    startingRows: startingRows,
    openingLetters: openingLetters,
  );

  // Each board is one letter short of a word along the bottom row, and has
  // two letters stacked in the last column that end a word read downwards.
  // The letter each step needs sits in a tray slot that is not selected yet,
  // so the player has to pick it.
  static const _turkish = Tutorial(
    startingRows: ['.....A', 'KED..Y'],
    openingLetters: ['R', 'İ', 'Ç', 'L', 'N', 'T'],
    steps: [
      TutorialStep(
        letter: 'İ',
        column: 3,
        word: 'KEDİ',
        lesson:
            'Kelimeler soldan sağa okunur. En az 3 harfli bir kelime '
            'oluşunca kendiliğinden patlar.',
      ),
      TutorialStep(
        letter: 'Ç',
        column: 5,
        word: 'ÇAY',
        lesson:
            'Kelimeler yukarıdan aşağıya da okunur. Üstteki harfler boşalan '
            'yere düşer; yeni kelime olursa zincir başlar.',
      ),
    ],
  );

  static const _english = Tutorial(
    startingRows: ['.....U', 'DO...N'],
    openingLetters: ['R', 'G', 'S', 'L', 'N', 'T'],
    steps: [
      TutorialStep(
        letter: 'G',
        column: 2,
        word: 'DOG',
        lesson:
            'Kelimeler soldan sağa okunur. En az 3 harfli bir kelime '
            'oluşunca kendiliğinden patlar.',
      ),
      TutorialStep(
        letter: 'S',
        column: 5,
        word: 'SUN',
        lesson:
            'Kelimeler yukarıdan aşağıya da okunur. Üstteki harfler boşalan '
            'yere düşer; yeni kelime olursa zincir başlar.',
      ),
    ],
  );
}
