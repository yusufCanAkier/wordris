import 'board.dart';
import 'cell.dart';
import 'config.dart';
import 'rng.dart';
import 'tile.dart';
import 'word_finder.dart';

/// What the next mix of a game costs.
enum MixCost {
  /// One is still free in this game.
  free,

  /// The free ones are used; the next is the reward of an ad.
  ad,

  /// Every mix of this game has been used.
  none,
}

/// A letter in the player's hand that a mix exchanges, so that the mixed
/// board has a move in it.
class HandSwap {
  const HandSwap(this.index, this.letter);

  /// Which letter of the hand goes: a tray slot, or a place in the queue of
  /// upcoming letters.
  final int index;

  /// The letter that takes its place.
  final String letter;
}

/// One way of handing the free letters of a board out again.
class MixArrangement {
  MixArrangement._(
    this.cells,
    this.letters,
    this.board,
    this.openings, {
    this.repaired = false,
  });

  /// The cells of the free letters, in reading order.
  final List<Cell> cells;

  /// The letter each of [cells] gets.
  final List<String> letters;

  /// The board as it would be. Its free letters carry no real tile ids.
  final Board board;

  /// How many ways of making a word the arrangement leaves the player; what
  /// counts as one depends on the mode.
  final int openings;

  /// True when no shuffle would do and this one was put right by hand.
  final bool repaired;
}

/// A mix that has been worked out and not yet carried out. It belongs to the
/// state of the game it was made for.
class MixPlan {
  const MixPlan({
    required this.moves,
    required this.openings,
    required this.mixIndex,
    required this.moveCount,
    this.swap,
    this.repaired = false,
  });

  /// The tiles that change cells. Together they are a permutation: every
  /// cell one tile leaves, another takes.
  final List<TileMove> moves;

  final int openings;

  /// The hand letter that is exchanged because the mixed board would
  /// otherwise have no move in it.
  final HandSwap? swap;

  /// True when no shuffle would do and the arrangement was put right by
  /// hand ([MixArrangement.repaired]).
  final bool repaired;

  /// The number of mixes and of moves made before this one.
  final int mixIndex;
  final int moveCount;
}

/// Seed of mix number [mixIndex] (from 0) of a game after [moves] moves.
/// The game's own seed already tells levels and attempts apart.
int mixSeed(int seed, int mixIndex, int moves) =>
    ((seed & 0xFFFFFFFF) ^
        (((mixIndex + 1) * 40503) & 0xFFFFFFFF) ^
        (((moves + 1) * 2654435) & 0xFFFFFFFF)) &
    0xFFFFFFFF;

/// Works out what a mix does to a board: the free letters are handed out
/// again among their own cells. Nothing else moves, so the shape of the
/// stack stays as it is.
class MixPlanner {
  /// With a [finder] no arrangement may hold a word that would clear on its
  /// own. [countOpenings] rates an arranged board.
  MixPlanner(
    this.board, {
    required this.countOpenings,
    this.finder,
    this.tries = GameConfig.mixTries,
    this.candidates = GameConfig.defaultMixCandidates,
  }) : cells = freeCells(board) {
    _letters = [for (final cell in cells) board.tileAt(cell)!.letter];
  }

  final Board board;
  final WordFinder? finder;
  final int Function(Board arranged) countOpenings;

  /// Shuffles tried, and how many acceptable ones are enough.
  final int tries;
  final int candidates;

  /// The cells of the free letters, in reading order.
  final List<Cell> cells;
  late final List<String> _letters;

  /// The cells whose letters a mix hands out again: plain letters and wild
  /// letters. Stones, ice and locked letters stay as they are.
  static List<Cell> freeCells(Board board) => [
    for (final cell in board.occupiedCells)
      if (board.tileAt(cell)!.isFree) cell,
  ];

  /// False when there is too little to mix: fewer than
  /// [GameConfig.mixMinTiles] free letters, or all of them the same.
  static bool mixable(Board board) {
    String? first;
    var count = 0;
    var differ = false;
    for (final cell in board.occupiedCells) {
      final tile = board.tileAt(cell)!;
      if (!tile.isFree) continue;
      count++;
      first ??= tile.letter;
      if (tile.letter != first) differ = true;
    }
    return count >= GameConfig.mixMinTiles && differ;
  }

  /// The arrangements that keep to the rules, in the order they were found:
  /// shuffles first; if none of them will do, one shuffle repaired by hand.
  /// Empty when the board cannot be mixed.
  List<MixArrangement> arrangements(SeededRng rng) {
    if (!mixable(board)) return const [];
    final accepted = <MixArrangement>[];
    var last = _letters;
    for (
      var attempt = 0;
      attempt < tries && accepted.length < candidates;
      attempt++
    ) {
      final letters = List.of(_letters);
      rng.shuffle(letters);
      last = letters;
      if (_changed(letters) * GameConfig.mixMinChangedShare < cells.length) {
        continue;
      }
      final arranged = _place(letters);
      if (_hasWord(arranged)) continue;
      accepted.add(_rate(letters, arranged));
    }
    if (accepted.isEmpty) {
      final repaired = _repair(List.of(last), rng);
      if (repaired != null) accepted.add(repaired);
    }
    return accepted;
  }

  /// The arrangement that puts [letters] on [cells], if that is a mix of
  /// this board that keeps to the rules; null otherwise.
  MixArrangement? fixed(List<String> letters) {
    if (!mixable(board) || letters.length != cells.length) return null;
    final have = [..._letters]..sort();
    final want = [...letters]..sort();
    for (var i = 0; i < have.length; i++) {
      if (have[i] != want[i]) return null;
    }
    if (_changed(letters) == 0) return null;
    final arranged = _place(letters);
    if (_hasWord(arranged)) return null;
    return _rate(letters, arranged);
  }

  /// Breaks up the words of a shuffle one at a time: a letter of the word
  /// changes places with a free letter outside it.
  MixArrangement? _repair(List<String> letters, SeededRng rng) {
    final finder = this.finder;
    if (finder == null) return null;
    final index = {for (var i = 0; i < cells.length; i++) cells[i]: i};
    var arranged = _place(letters);
    for (var swap = 0; swap < GameConfig.mixRepairSwaps; swap++) {
      final words = finder.findClearable(arranged);
      if (words.isEmpty) break;
      final word = words.first;
      final inside = [
        for (final cell in word.cells)
          if (index.containsKey(cell)) index[cell]!,
      ];
      final outside = [
        for (var i = 0; i < cells.length; i++)
          if (!word.cells.contains(cells[i])) i,
      ];
      // A word of locked letters only, or one that uses every free letter,
      // cannot be broken up this way.
      if (inside.isEmpty || outside.isEmpty) return null;
      final from = inside[rng.nextInt(inside.length)];
      final to = outside[rng.nextInt(outside.length)];
      final letter = letters[from];
      letters[from] = letters[to];
      letters[to] = letter;
      arranged = _place(letters);
    }
    if (_hasWord(arranged) || _changed(letters) == 0) return null;
    return _rate(letters, arranged, repaired: true);
  }

  MixArrangement _rate(
    List<String> letters,
    Board arranged, {
    bool repaired = false,
  }) => MixArrangement._(
    cells,
    letters,
    arranged,
    countOpenings(arranged),
    repaired: repaired,
  );

  bool _hasWord(Board arranged) =>
      finder != null && finder!.findClearable(arranged).isNotEmpty;

  int _changed(List<String> letters) {
    var changed = 0;
    for (var i = 0; i < letters.length; i++) {
      if (letters[i] != _letters[i]) changed++;
    }
    return changed;
  }

  Board _place(List<String> letters) {
    final arranged = board.copy();
    for (var i = 0; i < cells.length; i++) {
      arranged.setTile(
        cells[i],
        letters[i] == Tile.wildMark
            ? const Tile.wild(-1)
            : Tile(-1, letters[i]),
      );
    }
    return arranged;
  }

  /// The tiles that have to change cells for [arrangement] to come about. A
  /// cell that keeps its letter keeps its tile.
  List<TileMove> movesFor(MixArrangement arrangement) {
    final letters = arrangement.letters;
    // The tiles that leave their cell, by letter, in reading order.
    final leaving = <String, List<int>>{};
    for (var i = 0; i < cells.length; i++) {
      if (letters[i] != _letters[i]) {
        leaving.putIfAbsent(_letters[i], () => []).add(i);
      }
    }
    final moves = <TileMove>[];
    for (var i = 0; i < cells.length; i++) {
      if (letters[i] == _letters[i]) continue;
      final from = leaving[letters[i]]!.removeAt(0);
      moves.add(TileMove(board.tileAt(cells[from])!, cells[from], cells[i]));
    }
    return moves;
  }
}
