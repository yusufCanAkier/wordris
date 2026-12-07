/// Tunable numbers shared by the prototype mechanics. Defaults follow the
/// starting values in the design analysis (section 4.3).
class GameRules {
  const GameRules({
    this.width = 6,
    this.height = 8,
    this.minWordLength = 3,
    this.traySize = 3,
    this.assistChance = 0.3,
    this.previewCount = 2,
    this.startFallMs = 800,
    this.minFallMs = 280,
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

  /// Chance that a generated letter is picked to complete a word on the
  /// current board instead of coming straight from the bag.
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
