import '../board.dart';
import '../cell.dart';
import '../config.dart';
import '../events.dart';
import '../path_word_finder.dart';
import '../scoring.dart';
import '../tile.dart';
import '../word_finder.dart';
import 'game_session.dart';

/// A letter waiting above the board and the column it will fall into.
class IncomingTile {
  const IncomingTile(this.tile, this.col);

  final Tile tile;
  final int col;
}

/// The bonus mode: the board starts partly filled. The player spells a
/// word by selecting touching tiles (diagonals count) and submits it; nothing
/// clears on its own. After every turn the announced letters fall in. The
/// game ends when a letter falls into a column that is already full.
class TapSelectGame extends GameSession {
  TapSelectGame({
    required super.language,
    required super.dictionary,
    required super.seed,
    super.rules,
  }) {
    for (
      var row = board.height - rules.initialRows;
      row < board.height;
      row++
    ) {
      for (var col = 0; col < board.width; col++) {
        board.setTile(Cell(col, row), newTile(generator.next()));
      }
    }
    _announceRain();
  }

  final List<Cell> _selection = [];
  List<IncomingTile> _incoming = const [];

  /// Finds the words the player could pick.
  late final PathWordFinder paths = PathWordFinder(
    dictionary,
    minLength: rules.minWordLength,
  );

  /// Played without jokers.
  @override
  bool get allowsJokers => false;

  /// Words here clear only when the player picks them, so a mix may leave
  /// any number standing: the more the better.
  @override
  bool get mixKeepsWordsOut => false;

  @override
  int countMixOpenings(Board arranged) =>
      paths.findWords(arranged, limit: GameConfig.mixPathWords).length;

  /// The letters under a selection are no longer the ones that were picked.
  @override
  void onMixed() => _selection.clear();

  /// Selected cells in spelling order.
  List<Cell> get selection => List.unmodifiable(_selection);

  /// The letters that fall in after the next turn.
  List<IncomingTile> get incoming => List.unmodifiable(_incoming);

  String get currentWord =>
      _selection.map((cell) => board.tileAt(cell)!.letter).join();

  /// A word the player spells counts when either layer of the dictionary
  /// has it.
  bool get isCurrentWordValid =>
      _selection.length >= rules.minWordLength &&
      dictionary.accepts(currentWord);

  /// Score [currentWord] would earn if submitted now.
  int get currentWordScore => Scoring.wordScore(currentWord, language);

  /// Handles a tap on [cell]:
  /// - a tile touching the end of the selection extends it,
  /// - the last selected tile is taken back,
  /// - an earlier selected tile cuts the selection back to it,
  /// - any other tile starts a new selection.
  ///
  /// Returns true when the selection changed.
  bool tap(Cell cell) {
    if (isOver || !board.contains(cell) || board.isEmptyAt(cell)) return false;
    final index = _selection.indexOf(cell);
    if (index == _selection.length - 1 && index >= 0) {
      _selection.removeLast();
    } else if (index >= 0) {
      _selection.removeRange(index + 1, _selection.length);
    } else if (_selection.isEmpty || _selection.last.isAdjacentTo(cell)) {
      _selection.add(cell);
    } else {
      _selection
        ..clear()
        ..add(cell);
    }
    return true;
  }

  /// Handles the finger sliding onto [cell] while selecting: extends the
  /// selection onto a touching tile, or takes the last tile back when the
  /// finger returns to the one before it. Returns true when the selection
  /// changed.
  bool dragOver(Cell cell) {
    if (isOver || !board.contains(cell) || board.isEmptyAt(cell)) return false;
    if (_selection.isEmpty) {
      _selection.add(cell);
      return true;
    }
    if (_selection.length >= 2 && _selection[_selection.length - 2] == cell) {
      _selection.removeLast();
      return true;
    }
    if (!_selection.contains(cell) && _selection.last.isAdjacentTo(cell)) {
      _selection.add(cell);
      return true;
    }
    return false;
  }

  void clearSelection() => _selection.clear();

  /// Submits the selected word. A valid word clears and ends the turn; an
  /// invalid one only resets the selection.
  List<GameEvent> submit() {
    if (isOver || _selection.isEmpty) return const [];
    final word = currentWord;
    if (!isCurrentWordValid) {
      _selection.clear();
      return [WordRejected(word)];
    }

    final cells = List<Cell>.of(_selection);
    _selection.clear();
    final score = Scoring.wordScore(word, language);
    final removed = <Tile>[for (final cell in cells) board.removeTile(cell)!];
    addScore(score, words: [word]);
    trackStreak(scored: true);

    final events = <GameEvent>[
      WordsCleared(
        chain: 1,
        words: [
          ClearedWord(
            word: word,
            cells: cells,
            axis: WordAxis.path,
            score: score,
          ),
        ],
        removed: removed,
      ),
    ];
    final moves = board.applyGravity();
    if (moves.isNotEmpty) events.add(TilesFell(moves));
    events.addAll(_endTurn());
    return events;
  }

  /// Ends the turn without a word, e.g. when the player sees none.
  List<GameEvent> pass() {
    if (isOver) return const [];
    _selection.clear();
    trackStreak(scored: false);
    return _endTurn();
  }

  List<GameEvent> _endTurn() {
    countMove();
    final landed = <TilePlaced>[];
    var overflowed = false;
    for (final incoming in _incoming) {
      final row = board.landingRow(incoming.col);
      if (row == null) {
        overflowed = true;
        continue;
      }
      final cell = Cell(incoming.col, row);
      board.setTile(cell, incoming.tile);
      landed.add(TilePlaced(incoming.tile, cell));
    }
    final events = <GameEvent>[if (landed.isNotEmpty) TilesRained(landed)];
    if (overflowed) {
      _incoming = const [];
      events.add(end(GameOverReason.columnOverflow));
    } else {
      _announceRain();
    }
    return events;
  }

  void _announceRain() {
    final columns = [for (var col = 0; col < board.width; col++) col];
    generator.rng.shuffle(columns);
    final count = rules.rainPerTurn.clamp(0, board.width);
    final chosen = columns.sublist(0, count)..sort();
    _incoming = [
      for (final col in chosen) IncomingTile(newTile(generator.next()), col),
    ];
  }
}
