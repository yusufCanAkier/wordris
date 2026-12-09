import 'package:meta/meta.dart';

import '../board.dart';
import '../cell.dart';
import '../config.dart';
import '../dictionary.dart';
import '../events.dart';
import '../language.dart';
import '../letter_generator.dart';
import '../mixer.dart';
import '../resolver.dart';
import '../rng.dart';
import '../rules.dart';
import '../tile.dart';
import '../word_finder.dart';

/// State every prototype mechanic shares: a board, a score and the list of
/// words made so far. Subclasses add their own way of getting letters onto
/// the board.
abstract class GameSession {
  GameSession({
    required this.language,
    required this.dictionary,
    required this.seed,
    this.rules = const GameRules(),
  }) : board = Board(rules.width, rules.height),
       finder = WordFinder(dictionary, minLength: rules.minWordLength),
       generator = LetterGenerator(
         language: language,
         seed: seed,
         dealing: rules.dealing,
         dictionary: dictionary,
       );

  final Language language;
  final Dictionary dictionary;
  final int seed;
  final GameRules rules;
  final Board board;
  final WordFinder finder;
  final LetterGenerator generator;

  int _score = 0;
  int _bestChain = 0;
  int _moves = 0;
  int _streak = 0;
  int _bestStreak = 0;
  bool _isOver = false;
  int _nextTileId = 1;
  final List<String> _words = [];

  int get score => _score;

  /// Longest chain reaction so far (1 = a single clear).
  int get bestChain => _bestChain;

  /// Letters the player has put on the board, or turns taken.
  int get moves => _moves;

  /// Moves in a row, up to now, that each cleared at least one word.
  int get streak => _streak;

  int get bestStreak => _bestStreak;

  bool get isOver => _isOver;

  /// Every word cleared so far, oldest first.
  List<String> get words => List.unmodifiable(_words);

  String? get longestWord {
    String? longest;
    for (final word in _words) {
      if (longest == null || word.length > longest.length) longest = word;
    }
    return longest;
  }

  /// The result of the most recent [settle].
  Resolution? lastResolution;

  /// Scales the score of every word; 1 unless a mode says otherwise.
  double get scoreMultiplier => 1;

  @protected
  Tile newTile(String letter, [TileKind kind = TileKind.letter]) =>
      kind == TileKind.stone
      ? Tile.stone(_nextTileId++)
      : Tile(_nextTileId++, letter, kind);

  /// Starts from the tiles of [start] (a level's board); they get ids of
  /// this session.
  @protected
  void adoptBoard(Board start) {
    if (start.width != board.width || start.height != board.height) {
      throw ArgumentError('the starting board has the wrong size');
    }
    if (!start.isSettled) {
      throw ArgumentError('the starting board leaves tiles in the air');
    }
    for (final cell in start.occupiedCells) {
      final tile = start.tileAt(cell)!;
      board.setTile(cell, newTile(tile.letter, tile.kind));
    }
  }

  @protected
  void countMove() => _moves++;

  /// Books whether the move just made cleared a word.
  @protected
  void trackStreak({required bool scored}) {
    _streak = scored ? _streak + 1 : 0;
    if (_streak > _bestStreak) _bestStreak = _streak;
  }

  /// Puts letters on the board before play starts. [rows] are text rows, top
  /// row first, `.` for an empty cell; fewer rows than the board's height
  /// fill it from the bottom.
  @protected
  void placeStartingRows(List<String> rows) {
    if (rows.length > board.height) {
      throw ArgumentError('more starting rows than the board has rows');
    }
    final offset = board.height - rows.length;
    for (var index = 0; index < rows.length; index++) {
      final letters = rows[index].split('');
      if (letters.length != board.width) {
        throw ArgumentError(
          'starting row "${rows[index]}" has the wrong width',
        );
      }
      for (var col = 0; col < letters.length; col++) {
        if (letters[col] == '.' || letters[col] == ' ') continue;
        board.setTile(Cell(col, offset + index), newTile(letters[col]));
      }
    }
    if (!board.isSettled) {
      throw ArgumentError('starting rows leave letters hanging in the air');
    }
  }

  @protected
  void addScore(int points, {required List<String> words, int chains = 1}) {
    _score += points;
    _words.addAll(words);
    if (chains > _bestChain) _bestChain = chains;
  }

  /// Runs the clear / fall chain reaction and books the result. Pass
  /// [isMove] false when it is not the player's move that is settling.
  @protected
  List<GameEvent> settle({bool isMove = true}) {
    final resolution = resolveBoard(
      board,
      finder,
      language,
      scoreMultiplier: scoreMultiplier,
    );
    lastResolution = resolution;
    if (isMove) trackStreak(scored: resolution.chains > 0);
    if (resolution.chains > 0) {
      addScore(
        resolution.score,
        words: resolution.words,
        chains: resolution.chains,
      );
    }
    return resolution.events;
  }

  @protected
  GameEnded end(GameOverReason reason) {
    _isOver = true;
    return GameEnded(reason);
  }

  /// Ends the session without a [GameEnded] event (a level that was won).
  @protected
  void finish() => _isOver = true;

  /// Takes a lost game back into play (after a "continue").
  @protected
  void resume() => _isOver = false;

  // ---- Mixer -------------------------------------------------------------

  int _mixes = 0;

  /// Mixes carried out in this game.
  int get mixesUsed => _mixes;

  /// What the next mix costs: the first ones are free, the next ones an ad
  /// each, and then there are none left.
  MixCost get mixCost {
    if (_mixes < GameConfig.freeMixes) return MixCost.free;
    if (_mixes < GameConfig.freeMixes + GameConfig.adMixesFor(language.code)) {
      return MixCost.ad;
    }
    return MixCost.none;
  }

  /// True when the board has enough on it to mix. Whether a mix would do
  /// any good is only known once [planMix] has been asked.
  bool get canMix => !isOver && MixPlanner.mixable(board);

  /// True when a mixed board may not hold a word that clears on its own.
  /// Not so where the player picks the words.
  @protected
  bool get mixKeepsWordsOut => true;

  /// How many ways of making a word [arranged] leaves the player.
  @protected
  int countMixOpenings(Board arranged);

  /// The letters the player holds, soonest first, when a mix may exchange
  /// one of them; empty in a mode without a hand.
  @protected
  List<Tile> get mixHand => const [];

  /// The place in [mixHand] a mix exchanges when it has to.
  @protected
  int get mixSwapIndex => 0;

  /// Puts [tile] in place [index] of the hand.
  @protected
  void replaceInHand(int index, Tile tile) {}

  /// The letters a hand-made mix of this board puts on [cells], when there
  /// is one (a scripted level); null otherwise.
  @protected
  List<String>? scriptedMix(List<Cell> cells) => null;

  /// Called once a mix has been carried out.
  @protected
  void onMixed() {}

  /// The hand letters, each once, that complete a word when dropped into
  /// some column of [arranged], with the columns they do it in.
  @protected
  Map<String, Set<int>> dropOpenings(Board arranged, Iterable<Tile> hand) {
    final openings = <String, Set<int>>{};
    for (final tile in hand) {
      if (openings.containsKey(tile.letter)) continue;
      final columns = openings[tile.letter] = <int>{};
      for (var col = 0; col < arranged.width; col++) {
        final row = arranged.landingRow(col);
        if (row == null) continue;
        final cell = Cell(col, row);
        arranged.setTile(cell, Tile(-1, tile.letter));
        if (finder.findThrough(arranged, cell).isNotEmpty) columns.add(col);
        arranged.setTile(cell, null);
      }
    }
    return openings;
  }

  /// Works out what a mix would do now, without doing it: the same state
  /// always gives the same plan, so an ad can be shown in between. Null
  /// when the board cannot be mixed or no mix would leave a word to make.
  ///
  /// [candidates] overrides how many shuffles are compared
  /// ([GameConfig.mixCandidates]); the measuring tools use it.
  MixPlan? planMix({int? candidates}) {
    if (!canMix || mixCost == MixCost.none) return null;
    final planner = MixPlanner(
      board,
      finder: mixKeepsWordsOut ? finder : null,
      countOpenings: countMixOpenings,
      candidates: candidates ?? GameConfig.mixCandidatesFor(language.code),
    );
    final rng = SeededRng(mixSeed(seed, _mixes, moves));
    final scripted = scriptedMix(planner.cells);
    final fixed = scripted == null ? null : planner.fixed(scripted);
    final found = fixed != null ? [fixed] : planner.arrangements(rng);
    if (found.isEmpty) return null;

    var best = found.first;
    for (final arrangement in found) {
      if (arrangement.openings > best.openings) best = arrangement;
    }
    MixPlan plan(MixArrangement arrangement, [HandSwap? swap]) => MixPlan(
      moves: planner.movesFor(arrangement),
      openings: arrangement.openings,
      swap: swap,
      repaired: arrangement.repaired,
      mixIndex: _mixes,
      moveCount: moves,
    );
    if (best.openings > 0) return plan(best);

    // No letter in hand completes a word on any of them: one hand letter is
    // exchanged for a letter that does, on the first board that has one.
    if (mixHand.isEmpty) return null;
    for (final arrangement in found) {
      final helpful = generator.helpfulLetters(arrangement.board, finder);
      if (helpful.isEmpty) continue;
      return plan(
        arrangement,
        HandSwap(mixSwapIndex, helpful[rng.nextInt(helpful.length)]),
      );
    }
    return null;
  }

  /// Carries out [plan]. It is not a move: nothing clears, nothing falls,
  /// the move count and the streak stay. Returns nothing when the plan is
  /// not for the game as it stands.
  List<GameEvent> applyMix(MixPlan plan) {
    if (isOver ||
        mixCost == MixCost.none ||
        plan.mixIndex != _mixes ||
        plan.moveCount != moves) {
      return const [];
    }
    for (final move in plan.moves) {
      board.setTile(move.to, move.tile);
    }
    _mixes++;
    final events = <GameEvent>[TilesMixed(plan.moves)];
    final swap = plan.swap;
    if (swap != null) {
      final before = mixHand[swap.index];
      final after = newTile(swap.letter);
      replaceInHand(swap.index, after);
      events.add(HandLetterSwapped(before, after));
    }
    onMixed();
    return events;
  }

  /// Makes room on a full board: removes the top [perColumn] plain letters
  /// of every column (obstacles stay), lets the rest fall and clears any
  /// word that forms.
  @protected
  List<GameEvent> makeRoom({required int perColumn}) {
    final removed = <Cell, Tile>{};
    for (var col = 0; col < board.width; col++) {
      var taken = 0;
      for (var row = 0; row < board.height && taken < perColumn; row++) {
        final tile = board.at(col, row);
        if (tile == null || tile.kind != TileKind.letter) continue;
        removed[Cell(col, row)] = tile;
        taken++;
      }
    }
    return _removeAndSettle(removed);
  }

  /// Removes every tile of [row] and lets the rest fall.
  @protected
  List<GameEvent> clearRow(int row) => _removeAndSettle({
    for (var col = 0; col < board.width; col++)
      if (board.at(col, row) != null) Cell(col, row): board.at(col, row)!,
  });

  List<GameEvent> _removeAndSettle(Map<Cell, Tile> removed) {
    if (removed.isEmpty) return [];
    removed.keys.forEach(board.removeTile);
    final moves = board.applyGravity();
    return [
      TilesRemoved(removed),
      if (moves.isNotEmpty) TilesFell(moves),
      ...settle(isMove: false),
    ];
  }
}
