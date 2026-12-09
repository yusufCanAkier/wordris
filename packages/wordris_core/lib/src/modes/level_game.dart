import '../board.dart';
import '../cell.dart';
import '../config.dart';
import '../events.dart';
import '../level.dart';
import '../level_builder.dart';
import '../resolver.dart';
import '../rules.dart';
import '../tile.dart';
import 'turn_based_game.dart';

/// How far one goal of a level has come.
class GoalProgress {
  const GoalProgress(this.goal, this.current, this.target);

  final Goal goal;

  /// For an obstacle goal: obstacles cleared so far.
  final int current;
  final int target;

  bool get done => current >= target;

  /// 0 to 1.
  double get fraction => target == 0 ? 1 : (current / target).clamp(0, 1);
}

/// One attempt at a map level: the turn-based game on the level's board,
/// played until its goals are met (won) or the board is full (lost).
///
/// There is no move or time limit; the number of moves only decides the
/// stars.
class LevelGame extends TurnBasedGame {
  /// [attempt] numbers the tries at this level from 1: the board is the
  /// same every time, the letters dealt differ. [assistBonus] is added to
  /// the level's assist (the help after repeated losses).
  LevelGame({
    required this.level,
    required super.language,
    required super.dictionary,
    this.attempt = 1,
    this.script,
    double assistBonus = 0,
    Board? startingBoard,
  }) : _obstaclesAtStart = startingBoard?.obstacleCount ?? level.obstacleCount,
       super(
         seed: attemptSeed(level.id, language.code, attempt),
         rules: GameRules(
           width: level.width,
           height: level.height,
           minWordLength: level.minWordLength,
           assistChance:
               (level.assist +
                       assistBonus +
                       (GameConfig.assistDelta[language.code] ?? 0))
                   .clamp(0, 1),
           crowdedBoardAssist: GameConfig.levelCrowdedAssist,
         ),
         startingBoard:
             startingBoard ??
             buildLevelBoard(level, language, dictionary, script: script),
         openingLetters: script?.tray ?? const [],
       );

  final LevelSpec level;
  final int attempt;
  final LevelScript? script;
  final int _obstaclesAtStart;

  bool _won = false;
  bool _continued = false;
  int _longWordsMissed = 0;

  bool get isWon => _won;

  bool get isLost => isOver && !_won;

  /// True once "continue" has been used in this attempt.
  bool get continued => _continued;

  bool get canContinue => isLost && !_continued;

  /// The first levels cannot be lost.
  bool get unlosable => level.id <= GameConfig.unlosableLevels;

  int get obstaclesLeft => board.obstacleCount;

  /// Words cleared that were too short to count for a long-word goal.
  int get shortWordsWhileLongWanted => _longWordsMissed;

  int wordsOfLength(int minLength) =>
      words.where((word) => word.runes.length >= minLength).length;

  List<GoalProgress> get progress => [
    for (final goal in level.goals)
      switch (goal) {
        ScoreGoal() => GoalProgress(goal, score, goal.pointsFor(language.code)),
        WordsGoal() => GoalProgress(goal, words.length, goal.count),
        LongWordsGoal() => GoalProgress(
          goal,
          wordsOfLength(goal.minLen),
          goal.count,
        ),
        ObstaclesGoal() => GoalProgress(
          goal,
          _obstaclesAtStart - obstaclesLeft,
          _obstaclesAtStart,
        ),
      },
  ];

  bool get goalsMet => progress.every((goal) => goal.done);

  /// Overall progress towards the goals, 0 to 1.
  double get goalFraction {
    final all = progress;
    return all.fold(0.0, (sum, goal) => sum + goal.fraction) / all.length;
  }

  StarThresholds? get starThresholds => level.starsFor(language.code);

  /// Stars the attempt has earned; null until the level is won.
  int? get stars {
    if (!_won) return null;
    final thresholds = starThresholds;
    if (thresholds == null) return 1;
    return thresholds.starsFor(moves, continued: _continued);
  }

  /// The most stars still within reach at the current move count.
  int get starsInReach {
    final thresholds = starThresholds;
    if (thresholds == null) return 1;
    return thresholds.starsFor(moves + 1, continued: _continued);
  }

  @override
  List<GameEvent> afterMove() {
    final cleared = lastResolution?.words ?? const <String>[];
    final wanted = level.longWordLength;
    if (wanted > 0) {
      _longWordsMissed += cleared
          .where((word) => word.runes.length < wanted)
          .length;
    }
    return _judge();
  }

  List<GameEvent> _judge() {
    if (goalsMet) {
      _won = true;
      finish();
      return const [GoalsCompleted()];
    }
    if (!board.isFull) return const [];
    if (unlosable) return clearRow(0);
    return [end(GameOverReason.boardFull)];
  }

  /// Takes a lost attempt back into play, once: the top letters of every
  /// column go, the tray is dealt afresh with letters that help, and the
  /// score, the goal progress and the move count stay.
  List<GameEvent> continueAfterLoss() {
    if (!canContinue) return const [];
    _continued = true;
    resume();
    return [
      ...makeRoom(perColumn: GameConfig.continueTilesPerColumn),
      redealTray(mustHelp: true),
      ..._judge(),
    ];
  }

  /// A level that teaches the Mixer draws the mixed board by hand. It is
  /// used for the first mix, as long as the letters still lie as the level
  /// laid them out.
  @override
  List<String>? scriptedMix(List<Cell> cells) {
    final rows = script?.mixed ?? const <String>[];
    if (rows.isEmpty || mixesUsed > 0) return null;
    final offset = board.height - rows.length;
    final letters = <String>[];
    for (final cell in cells) {
      final row = cell.row - offset;
      if (row < 0) return null;
      // Every letter is one UTF-16 unit.
      letters.add(rows[row].substring(cell.col, cell.col + 1));
    }
    return letters;
  }

  @override
  String chooseLetter(List<String> hand, {bool mustHelp = false}) =>
      generator.nextFor(
        board,
        finder,
        assistChance: mustHelp ? 1 : rules.assistChance,
        crowdedBoardAssist: rules.crowdedBoardAssist,
        hand: hand,
        helpfulTiers: _helpfulTiers,
        mustHelp: mustHelp,
      );

  /// Letters that help, most wanted first: ones that damage an obstacle
  /// while the level asks for that, ones that complete a long enough word
  /// while it asks for that, then ones that complete any word.
  Iterable<List<String>> _helpfulTiers() sync* {
    if (level.hasObstacleGoal && obstaclesLeft > 0) {
      yield _lettersWhere((outcome) => outcome.obstacleHits > 0);
    }
    for (final goal in level.goals) {
      if (goal is LongWordsGoal &&
          goal.minLen > rules.minWordLength &&
          wordsOfLength(goal.minLen) < goal.count) {
        yield _lettersWhere(
          (outcome) =>
              outcome.words.any((word) => word.runes.length >= goal.minLen),
        );
      }
    }
    yield generator.helpfulLetters(board, finder);
  }

  List<String> _lettersWhere(bool Function(Resolution outcome) test) {
    final letters = <String>[];
    for (final letter in language.alphabet) {
      for (var col = 0; col < board.width; col++) {
        final outcome = previewDrop(
          board,
          col,
          Tile(-1, letter),
          finder,
          language,
        );
        if (outcome != null && outcome.chains > 0 && test(outcome)) {
          letters.add(letter);
          break;
        }
      }
    }
    return letters;
  }
}
