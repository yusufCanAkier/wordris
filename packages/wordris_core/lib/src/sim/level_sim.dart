import '../config.dart';
import '../dictionary.dart';
import '../language.dart';
import '../level.dart';
import '../level_builder.dart';
import '../modes/level_game.dart';
import '../rng.dart';
import 'bot.dart';

/// How a level played out over many bot games.
class LevelStats {
  LevelStats({
    required this.games,
    required this.wins,
    required List<int> winningMoves,
    required this.totalScore,
    required this.totalWords,
    required this.totalMoves,
  }) : winningMoves = List.unmodifiable(winningMoves..sort());

  final int games;
  final int wins;

  /// Move counts of the games that were won, ascending.
  final List<int> winningMoves;
  final int totalScore;
  final int totalWords;
  final int totalMoves;

  /// Share of games won, in percent.
  double get passRate => 100 * wins / games;

  double get pointsPerWord => totalWords == 0 ? 0 : totalScore / totalWords;

  double get movesPerWord => totalWords == 0 ? 0 : totalMoves / totalWords;

  /// The move count at [fraction] of the way through the winning games.
  int movesAt(double fraction) {
    if (winningMoves.isEmpty) return 0;
    final index = (winningMoves.length * fraction).floor();
    return winningMoves[index < winningMoves.length ? index : index - 1];
  }

  int get medianMoves => movesAt(0.5);

  /// The star thresholds these games give.
  StarThresholds get stars {
    final three = movesAt(GameConfig.threeStarPercentile);
    final two = movesAt(GameConfig.twoStarPercentile);
    final least = three + GameConfig.minStarGap;
    return StarThresholds(three: three, two: two < least ? least : two);
  }
}

/// Plays [level] [games] times with a bot that notices a scoring move with
/// probability [notice]. Attempt numbers run from 1, so the games are the
/// ones a player would get; the same call gives the same result.
LevelStats simulateLevel(
  LevelSpec level,
  Language language,
  Dictionary dictionary,
  FragmentIndex fragments, {
  int games = 200,
  double notice = 0.4,
  LevelScript? script,
  int moveCap = 250,
}) {
  final board = buildLevelBoard(level, language, dictionary, script: script);
  final bot = LevelBot(fragments, notice: notice, moveCap: moveCap);
  var wins = 0;
  var score = 0;
  var words = 0;
  var moves = 0;
  final winningMoves = <int>[];
  for (var attempt = 1; attempt <= games; attempt++) {
    final game = LevelGame(
      level: level,
      language: language,
      dictionary: dictionary,
      attempt: attempt,
      script: script,
      startingBoard: board,
    );
    // The level that teaches the Mixer has the player mix first.
    if (script != null && script.mixed.isNotEmpty) {
      final plan = game.planMix();
      if (plan != null) game.applyMix(plan);
    }
    final outcome = bot.play(
      game,
      SeededRng((game.seed ^ 0x5F3759DF) & 0xFFFFFFFF),
    );
    score += outcome.score;
    words += outcome.words;
    moves += outcome.moves;
    if (outcome.won) {
      wins++;
      winningMoves.add(outcome.moves);
    }
  }
  return LevelStats(
    games: games,
    wins: wins,
    winningMoves: winningMoves,
    totalScore: score,
    totalWords: words,
    totalMoves: moves,
  );
}
