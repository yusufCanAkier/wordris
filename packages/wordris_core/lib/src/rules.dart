import 'letter_generator.dart';

/// Tunable numbers shared by the game modes. A level or a mode variant is a
/// [GameRules] with some of these changed.
class GameRules {
  const GameRules({
    this.width = 6,
    this.height = 8,
    this.minWordLength = 3,
    this.traySize = 3,
    this.dealing = LetterDealing.boardAware,
    this.assistChance = 0.5,
    this.previewCount = 2,
    this.startFallMs = 1000,
    this.minFallMs = 320,
    this.fallStepMs = 40,
    this.wordsPerLevel = 3,
    this.initialRows = 4,
    this.rainPerTurn = 4,
  });

  final int width;
  final int height;
  final int minWordLength;

  /// Turn-based: letters on offer at once.
  final int traySize;

  /// How letters are chosen; see [LetterDealing].
  final LetterDealing dealing;

  /// Chance of a letter that completes a word on the current board. With
  /// [LetterDealing.boardAware] it applies only while the player holds no
  /// such letter, and grows as the board fills.
  final double assistChance;

  /// Real-time: upcoming letters shown to the player.
  final int previewCount;

  /// Real-time: time per row at the start, the fastest it gets, and how much
  /// faster each level is.
  final int startFallMs;
  final int minFallMs;
  final int fallStepMs;

  /// Real-time: cleared words per speed level.
  final int wordsPerLevel;

  /// Tap-select: rows filled at the start.
  final int initialRows;

  /// Tap-select: letters that fall in after every turn.
  final int rainPerTurn;
}
