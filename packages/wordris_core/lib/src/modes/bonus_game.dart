import 'package:meta/meta.dart';

import '../config.dart';
import '../dictionary.dart';
import '../events.dart';
import '../language.dart';
import '../mixer.dart';
import '../path_word_finder.dart';
import '../rng.dart';
import '../rules.dart';
import 'tap_select_game.dart';

/// What a bonus round earned.
enum BonusTier { none, bronze, silver, gold }

/// Seed of bonus round [number] in a language.
int bonusSeed(int number, String languageCode) {
  var language = 0;
  for (final unit in languageCode.codeUnits) {
    language = (language * 31 + unit) & 0xFFFF;
  }
  return SeededRng(
    (number * 15485863 + language * 32452843 + 17) & 0xFFFFFFFF,
  ).nextUint32();
}

/// A bonus round: a full board, words picked by hand, no new letters. It
/// cannot be lost; it ends when no word is left or the player stops, and the
/// score decides the tier.
class BonusGame extends TapSelectGame {
  BonusGame._({
    required this.number,
    required super.language,
    required super.dictionary,
    required super.seed,
  }) : super(rules: const GameRules(initialRows: 8, rainPerTurn: 0));

  /// Bonus round [number] (1 is the one after level 5). The board is drawn
  /// again, with the next seed, until it is rich enough in words.
  factory BonusGame({
    required int number,
    required Language language,
    required Dictionary dictionary,
  }) {
    final first = bonusSeed(number, language.code);
    late BonusGame game;
    for (var retry = 0; retry < maxDraws; retry++) {
      game = BonusGame._(
        number: number,
        language: language,
        dictionary: dictionary,
        seed: (first + retry) & 0xFFFFFFFF,
      );
      if (game._isRich()) break;
    }
    return game;
  }

  /// A round on a hand-drawn board ([GameSession.placeStartingRows]), for
  /// tests that need to know what is on it.
  @visibleForTesting
  factory BonusGame.fromRows({
    required List<String> rows,
    required Language language,
    required Dictionary dictionary,
    int number = 1,
  }) {
    final game = BonusGame._(
      number: number,
      language: language,
      dictionary: dictionary,
      seed: bonusSeed(number, language.code),
    );
    game.board.occupiedCells.toList().forEach(game.board.removeTile);
    game.placeStartingRows(rows);
    return game;
  }

  static const maxDraws = 40;

  final int number;

  bool _outOfWords = false;

  /// True while no word is left and the round waits for the player to mix
  /// the board or to end the round.
  bool get outOfWords => _outOfWords;

  late final PathWordFinder _accepted = PathWordFinder(
    dictionary,
    minLength: rules.minWordLength,
    everyAccepted: true,
  );

  /// True while the board holds a word the round would accept. A word of
  /// the wide layer keeps the round going like any other: the player may
  /// know it.
  bool get canSpellWord => paths.hasWord(board) || _accepted.hasWord(board);

  bool _isRich() {
    final words = paths.findWords(board).keys;
    final long = words
        .where((word) => word.runes.length >= GameConfig.bonusLongWordLength)
        .length;
    return words.length >= GameConfig.bonusMinWords &&
        long >= GameConfig.bonusMinLongWords;
  }

  /// Raw score needed for bronze, silver and gold.
  List<int> get thresholds => thresholdsFor(language.code);

  static List<int> thresholdsFor(String languageCode) =>
      GameConfig.bonusThresholds[languageCode] ??
      GameConfig.bonusThresholds['tr']!;

  BonusTier get tier => tierFor(score, language.code);

  static BonusTier tierFor(int score, String languageCode) {
    final thresholds = thresholdsFor(languageCode);
    if (score >= thresholds[2]) return BonusTier.gold;
    if (score >= thresholds[1]) return BonusTier.silver;
    if (score >= thresholds[0]) return BonusTier.bronze;
    return BonusTier.none;
  }

  @override
  List<GameEvent> submit() {
    final events = super.submit();
    if (events.isEmpty || events.first is WordRejected || isOver) {
      return events;
    }
    if (canSpellWord) return events;
    // A mix that would bring words back is offered before the round ends.
    if (planMix() != null) {
      _outOfWords = true;
      return [...events, const WordsRanOut()];
    }
    return [...events, end(GameOverReason.noWordsLeft)];
  }

  @override
  List<GameEvent> applyMix(MixPlan plan) {
    final events = super.applyMix(plan);
    if (events.isNotEmpty) _outOfWords = false;
    return events;
  }

  /// Ends a round that has run out of words and is not being mixed.
  List<GameEvent> endOutOfWords() {
    if (isOver || !_outOfWords) return const [];
    _outOfWords = false;
    return [end(GameOverReason.noWordsLeft)];
  }

  /// A bonus round has no turns to give up.
  @override
  List<GameEvent> pass() => const [];

  /// Ends the round at the player's wish.
  List<GameEvent> stop() => isOver ? const [] : [end(GameOverReason.stopped)];
}
