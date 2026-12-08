import 'package:wordris_core/wordris_core.dart';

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

/// What the levels that introduce something say about it. The key is the
/// level's `script` name.
abstract final class LevelLessons {
  /// Said after each guided move of the level.
  static const afterMove = <String, List<String>>{
    'horizontal': ['Kelimeler soldan sağa okunur. En az 3 harf.'],
    'vertical': ['Yukarıdan aşağıya da okunur. En üstteki ilk harftir.'],
    'longWord': [
      'Uzun kelime daha çok puan getirir: 4 harf 1,5 kat, 5 harf 2 kat.',
    ],
    'wild': ['Joker harf eksik harfin yerine geçti. Kendi puanı 0.'],
  };

  /// The joker a level teaches, by its script name.
  static const joker = <String, JokerKind>{
    'hint': JokerKind.hint,
    'eraser': JokerKind.eraser,
    'wild': JokerKind.wild,
  };

  /// Said while the level waits for its joker to be used; the gift of the
  /// level is named in front of it the first time.
  static const beforeJoker = <JokerKind, String>{
    JokerKind.hint:
        'Joker düğmesinden İpucu\'nu seç: kurulabilecek bir '
        'kelimeyi gösterir.',
    JokerKind.eraser:
        'Tahta dolu. Joker düğmesinden Silgi\'yi seç, sonra bir '
        'harfe dokun.',
    JokerKind.wild:
        'Joker düğmesinden Joker harfi seç: her harfin yerine '
        'geçer.',
  };

  /// Said once the joker has been used.
  static const afterJoker = <JokerKind, String>{
    JokerKind.hint:
        'İpucu hamle saymaz. Bir bölümde en çok 2 joker '
        'kullanılır.',
    JokerKind.eraser: 'Silgi hamle saymaz. Taşı, buzu ve kilidi silemez.',
  };

  /// The level that teaches the Mixer: said while its stuck board waits
  /// to be mixed, and once it has been.
  static const beforeMix =
      'Bu harflerle kelime çıkmıyor. Parlayan Karıştır düğmesine dokun.';
  static const afterMix =
      'Karıştırmak hamle saymaz. Her bölümde bir kez ücretsiz.';

  /// Shown on a card when the level opens.
  static const intro = <String, String>{
    'score':
        'Her harfin köşesinde puanı yazar. Az bulunan harfler daha çok puan '
        'getirir.',
    'stone':
        'Taş kelimeye girmez. Yanındaki bir harf patlayınca kırılır. '
        'Bütün taşları kır.',
    'ice':
        'Buzlu harf kelimeye girmez. Yanında bir kelime patlayınca buz '
        'kırılır, harf serbest kalır.',
    'longGoal':
        'Bu bölümde hedefe yalnızca 4 ve daha çok harfli kelimeler sayılır. '
        'Kısa kelimeler yine patlar, yer açar.',
    'lock':
        'Kilitli harf kelimeye girer. İçinde olduğu kelime patlayınca '
        'kilit de gider.',
    'ice2':
        'Çift katlı buz iki kez kırılmalı: yanında iki ayrı patlama gerekir.',
    'minLen4':
        'Bu bölümde 3 harfli kelimeler patlamaz. En az 4 harfli kelime kur.',
  };
}
