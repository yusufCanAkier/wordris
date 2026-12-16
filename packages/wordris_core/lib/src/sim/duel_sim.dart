import '../dictionary.dart';
import '../duel_rival.dart';
import '../language.dart';
import '../modes/duel_game.dart';
import '../rng.dart';

/// How a pairing of two players came out over many duels.
class DuelStats {
  const DuelStats({
    required this.games,
    required this.firstWins,
    required this.secondWins,
    required this.firstScore,
    required this.secondScore,
    required this.words,
    required this.fullBoards,
  });

  final int games;
  final int firstWins;
  final int secondWins;

  /// Points of each side, all games together.
  final int firstScore;
  final int secondScore;

  /// Words completed by both sides, all games together.
  final int words;

  /// Games that ended on a full board, before the turns were up.
  final int fullBoards;

  int get draws => games - firstWins - secondWins;

  /// Share of games each side won, in percent.
  double get firstWinRate => 100 * firstWins / games;
  double get secondWinRate => 100 * secondWins / games;

  double get wordsPerGame => words / games;
}

/// Plays [games] duels between two computer players; [first] is
/// [DuelSide.first]. The side that starts is [starts], or each side every
/// other game when that is null. The same call gives the same result.
DuelStats simulateDuels(
  Language language,
  Dictionary dictionary, {
  required RivalSkill first,
  required RivalSkill second,
  int games = 200,
  int firstSeed = 1,
  DuelSide? starts,
}) {
  var firstWins = 0;
  var secondWins = 0;
  var firstScore = 0;
  var secondScore = 0;
  var words = 0;
  var fullBoards = 0;
  for (var index = 0; index < games; index++) {
    final seed = SeededRng(firstSeed + index).nextUint32();
    final game = DuelGame(
      language: language,
      dictionary: dictionary,
      seed: seed,
      starts: starts ?? (index.isEven ? DuelSide.first : DuelSide.second),
    );
    final players = {
      DuelSide.first: DuelRival(first, seed: rivalSeed(seed, 1)),
      DuelSide.second: DuelRival(second, seed: rivalSeed(seed, 2)),
    };
    while (!game.isOver) {
      final move = players[game.toMove]!.choose(game);
      if (move == null || game.drop(move.slot, move.col).isEmpty) break;
    }
    if (game.turnsLeft(DuelSide.second) > 0 ||
        game.turnsLeft(DuelSide.first) > 0) {
      fullBoards++;
    }
    switch (game.leader) {
      case DuelSide.first:
        firstWins++;
      case DuelSide.second:
        secondWins++;
      case null:
        break;
    }
    firstScore += game.scoreOf(DuelSide.first);
    secondScore += game.scoreOf(DuelSide.second);
    words += game.words.length;
  }
  return DuelStats(
    games: games,
    firstWins: firstWins,
    secondWins: secondWins,
    firstScore: firstScore,
    secondScore: secondScore,
    words: words,
    fullBoards: fullBoards,
  );
}
