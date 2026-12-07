import 'language.dart';

/// Score rules: letter values x length multiplier x chain multiplier.
class Scoring {
  const Scoring._();

  /// Longer words are worth disproportionately more.
  static double lengthMultiplier(int length) {
    if (length <= 3) return 1;
    if (length == 4) return 1.5;
    if (length == 5) return 2;
    if (length == 6) return 3;
    return 5;
  }

  /// [chain] is the 1-based step of the chain reaction the word cleared in.
  static int wordScore(String word, Language language, {int chain = 1}) {
    var letterSum = 0;
    for (final rune in word.runes) {
      letterSum += language.scoreOf(String.fromCharCode(rune));
    }
    final base = (letterSum * lengthMultiplier(word.runes.length)).round();
    return base * chain;
  }
}
