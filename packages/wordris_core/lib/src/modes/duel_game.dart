import '../board.dart';
import '../config.dart';
import '../dictionary.dart';
import '../events.dart';
import '../language.dart';
import '../letter_generator.dart';
import '../rng.dart';
import '../rules.dart';
import '../tile.dart';
import '../word_finder.dart';
import 'turn_based_game.dart';

/// The two sides of a duel.
enum DuelSide {
  first,
  second;

  DuelSide get other => this == first ? second : first;
}

/// Two sides, one board, one tray: they take turns dropping a tray letter
/// into a column, and whoever drops the letter that completes a word gets
/// its points, with everything the fall sets off after it. A letter one
/// side leaves in the tray is there for the other to take.
///
/// Each side has [turnsPerSide] turns; the higher score wins. There are no
/// jokers and no Mixer.
class DuelGame extends TurnBasedGame {
  /// [starts] moves first. Without [startingRows] the board opens with
  /// [GameConfig.duelStartRows] rows of letters that make no word
  /// ([duelOpening]).
  DuelGame({
    required super.language,
    required super.dictionary,
    required super.seed,
    this.starts = DuelSide.first,
    this.turnsPerSide = GameConfig.duelTurnsPerSide,
    super.rules = duelRules,
    List<String>? startingRows,
    super.openingLetters,
  }) : _toMove = starts,
       super(
         startingRows:
             startingRows ??
             duelOpening(
               language,
               dictionary,
               seed,
               width: rules.width,
               minWordLength: rules.minWordLength,
             ),
       );

  /// The rules of a duel: the board of a free game, with less help from
  /// the dealer.
  static const duelRules = GameRules(
    assistChance: GameConfig.duelAssist,
    crowdedBoardAssist: 0,
  );

  final DuelSide starts;
  final int turnsPerSide;

  DuelSide _toMove;
  DuelSide? _lastMover;
  final List<int> _scores = [0, 0];
  final List<int> _turns = [0, 0];
  final List<int> _streaks = [0, 0];
  final List<int> _bestChains = [0, 0];
  final List<List<String>> _wordsBySide = [[], []];
  final Map<int, DuelSide> _owners = {};

  /// The side whose turn it is; once the game is over, the side that
  /// would have been next.
  DuelSide get toMove => _toMove;

  /// The side that made the last move; null before the first.
  DuelSide? get lastMover => _lastMover;

  int scoreOf(DuelSide side) => _scores[side.index];

  int turnsTaken(DuelSide side) => _turns[side.index];

  int turnsLeft(DuelSide side) => turnsPerSide - _turns[side.index];

  /// The round being played, from 1: both sides move once in a round.
  int get round {
    final played = _turns[starts.other.index];
    return played >= turnsPerSide ? turnsPerSide : played + 1;
  }

  /// The words [side] completed, oldest first.
  List<String> wordsOf(DuelSide side) =>
      List.unmodifiable(_wordsBySide[side.index]);

  /// The longest word of [side] that may be displayed
  /// ([Dictionary.isHidden]).
  String? longestWordOf(DuelSide side) {
    String? longest;
    for (final word in _wordsBySide[side.index]) {
      if (dictionary.isHidden(word)) continue;
      if (longest == null || word.length > longest.length) longest = word;
    }
    return longest;
  }

  int bestChainOf(DuelSide side) => _bestChains[side.index];

  /// Who put [tile] on the board; null for a letter the board opened with
  /// and for one still in the tray.
  DuelSide? ownerOf(Tile tile) => _owners[tile.id];

  /// The side that is ahead; null on a tie.
  DuelSide? get leader {
    final first = _scores[DuelSide.first.index];
    final second = _scores[DuelSide.second.index];
    if (first == second) return null;
    return first > second ? DuelSide.first : DuelSide.second;
  }

  /// The side that won; null while the game is on and for a draw.
  DuelSide? get winner => isOver ? leader : null;

  bool get isDraw => isOver && leader == null;

  @override
  bool get allowsJokers => false;

  @override
  bool get canMix => false;

  /// Moves in a row, up to now, in which the side that moved last
  /// completed a word.
  @override
  int get streak {
    final mover = _lastMover;
    return mover == null ? 0 : _streaks[mover.index];
  }

  @override
  List<GameEvent> drop(int trayIndex, int col) {
    if (trayIndex < 0 || trayIndex >= tray.length || !canDrop(col)) {
      return const [];
    }
    _owners[tray[trayIndex].id] = _toMove;
    return super.drop(trayIndex, col);
  }

  @override
  List<GameEvent> afterMove() {
    final mover = _toMove;
    final side = mover.index;
    final resolution = lastResolution;
    _turns[side]++;
    _lastMover = mover;
    if (resolution != null && resolution.chains > 0) {
      _scores[side] += resolution.score;
      _wordsBySide[side].addAll(resolution.words);
      _streaks[side]++;
      if (resolution.chains > _bestChains[side]) {
        _bestChains[side] = resolution.chains;
      }
    } else {
      _streaks[side] = 0;
    }
    _toMove = mover.other;
    if (turnsLeft(DuelSide.first) <= 0 && turnsLeft(DuelSide.second) <= 0) {
      return [end(GameOverReason.turnsDone)];
    }
    return [if (board.isFull) end(GameOverReason.boardFull)];
  }
}

/// The rows a duel opens with: [rows] full rows of letters, drawn as often
/// as they come up in the word list, that hold no word. The same [seed]
/// gives the same rows. Empty when no such rows are found.
List<String> duelOpening(
  Language language,
  Dictionary dictionary,
  int seed, {
  int width = 6,
  int rows = GameConfig.duelStartRows,
  int minWordLength = 3,
}) {
  if (rows <= 0) return const [];
  final rng = SeededRng((seed ^ 0x5DEECE66) & 0xFFFFFFFF);
  final counts = LetterGenerator.countsFromDictionary(language, dictionary);
  final finder = WordFinder(dictionary, minLength: minWordLength);
  for (var attempt = 0; attempt < 200; attempt++) {
    final opening = [
      for (var row = 0; row < rows; row++)
        [
          for (var col = 0; col < width; col++)
            LetterGenerator.weightedLetter(rng, counts, language.alphabet),
        ].join(),
    ];
    if (finder.findAll(Board.fromRows(opening)).isEmpty) return opening;
  }
  return const [];
}
