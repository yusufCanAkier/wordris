import 'config.dart';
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
    this.crowdedBoardAssist = 1,
    this.previewCount = 2,
    this.startFallMs = GameConfig.endlessStartFallMs,
    this.minFallMs = GameConfig.endlessMinFallMs,
    this.fallStepMs = GameConfig.endlessFallStepMs,
    this.wordsPerLevel = GameConfig.endlessWordsPerStage,
    this.dangerRows = GameConfig.endlessDangerRows,
    this.dangerSlowdown = GameConfig.endlessDangerSlowdown,
    this.stageScoreBonus = GameConfig.endlessStageBonus,
    this.maxScoreMultiplier = GameConfig.endlessMaxMultiplier,
    this.assistStepPerStage = 0,
    this.minAssistChance = 0,
    this.initialRows = 4,
    this.rainPerTurn = 4,
  });

  /// The endless mode as designed: the assist starts lower than in a free
  /// turn-based game and thins out stage by stage.
  static const endless = GameRules(
    assistChance: GameConfig.endlessStartAssist,
    assistStepPerStage: GameConfig.endlessAssistStep,
    minAssistChance: GameConfig.endlessMinAssist,
  );

  final int width;
  final int height;
  final int minWordLength;

  /// Turn-based: letters on offer at once.
  final int traySize;

  /// How letters are chosen; see [LetterDealing].
  final LetterDealing dealing;

  /// Chance of a letter that completes a word on the current board. With
  /// [LetterDealing.boardAware] it applies only while the player holds no
  /// such letter.
  final double assistChance;

  /// [LetterDealing.boardAware] only: how far a filling board raises
  /// [assistChance] towards certainty (0 = not at all, 1 = a full board
  /// always gets a finishing letter). Levels that are meant to be hard
  /// because the board is full set this to 0.
  final double crowdedBoardAssist;

  /// Real-time: upcoming letters shown to the player.
  final int previewCount;

  /// Real-time: time per row at the start, the fastest it gets, and how much
  /// faster each level is. The defaults are the speed curve of the game
  /// design (650 ms down to 350 ms, 25 ms every 5 words).
  final int startFallMs;
  final int minFallMs;
  final int fallStepMs;

  /// Real-time: cleared words per stage.
  final int wordsPerLevel;

  /// Real-time: while a column is within [dangerRows] cells of the top, a
  /// row takes [dangerSlowdown] times as long.
  final int dangerRows;
  final double dangerSlowdown;

  /// Real-time: every stage after the first adds this much to the score
  /// multiplier, up to [maxScoreMultiplier].
  final double stageScoreBonus;
  final double maxScoreMultiplier;

  /// Real-time: every stage after the first takes this much off
  /// [assistChance], down to [minAssistChance].
  final double assistStepPerStage;
  final double minAssistChance;

  /// Tap-select: rows filled at the start.
  final int initialRows;

  /// Tap-select: letters that fall in after every turn.
  final int rainPerTurn;
}
