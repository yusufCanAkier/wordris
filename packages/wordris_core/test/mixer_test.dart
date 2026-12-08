import 'package:test/test.dart';
import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

final english = Language.english;
final turkish = Language.turkish;

// Common short words: on a random board a shuffle often spells one.
final common = Dictionary.normalized([
  'ate', 'eat', 'tea', 'tan', 'ant', 'net', 'ten', 'one', 'ion', 'tin', //
  'sit', 'its', 'sea', 'ear', 'era', 'are', 'art', 'rat', 'tar', 'oat',
  'toe', 'not', 'ton', 'sun', 'run', 'sin', 'air', 'lie', 'oil', 'nil',
  'rain', 'tone', 'note', 'nose', 'rose', 'east', 'seat', 'tear', 'rate',
  'line', 'lion', 'iron', 'tile', 'late', 'tale', 'neat', 'earn', 'near',
], english);

final onlyCat = Dictionary(const ['CAT']);

/// A turn-based game on a hand-drawn board that deals [tray] first.
TurnBasedGame turnBased(
  List<String> rows, {
  List<String>? kinds,
  List<String> tray = const [],
  Dictionary? dictionary,
  Language? language,
  int seed = 7,
}) => TurnBasedGame(
  language: language ?? english,
  dictionary: dictionary ?? common,
  seed: seed,
  rules: GameRules(width: rows.first.length, height: rows.length),
  startingBoard: Board.fromRows(rows, kinds: kinds),
  openingLetters: tray,
);

/// An endless game that starts with letters on the board.
class StackedEndless extends RealtimeGame {
  StackedEndless(
    List<String> rows, {
    required super.dictionary,
    required super.seed,
  }) : super(language: english) {
    placeStartingRows(rows);
  }
}

/// What must hold between a board and the same board after a mix.
class Snapshot {
  Snapshot(Board board)
    : tiles = {
        for (final cell in board.occupiedCells) cell: board.tileAt(cell)!,
      };

  final Map<Cell, Tile> tiles;

  Set<Cell> get cells => tiles.keys.toSet();

  List<String> get freeLetters => [
    for (final tile in tiles.values)
      if (tile.kind == TileKind.letter) tile.letter,
  ]..sort();

  List<int> get ids => [for (final tile in tiles.values) tile.id]..sort();

  Map<Cell, Tile> get fixed => {
    for (final MapEntry(key: cell, value: tile) in tiles.entries)
      if (tile.kind != TileKind.letter) cell: tile,
  };

  int changedFrom(Snapshot before) => tiles.entries
      .where((entry) => before.tiles[entry.key]!.letter != entry.value.letter)
      .length;
}

void expectSameStack(Snapshot before, Snapshot after) {
  expect(after.cells, before.cells, reason: 'the stack changed shape');
  expect(after.freeLetters, before.freeLetters, reason: 'letters changed');
  expect(after.ids, before.ids, reason: 'tiles came or went');
  expect(after.fixed, before.fixed, reason: 'an obstacle moved');
}

String key(MixPlan? plan) => plan == null
    ? 'none'
    : [
        for (final move in plan.moves)
          '${move.tile.id}:${move.from}>${move.to}',
        '${plan.swap?.index}${plan.swap?.letter}',
      ].join(' ');

void main() {
  const stack = ['......', '......', 'RTNSLD', 'AEIOUA', 'TNRSLE', 'OIAEUN'];

  group('a mix', () {
    test('keeps the stack, the letters and the obstacles', () {
      final game = turnBased(
        const ['......', '......', 'RTNSLD', 'AEI#UA', 'TNRSLE', 'OIAEUN'],
        kinds: const [
          '......',
          '......',
          '*.....',
          '......',
          '.2..@.',
          '......',
        ],
        tray: const ['S', 'T', 'E'],
      );
      final before = Snapshot(game.board);
      final plan = game.planMix();
      expect(plan, isNotNull);
      final events = game.applyMix(plan!);
      final after = Snapshot(game.board);

      expectSameStack(before, after);
      expect(events.first, isA<TilesMixed>());
      expect(after.changedFrom(before) * 3, greaterThanOrEqualTo(20));
      expect(game.finder.findClearable(game.board), isEmpty);
      expect(game.board.isSettled, isTrue);
    });

    test('reports the tiles that changed cells, as a permutation', () {
      final game = turnBased(stack, tray: const ['S', 'T', 'E']);
      final before = Snapshot(game.board);
      final plan = game.planMix()!;
      final from = {for (final move in plan.moves) move.from};
      final to = {for (final move in plan.moves) move.to};
      expect(from, hasLength(plan.moves.length));
      expect(to, from);
      for (final move in plan.moves) {
        expect(before.tiles[move.from], move.tile);
        expect(move.from, isNot(move.to));
      }
      game.applyMix(plan);
      for (final move in plan.moves) {
        expect(game.board.tileAt(move.to), move.tile);
      }
      // A cell that kept its letter kept its tile.
      for (final MapEntry(key: cell, value: tile) in before.tiles.entries) {
        if (!to.contains(cell)) expect(game.board.tileAt(cell), tile);
      }
    });

    test('is not a move and clears nothing', () {
      final game = turnBased(stack, tray: const ['S', 'T', 'E']);
      final events = game.applyMix(game.planMix()!);
      expect(game.moves, 0);
      expect(game.score, 0);
      expect(game.words, isEmpty);
      expect(game.streak, 0);
      expect(events.whereType<WordsCleared>(), isEmpty);
      expect(events.whereType<TilesFell>(), isEmpty);
      expect([for (final tile in game.tray) tile.letter], ['S', 'T', 'E']);
    });

    test('comes out the same for the same game', () {
      final first = turnBased(stack, tray: const ['S', 'T', 'E']);
      final second = turnBased(stack, tray: const ['S', 'T', 'E']);
      expect(key(first.planMix()), key(second.planMix()));
      // Asking again, as happens around an ad, changes nothing.
      expect(key(first.planMix()), key(second.planMix()));
      first.applyMix(first.planMix()!);
      second.applyMix(second.planMix()!);
      expect(first.board.toRows(), second.board.toRows());
    });

    test('differs with the seed, the move count and the mix number', () {
      final game = turnBased(stack, tray: const ['S', 'T', 'E']);
      final other = turnBased(stack, tray: const ['S', 'T', 'E'], seed: 8);
      expect(key(game.planMix()), isNot(key(other.planMix())));
      expect(mixSeed(7, 0, 0), isNot(mixSeed(7, 1, 0)));
      expect(mixSeed(7, 0, 0), isNot(mixSeed(7, 0, 1)));
      expect(mixSeed(7, 0, 0), mixSeed(7, 0, 0));
    });

    test('picks the arrangement with most openings for the tray', () {
      final game = turnBased(stack, tray: const ['S', 'T', 'E']);
      final plan = game.planMix()!;
      expect(plan.openings, greaterThan(0));
      expect(plan.swap, isNull);
      game.applyMix(plan);
      var openings = 0;
      for (var slot = 0; slot < 3; slot++) {
        for (var col = 0; col < 6; col++) {
          if ((game.preview(slot, col)?.chains ?? 0) > 0) openings++;
        }
      }
      expect(openings, plan.openings);
    });

    test('works with Turkish letters', () {
      final game = turnBased(
        const ['.....', 'ŞIİĞÜ', 'ÇÖKAR'],
        tray: const ['K', 'A', 'Ş'],
        dictionary: Dictionary(const ['KAR', 'KIŞ', 'ÇÖK']),
        language: turkish,
      );
      final before = Snapshot(game.board);
      game.applyMix(game.planMix()!);
      expectSameStack(before, Snapshot(game.board));
      expect(game.finder.findClearable(game.board), isEmpty);
    });
  });

  group('rights', () {
    test('in English one mix is free, one more costs an ad, then none', () {
      final game = turnBased(stack, tray: const ['S', 'T', 'E']);
      final costs = <MixCost>[];
      for (var mix = 0; mix < 4; mix++) {
        costs.add(game.mixCost);
        final plan = game.planMix();
        if (plan != null) game.applyMix(plan);
      }
      expect(costs, [MixCost.free, MixCost.ad, MixCost.none, MixCost.none]);
      expect(game.mixesUsed, 2);
      expect(game.planMix(), isNull);
    });

    test('Turkish keeps two ad mixes', () {
      expect(GameConfig.adMixesFor('tr'), 2);
      expect(GameConfig.adMixesFor('en'), 1);
    });

    test('a plan is carried out once, and only in the state it is for', () {
      final game = turnBased(stack, tray: const ['S', 'T', 'E']);
      final plan = game.planMix()!;
      expect(game.applyMix(plan), isNotEmpty);
      expect(game.applyMix(plan), isEmpty);
      expect(game.mixesUsed, 1);

      final moved = turnBased(stack, tray: const ['S', 'T', 'E']);
      final early = moved.planMix()!;
      moved.drop(0, 0);
      final rows = moved.board.toRows();
      expect(moved.applyMix(early), isEmpty);
      expect(moved.board.toRows(), rows);
      expect(moved.mixesUsed, 0);
    });
  });

  group('edge cases', () {
    test('fewer than four free letters cannot be mixed', () {
      final game = turnBased(
        const ['....', 'RATE'],
        kinds: const ['....', '...@'],
        tray: const ['S', 'T', 'E'],
      );
      expect(game.canMix, isFalse);
      expect(game.planMix(), isNull);
      expect(turnBased(const ['....', 'RTNE']).canMix, isTrue);
    });

    test('letters that are all the same cannot be mixed', () {
      final game = turnBased(const ['....', 'AAAA', 'AAAA']);
      expect(game.canMix, isFalse);
      expect(game.planMix(), isNull);
      expect(turnBased(const ['....', 'AAAA', 'AAAB']).canMix, isTrue);
    });

    test('a game that is over cannot be mixed', () {
      final full = turnBased(const ['....', 'RTNS'], dictionary: onlyCat);
      for (var col = 0; col < 4; col++) {
        full.drop(0, col);
      }
      expect(full.isOver, isTrue);
      expect(full.canMix, isFalse);
      expect(full.planMix(), isNull);
    });

    test('a shuffle that spells words is repaired letter by letter', () {
      final board = Board.fromRows(const ['ATEATE', 'TEATEA', 'EATEAT']);
      final finder = WordFinder(common);
      var repaired = 0;
      for (var seed = 1; seed <= 40; seed++) {
        // One try only, so that the repair has work to do.
        final planner = MixPlanner(
          board,
          finder: finder,
          countOpenings: (_) => 0,
          tries: 1,
        );
        final shuffled = [
          for (final cell in planner.cells) board.tileAt(cell)!.letter,
        ];
        SeededRng(seed).shuffle(shuffled);
        final plain = board.copy();
        for (final (index, cell) in planner.cells.indexed) {
          plain.setTile(cell, Tile(-1, shuffled[index]));
        }
        final found = planner.arrangements(SeededRng(seed));
        if (finder.findClearable(plain).isEmpty) continue;
        if (found.isEmpty) continue;
        repaired++;
        expect(found.single.repaired, isTrue);
        final arranged = found.single.board;
        expect(finder.findClearable(arranged), isEmpty);
        expect(
          ([
            for (final cell in arranged.occupiedCells)
              arranged.tileAt(cell)!.letter,
          ]..sort()).join(),
          'AAAAAAEEEEEETTTTTT',
        );
      }
      expect(repaired, greaterThan(5));
    });

    test('a board where every arrangement spells a word is left alone', () {
      // The locked C and A read CAT, CAN, CAB or CAP with any free letter.
      final board = Board.fromRows(
        const ['..NP', 'CATB'],
        kinds: const ['....', '@@..'],
      );
      final words = Dictionary(const ['CAT', 'CAN', 'CAB', 'CAP']);
      final planner = MixPlanner(
        board,
        finder: WordFinder(words),
        countOpenings: (_) => 1,
      );
      expect(MixPlanner.mixable(board), isTrue);
      expect(planner.arrangements(SeededRng(3)), isEmpty);

      final game = TurnBasedGame(
        language: english,
        dictionary: words,
        seed: 3,
        rules: const GameRules(width: 4, height: 2),
        startingBoard: board,
      );
      expect(game.planMix(), isNull);
      expect(game.mixesUsed, 0);
      expect(game.mixCost, MixCost.free);
    });

    test('a mixed board without a move trades the dearest tray letter', () {
      // Only C helps, wherever an A ends up above a T.
      final game = turnBased(
        const ['....', 'AAAA', 'TTTT'],
        tray: const ['E', 'Z', 'E'],
        dictionary: onlyCat,
      );
      final dearest = game.tray[1];
      final plan = game.planMix()!;
      expect(plan.openings, 0);
      expect(plan.swap?.index, 1);
      expect(plan.swap?.letter, 'C');

      final events = game.applyMix(plan);
      final swap = events.whereType<HandLetterSwapped>().single;
      expect(swap.before, dearest);
      expect(swap.after, game.tray[1]);
      expect([for (final tile in game.tray) tile.letter], ['E', 'C', 'E']);
      expect([
        for (var col = 0; col < 4; col++) game.preview(1, col)?.chains ?? 0,
      ], contains(1));
      expect(game.finder.findClearable(game.board), isEmpty);
    });

    test('a mix that cannot help is not made and costs nothing', () {
      // No letter completes CAT on any arrangement of these.
      final game = turnBased(
        const ['....', 'XYZW', 'WZYX'],
        tray: const ['E', 'Z', 'E'],
        dictionary: onlyCat,
      );
      final rows = game.board.toRows();
      expect(game.canMix, isTrue);
      expect(game.planMix(), isNull);
      expect(game.mixesUsed, 0);
      expect(game.mixCost, MixCost.free);
      expect(game.board.toRows(), rows);
    });
  });

  group('in a level', () {
    const level = LevelSpec(
      id: 4,
      kind: LevelKind.tutorial,
      width: 5,
      height: 4,
      goals: [WordsGoal(4)],
      script: 'mixer',
    );
    const script = LevelScript(
      layout: ['RKAUŞ', 'ŞUARK'],
      tray: ['K', 'T', 'M'],
      mixed: ['AKRŞU', 'RŞKUA'],
    );
    final words = Dictionary(const ['KAR', 'TAR', 'KUŞ', 'TUŞ']);

    LevelGame game({LevelScript? withScript = script, int attempt = 1}) =>
        LevelGame(
          level: level,
          language: turkish,
          dictionary: words,
          attempt: attempt,
          script: withScript,
        );

    test('the first mix of a scripted board is the hand-drawn one', () {
      for (var attempt = 1; attempt <= 3; attempt++) {
        final scripted = game(attempt: attempt);
        expect(scripted.board.toRows().sublist(2), script.layout);
        final before = Snapshot(scripted.board);
        scripted.applyMix(scripted.planMix()!);
        expect(scripted.board.toRows().sublist(2), script.mixed);
        expectSameStack(before, Snapshot(scripted.board));
      }
    });

    test('once the board has changed the mix is worked out as usual', () {
      final scripted = game();
      scripted.drop(2, 0);
      final plan = scripted.planMix()!;
      scripted.applyMix(plan);
      expect(scripted.board.toRows().sublist(2), isNot(script.mixed));
      expect(scripted.finder.findClearable(scripted.board), isEmpty);
    });

    test('a hand-drawn mix that does not fit the board is ignored', () {
      final wrong = game(
        withScript: const LevelScript(
          layout: ['RKAUŞ', 'ŞUARK'],
          tray: ['K', 'T', 'M'],
          mixed: ['AKRŞU', 'RŞKUB'],
        ),
      );
      final before = Snapshot(wrong.board);
      wrong.applyMix(wrong.planMix()!);
      expectSameStack(before, Snapshot(wrong.board));
    });

    test('does not count as a move, nor towards the goal or the stars', () {
      final scripted = game();
      scripted.applyMix(scripted.planMix()!);
      expect(scripted.moves, 0);
      expect(scripted.progress.single.current, 0);
      expect(scripted.starsInReach, 1);
      scripted.drop(0, 0);
      expect(scripted.words, ['KAR']);
      expect(scripted.moves, 1);
    });

    test('a continue keeps the mixes used; a new attempt starts afresh', () {
      LevelGame attempt(int number) => LevelGame(
        level: const LevelSpec(
          id: 20,
          kind: LevelKind.normal,
          width: 4,
          height: 3,
          goals: [WordsGoal(9)],
        ),
        language: english,
        dictionary: onlyCat,
        attempt: number,
        startingBoard: Board.fromRows(const ['....', 'AXAY', 'TZTW']),
      );
      final first = attempt(1);
      first.applyMix(first.planMix()!);
      for (var col = 0; col < 4 && !first.isOver; col++) {
        first.drop(0, col);
      }
      expect(first.isLost, isTrue);
      expect(first.planMix(), isNull, reason: 'a lost level is not mixed');
      first.continueAfterLoss();
      expect(first.isOver, isFalse);
      expect(first.mixesUsed, 1);
      expect(first.mixCost, MixCost.ad);
      expect(attempt(2).mixCost, MixCost.free);
    });
  });

  group('in the endless mode', () {
    test('the falling letter and the queue stay; the stack is mixed', () {
      final game = StackedEndless(stack, dictionary: common, seed: 11);
      final piece = game.piece!;
      final cell = piece.cell;
      final upcoming = game.upcoming;
      final before = Snapshot(game.board);
      final plan = game.planMix()!;
      final events = game.applyMix(plan);

      expect(events.whereType<TilesMixed>(), hasLength(1));
      expectSameStack(before, Snapshot(game.board));
      expect(game.finder.findClearable(game.board), isEmpty);
      expect(game.piece!.tile, piece.tile);
      expect(game.piece!.cell, cell);
      if (plan.swap == null) expect(game.upcoming, upcoming);
      expect(game.moves, 0);
      expect(game.mixesUsed, 1);
    });

    test('a mixed stack without a move trades the next letter', () {
      // Find a game whose three letters in hand are not C.
      late StackedEndless game;
      for (var seed = 1; ; seed++) {
        game = StackedEndless(
          const ['......', 'AAAAAA', 'TTTTTT'],
          dictionary: onlyCat,
          seed: seed,
        );
        final hand = [game.piece!.tile, ...game.upcoming];
        if (hand.every((tile) => tile.letter != 'C')) break;
      }
      final piece = game.piece!.tile;
      final next = game.upcoming.first;
      final later = game.upcoming.last;
      final plan = game.planMix()!;
      expect(plan.swap?.index, 0);
      final events = game.applyMix(plan);
      final swap = events.whereType<HandLetterSwapped>().single;
      expect(swap.before, next);
      expect(game.upcoming.first, swap.after);
      expect(game.upcoming.first.letter, 'C');
      expect(game.upcoming.last, later);
      expect(game.piece!.tile, piece);
    });

    test('a plan made before the letter landed is dropped', () {
      final game = StackedEndless(stack, dictionary: common, seed: 11);
      final plan = game.planMix()!;
      game.hardDrop();
      expect(game.applyMix(plan), isEmpty);
      expect(game.mixesUsed, 0);
    });
  });

  group('in a bonus round', () {
    final anagrams = Dictionary(const [
      'CAT',
      'CTA',
      'ACT',
      'ATC',
      'TAC',
      'TCA',
    ]);

    BonusGame round(List<String> rows) =>
        BonusGame.fromRows(rows: rows, language: english, dictionary: anagrams);

    test('words may stand after a mix: the more the better', () {
      final game = round(const ['TXCXAX', 'XAXTXC', 'CXTXAX']);
      final before = Snapshot(game.board);
      final plan = game.planMix()!;
      expect(plan.openings, greaterThan(0));
      expect(plan.swap, isNull);
      game.tap(const Cell(0, 7));
      game.applyMix(plan);
      expectSameStack(before, Snapshot(game.board));
      expect(game.selection, isEmpty, reason: 'the selection is dropped');
      expect(game.paths.hasWord(game.board), isTrue);
      expect(game.moves, 0);
    });

    test('a mix that brings no word is not made', () {
      final game = round(const ['XYZWXY']);
      expect(game.canMix, isTrue);
      expect(game.planMix(), isNull);
      expect(game.mixCost, MixCost.free);
    });

    List<GameEvent> spell(BonusGame game, List<Cell> cells) {
      cells.forEach(game.tap);
      return game.submit();
    }

    test('running out of words offers a mix before the round ends', () {
      final game = round(const ['T.....', 'CATCXA']);
      final events = spell(game, const [Cell(0, 7), Cell(1, 7), Cell(2, 7)]);
      expect(events.last, isA<WordsRanOut>());
      expect(game.isOver, isFalse);
      expect(game.outOfWords, isTrue);
      expect(game.board.toRows().last, 'T..CXA');

      final mixed = game.applyMix(game.planMix()!);
      expect(mixed.single, isA<TilesMixed>());
      expect(game.outOfWords, isFalse);
      expect(game.paths.hasWord(game.board), isTrue);
      expect(game.mixCost, MixCost.ad);

      // The last word leaves one letter: nothing to mix, so the round ends.
      final word = game.paths.findWords(game.board).values.first;
      final last = spell(game, word);
      expect((last.last as GameEnded).reason, GameOverReason.noWordsLeft);
      expect(game.words, hasLength(2));
    });

    test('turning the mix down ends the round', () {
      final game = round(const ['T.....', 'CATCXA']);
      expect(game.endOutOfWords(), isEmpty, reason: 'words are left');
      spell(game, const [Cell(0, 7), Cell(1, 7), Cell(2, 7)]);
      final events = game.endOutOfWords();
      expect((events.single as GameEnded).reason, GameOverReason.noWordsLeft);
      expect(game.isOver, isTrue);
      expect(game.mixesUsed, 0);
      expect(game.endOutOfWords(), isEmpty);
    });

    test('the round ends at once when no mix is left to offer', () {
      final game = round(const ['TX....', 'CATCXA', 'CATCXA']);
      for (var mix = 0; mix < 1 + GameConfig.adMixesFor('en'); mix++) {
        game.applyMix(game.planMix()!);
      }
      expect(game.mixCost, MixCost.none);
      var guard = 0;
      while (!game.isOver && guard++ < 10) {
        final words = game.paths.findWords(game.board);
        final events = spell(game, words.values.first);
        expect(events.whereType<WordsRanOut>(), isEmpty);
      }
      expect(game.isOver, isTrue);
    });
  });

  group('the bot', () {
    const level = LevelSpec(
      id: 25,
      kind: LevelKind.hard,
      width: 6,
      height: 6,
      prefillRows: 3,
      goals: [WordsGoal(40)],
    );
    final fragments = FragmentIndex(common);

    ({LevelGame game, BotOutcome outcome, List<MixPlan?> tries}) play(
      int attempt, {
      int? mixes,
    }) {
      final game = LevelGame(
        level: level,
        language: english,
        dictionary: common,
        attempt: attempt,
      );
      final tries = <MixPlan?>[];
      final bot = LevelBot(fragments);
      final rng = SeededRng(attempt);
      final outcome = mixes == null
          ? bot.play(game, rng)
          : bot.play(game, rng, mixes: mixes, onMix: tries.add);
      return (game: game, outcome: outcome, tries: tries);
    }

    test('does not mix unless told to', () {
      for (var attempt = 1; attempt <= 20; attempt++) {
        final plain = play(attempt);
        final none = play(attempt, mixes: 0);
        expect(plain.game.mixesUsed, 0);
        expect(none.tries, isEmpty);
        expect(none.outcome.moves, plain.outcome.moves);
        expect(none.outcome.score, plain.outcome.score);
      }
    });

    test('mixes a crowded board, as often as it may and no more', () {
      var mixed = 0;
      for (var attempt = 1; attempt <= 20; attempt++) {
        final one = play(attempt, mixes: 1);
        final three = play(attempt, mixes: 3);
        expect(one.game.mixesUsed, lessThanOrEqualTo(1));
        expect(three.game.mixesUsed, lessThanOrEqualTo(3));
        expect(
          three.tries.whereType<MixPlan>(),
          hasLength(three.game.mixesUsed),
        );
        mixed += three.game.mixesUsed;
      }
      expect(mixed, greaterThan(20));
    });

    test('uses the jokers it holds, two a game at most', () {
      var used = 0;
      for (var attempt = 1; attempt <= 20; attempt++) {
        for (final (hints, wilds, erasers) in const [
          (2, 0, 0),
          (0, 2, 0),
          (0, 0, 2),
          (2, 2, 2),
        ]) {
          final game = LevelGame(
            level: level,
            language: english,
            dictionary: common,
            attempt: attempt,
          );
          LevelBot(fragments).play(
            game,
            SeededRng(attempt),
            hints: hints,
            wilds: wilds,
            erasers: erasers,
          );
          expect(game.jokersUsed, lessThanOrEqualTo(GameConfig.jokersPerGame));
          expect(game.offeredWild, isNull);
          expect(game.mixesUsed, 0);
          used += game.jokersUsed;
        }
      }
      expect(used, greaterThan(40));
    });
  });

  group('property', () {
    test('1,000 random full boards: a mix never leaves a word', () {
      final finder = WordFinder(common);
      final letters = SeededRng(99);
      final pool = [
        for (final MapEntry(key: letter, value: count)
            in english.letterCounts.entries)
          for (var i = 0; i < count; i++) letter,
      ];
      var mixed = 0;
      var useless = 0;
      var repaired = 0;
      for (var seed = 0; seed < 1000; seed++) {
        // Full boards, some with obstacles; words that happen to stand on
        // them are broken up by the mix like any other.
        final board = Board(6, 8);
        var id = 1;
        for (var row = 0; row < 8; row++) {
          for (var col = 0; col < 6; col++) {
            final kind = seed % 4 == 0
                ? switch (letters.nextInt(12)) {
                    0 => TileKind.stone,
                    1 => TileKind.ice,
                    2 => TileKind.lock,
                    _ => TileKind.letter,
                  }
                : TileKind.letter;
            board.setTile(
              Cell(col, row),
              kind == TileKind.stone
                  ? Tile.stone(id++)
                  : Tile(id++, pool[letters.nextInt(pool.length)], kind),
            );
          }
        }
        final before = Snapshot(board);
        // Every fifth board gets a planner that rarely finds a clean
        // shuffle, so that the repair is tried as well.
        final planner = MixPlanner(
          board,
          finder: finder,
          countOpenings: (_) => 0,
          tries: seed % 5 == 0 ? 1 : GameConfig.mixTries,
        );
        final found = planner.arrangements(SeededRng(seed));
        if (found.isEmpty) {
          useless++;
          continue;
        }
        mixed++;
        if (seed % 5 == 0 && found.first.repaired) repaired++;
        for (final arrangement in found) {
          expect(
            finder.findClearable(arrangement.board),
            isEmpty,
            reason: 'seed $seed\n${arrangement.board}',
          );
        }
        // Carry the first one out the way a game does.
        for (final move in planner.movesFor(found.first)) {
          board.setTile(move.to, move.tile);
        }
        expectSameStack(before, Snapshot(board));
        expect(board.toRows(), found.first.board.toRows());
        expect(finder.findClearable(board), isEmpty);
      }
      expect(mixed, greaterThan(900));
      expect(repaired, greaterThan(50));
      expect(mixed + useless, 1000);
    });

    test('games mixed at random moments keep their invariants', () {
      var mixes = 0;
      var swaps = 0;
      for (var seed = 0; seed < 150; seed++) {
        final game = TurnBasedGame(
          language: english,
          dictionary: common,
          seed: seed,
          startingRows: const ['RTNSLD', 'AEIOUA', 'TNRSLE'],
        );
        final choices = SeededRng(seed + 500);
        while (!game.isOver && game.moves < 60) {
          if (choices.nextInt(6) == 0) {
            final before = Snapshot(game.board);
            final score = game.score;
            final moves = game.moves;
            final plan = game.planMix();
            if (plan != null) {
              final events = game.applyMix(plan);
              mixes++;
              if (plan.swap != null) swaps++;
              expect(events, isNotEmpty);
              expectSameStack(before, Snapshot(game.board));
              expect(game.finder.findClearable(game.board), isEmpty);
              expect(game.score, score);
              expect(game.moves, moves);
              expect(game.tray, hasLength(3));
            }
          }
          final columns = [
            for (var col = 0; col < game.board.width; col++)
              if (game.canDrop(col)) col,
          ];
          game.drop(
            choices.nextInt(3),
            columns[choices.nextInt(columns.length)],
          );
        }
      }
      // At most three mixes a game.
      expect(mixes, inInclusiveRange(200, 450));
      expect(swaps, lessThan(mixes));
    });
  });
}
