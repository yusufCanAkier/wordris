import 'package:wordris_core/wordris_core.dart';

import 'l10n/texts.dart';

/// One guided move: drop [letter] into [column].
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

/// The guided opening of a level: one move at a time is pointed out, and
/// what it showed is said in a sentence.
class Tutorial {
  const Tutorial(this.steps);

  /// The guided moves of [script], with the lessons of the level it
  /// belongs to.
  factory Tutorial.fromScript(LevelScript script, String scriptName) {
    final lessons = LevelLessons.afterMove[scriptName] ?? const <String>[];
    return Tutorial([
      for (final (index, move) in script.moves.indexed)
        TutorialStep(
          letter: move.letter,
          column: move.column,
          word: move.word,
          lesson: index < lessons.length ? lessons[index] : '${move.word}!',
        ),
    ]);
  }

  final List<TutorialStep> steps;
}

/// What the levels that introduce something say about it, in the language
/// the game speaks. The key is the level's `script` name.
abstract final class LevelLessons {
  /// Said after each guided move of the level.
  static Map<String, List<String>> get afterMove => texts.lessonsAfterMove;

  /// The joker a level teaches, by its script name.
  static const joker = <String, JokerKind>{
    'hint': JokerKind.hint,
    'eraser': JokerKind.eraser,
    'wild': JokerKind.wild,
  };

  /// Said while the level waits for its joker to be used; the gift of the
  /// level is named in front of it the first time.
  static Map<JokerKind, String> get beforeJoker => texts.lessonsBeforeJoker;

  /// Said once the joker has been used.
  static Map<JokerKind, String> get afterJoker => texts.lessonsAfterJoker;

  /// The level that teaches the Mixer: said while its stuck board waits
  /// to be mixed, and once it has been.
  static String get beforeMix => texts.lessonBeforeMix;
  static String get afterMix => texts.lessonAfterMix;

  /// Shown on a card when the level opens.
  static Map<String, String> get intro => texts.lessonIntros;
}
