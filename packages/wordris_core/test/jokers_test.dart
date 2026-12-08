import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

final english = Language.english;

final words = Dictionary(const [
  'CAT', 'CATS', 'EAT', 'RAT', 'OAT', 'TAR', 'ART', 'TEA', 'SEA', 'ERA', //
  'STAR', 'TEAR', 'RATE', 'STONE', 'TRAIN', 'LATER',
]);

final noWords = Dictionary(const []);

final finder = WordFinder(words, wildLetters: english.commonFirst);

TurnBasedGame turnBased(
  List<String> rows, {
  List<String>? kinds,
  List<String> tray = const ['X', 'X', 'X'],
  Dictionary? dictionary,
}) => TurnBasedGame(
  language: english,
  dictionary: dictionary ?? words,
  seed: 7,
  rules: GameRules(
    width: rows.first.length,
    height: rows.length,
    assistChance: 0,
  ),
  startingBoard: Board.fromRows(rows, kinds: kinds),
  openingLetters: tray,
);

LevelGame level(
  List<String> rows, {
  List<String>? kinds,
  List<String> tray = const ['X', 'X', 'X'],
  List<Goal> goals = const [WordsGoal(9)],
}) => LevelGame(
  level: LevelSpec(
    id: 20,
    kind: LevelKind.normal,
    width: rows.first.length,
    height: rows.length,
    goals: goals,
  ),
  language: english,
  dictionary: words,
  script: LevelScript(tray: tray),
  startingBoard: Board.fromRows(rows, kinds: kinds),
);

/// An endless game that starts with letters on the board.
class StackedEndless extends RealtimeGame {
  StackedEndless(List<String> rows, {Dictionary? dictionary, super.seed = 3})
    : super(
        language: english,
        dictionary: dictionary ?? words,
        rules: const GameRules(assistChance: 0),
      ) {
    placeStartingRows(rows);
  }
}

List<String> letters(TurnBasedGame game) => [
  for (final tile in game.tray) tile.letter,
];

/// Ticks until the falling letter has landed; what happened then.
List<GameEvent> land(RealtimeGame game) {
  for (var i = 0; i < 40; i++) {
    final events = game.tick();
    if (events.isNotEmpty) return events;
  }
  fail('the letter never landed');
}

void main() {
  group('the wild letter', () {
    test('stands for the letter that makes a word and scores nothing', () {
      final board = Board.fromRows(['....', 'CA*.']);
      final result = resolveBoard(board, finder, english);

      expect(result.words, ['CAT']);
      final cleared = result.events.whereType<WordsCleared>().single.words;
      expect(cleared.single.wilds, 1);
      expect(cleared.single.usesWild, isTrue);
      expect(result.score, Scoring.wordScore('CA', english));
      expect(result.score, lessThan(Scoring.wordScore('CAT', english)));
      expect(board.isEmpty, isTrue);
    });

    test('counts for the length of the word', () {
      // 4 letters: x1.5. S, T and R are worth 1 each.
      expect(Scoring.wordScore('STAR', english, wilds: const [2]), 5);
      expect(Scoring.wordScore('STAR', english), 6);
    });

    test('two wild letters can stand in one word, three cannot', () {
      final two = finder.findAll(Board.fromRows(['C**']));
      expect(two.single.word, 'CAT');
      expect(two.single.wilds, [1, 2]);

      expect(finder.findAll(Board.fromRows(['***'])), isEmpty);
      expect(finder.findAll(Board.fromRows(['*T*N*'])), isEmpty);
    });

    test('reads down a column as well', () {
      final found = finder.findAll(Board.fromRows(['T', '*', 'A']));
      expect(found.single.word, 'TEA');
      expect(found.single.axis, WordAxis.vertical);
    });

    test('makes the longest word it can', () {
      final result = resolveBoard(Board.fromRows(['*TAR']), finder, english);
      expect(result.words, ['STAR']);
    });

    test('of words of one length takes the commonest letter', () {
      final fits = [
        for (final letter in english.commonFirst)
          if (words.contains('${letter}AT')) letter,
      ];
      expect(fits, ['E', 'O', 'R', 'C']);

      final found = finder.findAll(Board.fromRows(['*AT']));
      expect(found.single.word, 'EAT');
    });

    test('is found by a finder without wild letters as no word', () {
      expect(WordFinder(words).findAll(Board.fromRows(['CA*'])), isEmpty);
    });

    test('goes into the tray as a fourth letter and back out', () {
      final game = turnBased(['....', 'XX..'], tray: const ['S', 'T', 'R']);

      final offered = game.offerWild().single as WildOffered;
      expect(offered.slot, 3);
      expect(game.tray, hasLength(4));
      expect(game.tray.last.isWild, isTrue);
      expect(game.offeredWild, same(offered.tile));
      expect(game.jokersUsed, 0);
      expect(game.offerWild(), isEmpty, reason: 'one at a time');

      final back = game.withdrawWild().single as WildWithdrawn;
      expect(back.tile, same(offered.tile));
      expect(letters(game), ['S', 'T', 'R']);
      expect(game.offeredWild, isNull);
      expect(game.jokersUsed, 0, reason: 'taking it back uses nothing');
      expect(game.withdrawWild(), isEmpty);
    });

    test('is a move once dropped, and the tray stays as it was', () {
      final game = turnBased(['....', 'CA..'], tray: const ['S', 'X', 'R']);
      game.offerWild();
      final events = game.drop(3, 2);

      expect(events.whereType<WordsCleared>().single.words.single.word, 'CAT');
      expect(game.moves, 1);
      expect(game.jokersUsed, 1);
      expect(letters(game), ['S', 'X', 'R']);
      expect(game.offeredWild, isNull);
      expect(game.words, ['CAT']);
      expect(game.score, Scoring.wordScore('CA', english));
    });

    test('waits on the board when it makes no word', () {
      final game = turnBased(['....', 'C...'], tray: const ['A', 'X', 'X']);
      game.offerWild();
      game.drop(3, 2);

      expect(game.board.at(2, 1)!.isWild, isTrue);
      expect(game.board.toRows(), ['....', 'C.*.']);
      expect(game.score, 0);
      expect(game.jokersUsed, 1);

      // The A between them spells CAT with the waiting letter.
      final events = game.drop(0, 1);
      expect(events.whereType<WordsCleared>().single.words.single.word, 'CAT');
      expect(game.board.isEmpty, isTrue);
    });

    test('in a word keeps it out of the long-word count', () {
      final withWild = turnBased(['.....', 'STO.E'], tray: const ['X']);
      withWild.offerWild();
      withWild.drop(withWild.tray.length - 1, 3);
      expect(withWild.words, ['STONE']);
      expect(withWild.earnedLongWord, isFalse);

      final plain = turnBased(['.....', 'STO.E'], tray: const ['N']);
      plain.drop(0, 3);
      expect(plain.words, ['STONE']);
      expect(plain.earnedLongWord, isTrue);
    });

    test('counts towards the goal of a level', () {
      final game = level(['....', 'CA..'], goals: const [WordsGoal(1)]);
      game.offerWild();
      final events = game.drop(game.tray.length - 1, 2);

      expect(events.last, isA<GoalsCompleted>());
      expect(game.isWon, isTrue);
    });

    test('is one of the letters a mix hands out again', () {
      final game = turnBased(
        ['......', 'ST*ZXQ', 'ZXQXZX'],
        tray: const ['T', 'A', 'E'],
      );
      final plan = game.planMix();
      expect(plan, isNotNull);
      game.applyMix(plan!);

      final wilds = [
        for (final cell in game.board.occupiedCells)
          if (game.board.tileAt(cell)!.isWild) cell,
      ];
      expect(wilds, hasLength(1));
      expect(game.board.tileCount, 12);
      expect(resolveBoard(game.board.copy(), game.finder, english).chains, 0);
    });

    test('in the tray counts as any letter when openings are counted', () {
      final game = turnBased(['....', 'CA..'], tray: const ['X', 'Q', 'Z']);
      expect(game.countMixOpenings(game.board), 0);
      game.offerWild();
      expect(game.countMixOpenings(game.board), 1);
    });

    test('takes the place of the falling letter in the endless game', () {
      final game = StackedEndless(['CA....']);
      final before = game.piece!.tile;
      final turned = game.turnPieceWild().single as PieceTurnedWild;

      expect(turned.before, same(before));
      expect(game.piece!.tile, same(turned.after));
      expect(game.piece!.tile.isWild, isTrue);
      expect(game.jokersUsed, 1);
      expect(game.turnPieceWild(), isEmpty, reason: 'it is wild already');

      expect(game.moveTowards(2), isTrue);
      final events = land(game);
      expect(events.whereType<WordsCleared>().single.words.single.word, 'CAT');
      expect(game.score, Scoring.wordScore('CA', english));
    });
  });

  group('the eraser', () {
    test('takes a letter off for no points and lets the rest fall', () {
      final game = turnBased(['Q..', 'Z..', 'X..']);
      final events = game.erase(const Cell(0, 2));

      final erased = events.first as TileErased;
      expect(erased.cell, const Cell(0, 2));
      expect(erased.tile.letter, 'X');
      expect(events.whereType<TilesFell>().single.moves, hasLength(2));
      expect(game.board.toRows(), ['...', 'Q..', 'Z..']);
      expect(game.score, 0);
      expect(game.moves, 0, reason: 'not a move');
      expect(game.jokersUsed, 1);
    });

    test('clears the words the fall makes, at the usual score', () {
      final game = turnBased(['C..', 'XAT']);
      final events = game.erase(const Cell(0, 1));

      final cleared = events.whereType<WordsCleared>().single;
      expect(cleared.chain, 1);
      expect(cleared.words.single.word, 'CAT');
      expect(game.score, Scoring.wordScore('CAT', english));
      expect(game.words, ['CAT']);
      expect(game.board.isEmpty, isTrue);
      expect(game.moves, 0);
    });

    test('carries a chain on like a move does', () {
      // Without the X the C falls and CAT clears; the T and the E above
      // then drop onto the A and spell TEA down the column.
      final game = turnBased(['..T', 'C.E', 'XAT', 'QXA']);
      final events = game.erase(const Cell(0, 2));

      final steps = events.whereType<WordsCleared>().toList();
      expect([for (final step in steps) step.chain], [1, 2]);
      expect(game.words, ['CAT', 'TEA']);
      expect(
        game.score,
        Scoring.wordScore('CAT', english) +
            Scoring.wordScore('TEA', english, chain: 2),
      );
      expect(game.board.toRows(), ['...', '...', '...', 'QX.']);
      expect(game.bestChain, 2);
    });

    test('does nothing to an obstacle or an empty cell', () {
      final game = turnBased(['....', 'A#BC'], kinds: const ['....', '..*@']);
      for (final cell in const [Cell(1, 1), Cell(2, 1), Cell(3, 1)]) {
        expect(game.canErase(cell), isFalse, reason: '$cell');
        expect(game.erase(cell), isEmpty, reason: '$cell');
      }
      expect(game.canErase(const Cell(0, 0)), isFalse);
      expect(game.erase(const Cell(0, 0)), isEmpty);
      expect(game.canErase(const Cell(9, 9)), isFalse);
      expect(game.jokersUsed, 0, reason: 'nothing was used');
      expect(game.board.toRows(), ['....', 'A#BC']);

      expect(game.canErase(const Cell(0, 1)), isTrue);
    });

    test('takes a waiting wild letter', () {
      final game = turnBased(['...', 'X*.']);
      expect(game.erase(const Cell(1, 1)).first, isA<TileErased>());
      expect(game.board.toRows(), ['...', 'X..']);
    });

    test('can win a level and counts no move doing it', () {
      final game = level(['C..', 'XAT'], goals: const [WordsGoal(1)]);
      final events = game.erase(const Cell(0, 1));

      expect(events.last, isA<GoalsCompleted>());
      expect(game.isWon, isTrue);
      expect(game.moves, 0);
    });

    test('works in the endless game while a letter falls', () {
      final game = StackedEndless(['C.....', 'XAT...']);
      final piece = game.piece!.cell;
      final events = game.erase(const Cell(0, 7));

      expect(events.whereType<WordsCleared>().single.words.single.word, 'CAT');
      expect(game.piece!.cell, piece);
      expect(game.jokersUsed, 1);
    });
  });

  group('the hint', () {
    test('shows the move with the longest word', () {
      final game = turnBased(
        ['.........', 'CA...STA.'],
        tray: const ['T', 'R', 'X'],
      );
      final move = game.takeHint()!;

      expect((move.slot, move.col), (1, 8));
      expect(move.words, ['STAR']);
      expect(game.jokersUsed, 1);
      expect(game.moves, 0, reason: 'not a move');
    });

    test('of words of one length shows the one that scores most', () {
      final game = turnBased(['.......', 'RA..CA.'], tray: const ['T']);
      final move = game.takeHint()!;

      expect(move.col, 6);
      expect(move.words, ['CAT']);
    });

    test('puts a move that damages an obstacle first when that is the '
        'goal', () {
      const rows = ['.........', 'CA.#.STA.'];
      final clearing = level(
        rows,
        tray: const ['T', 'R', 'X'],
        goals: const [ObstaclesGoal()],
      );
      final move = clearing.takeHint()!;
      expect((move.slot, move.col), (0, 2));
      expect(move.words, ['CAT']);

      final counting = level(rows, tray: const ['T', 'R', 'X']);
      expect(counting.takeHint()!.words, ['STAR']);
    });

    test('puts a word long enough first when long words are the goal', () {
      // CAT scores more than TEAR's letters would without the length.
      final game = level(
        ['.........', 'CA...TEA.'],
        tray: const ['T', 'R', 'S'],
        goals: const [LongWordsGoal(1, 4)],
      );
      expect(game.takeHint()!.words, ['TEAR']);
    });

    test('is not used up when no move makes a word', () {
      final game = turnBased(['....', 'XQ..'], tray: const ['Z', 'X', 'Q']);

      expect(game.takeHint(), isNull);
      expect(game.jokersUsed, 0);
      expect(game.canUseJoker, isTrue);
    });

    test('may point at the wild letter on offer', () {
      final game = turnBased(['....', 'CA..'], tray: const ['X', 'Q', 'Z']);
      game.offerWild();
      final move = game.takeHint()!;

      expect((move.slot, move.col), (3, 2));
      expect(game.jokersUsed, 1);
    });

    test('shows the column for the falling letter in the endless game', () {
      final game = StackedEndless(['CA....']);
      game.turnPieceWild();

      expect(game.reachableColumns, [0, 1, 2, 3, 4, 5]);
      expect(game.takeHint(), 2);
      expect(game.jokersUsed, 2);
    });

    test('looks only at columns the falling letter can still reach', () {
      final game = StackedEndless([
        '..X...',
        '..X...',
        '..X...',
        '..X...',
        '..X...',
        '..X...',
        'CAX...',
      ], dictionary: Dictionary(const ['CAT', 'CAB']));
      // Past the first row the wall of Xs shuts the left side off.
      game.tick();
      game.tick();
      expect(game.reachableColumns, [3, 4, 5]);
      expect(game.takeHint(), isNull);
      expect(game.jokersUsed, 0);
    });

    test('is not used up in the endless game when no column makes a word', () {
      final game = StackedEndless(['CA....'], dictionary: noWords);
      expect(game.takeHint(), isNull);
      expect(game.jokersUsed, 0);
    });
  });

  group('the limit', () {
    test('is two jokers a game', () {
      final game = turnBased(['Q...', 'Z...', 'X...', 'XCA.'], tray: ['T']);
      expect(game.canUseJoker, isTrue);
      expect(game.erase(const Cell(0, 0)), isNotEmpty);
      expect(game.takeHint(), isNotNull);

      expect(game.jokersUsed, GameConfig.jokersPerGame);
      expect(game.canUseJoker, isFalse);
      expect(game.canErase(const Cell(0, 2)), isFalse);
      expect(game.erase(const Cell(0, 2)), isEmpty);
      expect(game.offerWild(), isEmpty);
      expect(game.takeHint(), isNull);
      expect(game.jokersUsed, 2);
    });

    test('counts a wild letter on offer as one of the two', () {
      final game = turnBased(['Q...', 'Z...', 'X...', 'XCA.']);
      game.erase(const Cell(0, 0));
      game.offerWild();

      expect(game.jokersUsed, 1);
      expect(game.canUseJoker, isFalse);
      expect(game.canErase(const Cell(0, 2)), isFalse);

      game.withdrawWild();
      expect(game.canErase(const Cell(0, 2)), isTrue);
    });

    test('holds in the endless game as well', () {
      final game = StackedEndless(['XQ....']);
      game.turnPieceWild();
      game.erase(const Cell(0, 7));

      expect(game.canUseJoker, isFalse);
      expect(game.erase(const Cell(1, 7)), isEmpty);
      land(game);
      expect(game.turnPieceWild(), isEmpty);
    });

    test('is not lifted by a continue', () {
      final game = level(['X.', 'XX', 'XX'], tray: const ['Q']);
      game.erase(const Cell(0, 0));
      game.erase(const Cell(0, 1));
      game.drop(0, 0);
      game.drop(0, 0);
      game.drop(0, 1);
      expect(game.isLost, isTrue);
      expect(game.canUseJoker, isFalse, reason: 'the game is over');

      game.continueAfterLoss();
      expect(game.isOver, isFalse);
      expect(game.jokersUsed, 2);
      expect(game.canUseJoker, isFalse);
    });

    test('leaves the bonus round without jokers', () {
      final game = BonusGame(number: 1, language: english, dictionary: words);
      expect(game.allowsJokers, isFalse);
      expect(game.canUseJoker, isFalse);
      final cell = game.board.occupiedCells.first;
      expect(game.canErase(cell), isFalse);
      expect(game.erase(cell), isEmpty);
    });

    test('a joker used takes the long word out of the count', () {
      final game = turnBased(['Q....', 'STO.E'], tray: const ['N']);
      game.drop(0, 3);
      expect(game.earnedLongWord, isTrue);

      game.erase(const Cell(0, 1));
      expect(game.earnedLongWord, isFalse);
    });
  });

  group('the stock', () {
    test('holds three of a kind', () {
      final jokers = JokerInventory();
      for (var i = 1; i <= GameConfig.jokerStockLimit; i++) {
        final grant = jokers.grant(JokerKind.wild, JokerSource.bonus);
        expect(grant.given, JokerKind.wild);
        expect(jokers.stock(JokerKind.wild), i);
      }
      expect(jokers.isFull(JokerKind.wild), isTrue);
      expect(jokers.stock(JokerKind.hint), 0);
    });

    test('hands a joker that does not fit to the hint, the eraser, the wild '
        'letter', () {
      final jokers = JokerInventory()..fill(3);
      jokers
        ..spend(JokerKind.hint)
        ..spend(JokerKind.eraser);

      final first = jokers.grant(JokerKind.wild, JokerSource.longWord);
      expect(first.earned, JokerKind.wild);
      expect(first.given, JokerKind.hint);
      expect(first.lost, isFalse);

      final second = jokers.grant(JokerKind.wild, JokerSource.longWord);
      expect(second.given, JokerKind.eraser);

      jokers.spend(JokerKind.wild);
      final third = jokers.grant(JokerKind.hint, JokerSource.threeStars);
      expect(third.given, JokerKind.wild);
    });

    test('loses a joker when every kind is full', () {
      final jokers = JokerInventory()..fill(3);
      final grant = jokers.grant(JokerKind.eraser, JokerSource.streak);

      expect(grant.given, isNull);
      expect(grant.lost, isTrue);
      for (final kind in JokerKind.values) {
        expect(jokers.stock(kind), 3);
      }
    });

    test('gives a joker out only when it has one', () {
      final jokers = JokerInventory();
      expect(jokers.spend(JokerKind.hint), isFalse);
      jokers.grant(JokerKind.hint, JokerSource.dailyGift);
      expect(jokers.spend(JokerKind.hint), isTrue);
      expect(jokers.stock(JokerKind.hint), 0);
    });

    test('takes the gift of a lesson once', () {
      final jokers = JokerInventory();
      expect(jokers.giveLessonGift(JokerKind.eraser)!.given, JokerKind.eraser);
      expect(jokers.giveLessonGift(JokerKind.eraser), isNull);
      expect(jokers.stock(JokerKind.eraser), 1);
    });
  });

  group('earning', () {
    List<JokerGrant> won(
      JokerInventory jokers,
      int level, {
      int stars = 3,
      bool firstCompletion = true,
      bool firstTry = true,
      bool usedJoker = false,
    }) => jokers.levelWon(
      level,
      stars: stars,
      firstCompletion: firstCompletion,
      firstTry: firstTry,
      usedJoker: usedJoker,
    );

    test('five levels with three stars earn a hint', () {
      final jokers = JokerInventory();
      for (var level = 1; level <= 4; level++) {
        expect(won(jokers, level, firstTry: false), isEmpty);
        expect(jokers.threeStarCount, level);
      }
      final grants = won(jokers, 5, firstTry: false);

      expect(grants.single.earned, JokerKind.hint);
      expect(grants.single.source, JokerSource.threeStars);
      expect(jokers.stock(JokerKind.hint), 1);
      expect(jokers.threeStarCount, 0);
    });

    test('a level counts for three stars once, and not with fewer', () {
      final jokers = JokerInventory();
      won(jokers, 1, stars: 2, firstTry: false);
      expect(jokers.threeStarCount, 0);

      won(jokers, 1, firstCompletion: false);
      expect(jokers.threeStarCount, 1, reason: 'three stars on a replay');
      won(jokers, 1, firstCompletion: false);
      expect(jokers.threeStarCount, 1, reason: 'the same level again');
    });

    test('five new levels passed at the first attempt earn an eraser', () {
      final jokers = JokerInventory();
      for (var level = 1; level <= 4; level++) {
        expect(won(jokers, level, stars: 1), isEmpty);
        expect(jokers.streakCount, level);
      }
      final grants = won(jokers, 5, stars: 1);

      expect(grants.single.earned, JokerKind.eraser);
      expect(grants.single.source, JokerSource.streak);
      expect(jokers.streakCount, 0);
    });

    test('a loss or a continue ends the streak; a replay does not touch '
        'it', () {
      final jokers = JokerInventory();
      won(jokers, 1, stars: 1);
      won(jokers, 2, stars: 1);
      expect(jokers.streakCount, 2);

      won(jokers, 1, stars: 1, firstCompletion: false);
      jokers.levelLost(alreadyPassed: true);
      expect(jokers.streakCount, 2);

      jokers.levelLost(alreadyPassed: false);
      expect(jokers.streakCount, 0);

      won(jokers, 3, stars: 1);
      won(jokers, 4, stars: 1, firstTry: false);
      expect(jokers.streakCount, 0, reason: 'passed after a continue');
    });

    test('an attempt with a joker moves no counter', () {
      final jokers = JokerInventory();
      won(jokers, 1);
      expect((jokers.threeStarCount, jokers.streakCount), (1, 1));

      expect(won(jokers, 2, usedJoker: true), isEmpty);
      expect((jokers.threeStarCount, jokers.streakCount), (1, 1));

      // The level can still count for its three stars later.
      won(jokers, 2, firstCompletion: false);
      expect((jokers.threeStarCount, jokers.streakCount), (2, 1));
    });

    test('three games with a long word earn a wild letter', () {
      final jokers = JokerInventory();
      expect(jokers.longWordMade(), isNull);
      expect(jokers.longWordMade(), isNull);
      expect(jokers.longWordCount, 2);

      final grant = jokers.longWordMade()!;
      expect(grant.earned, JokerKind.wild);
      expect(grant.source, JokerSource.longWord);
      expect(jokers.longWordCount, 0);
      expect(jokers.stock(JokerKind.wild), 1);
    });

    test('a counter that fills a full stock passes its joker on', () {
      final jokers = JokerInventory();
      for (var i = 0; i < 3; i++) {
        jokers.grant(JokerKind.wild, JokerSource.bonus);
      }
      jokers
        ..longWordMade()
        ..longWordMade();
      final grant = jokers.longWordMade()!;

      expect(grant.earned, JokerKind.wild);
      expect(grant.given, JokerKind.hint);
      expect(jokers.stock(JokerKind.hint), 1);
    });

    test('a bonus round pays by its tier, once', () {
      expect(JokerInventory.bonusReward(BonusTier.none), isNull);
      expect(JokerInventory.bonusReward(BonusTier.bronze), JokerKind.hint);
      expect(JokerInventory.bonusReward(BonusTier.silver), JokerKind.eraser);
      expect(JokerInventory.bonusReward(BonusTier.gold), JokerKind.wild);

      final jokers = JokerInventory();
      expect(jokers.bonusPlayed(1, BonusTier.none), isNull);
      final grant = jokers.bonusPlayed(1, BonusTier.gold)!;
      expect(grant.given, JokerKind.wild);
      expect(grant.source, JokerSource.bonus);
      expect(jokers.stock(JokerKind.hint), 0, reason: 'the top tier only');
      expect(jokers.stock(JokerKind.eraser), 0);

      expect(jokers.bonusPlayed(1, BonusTier.gold), isNull);
      expect(jokers.bonusPlayed(2, BonusTier.bronze)!.given, JokerKind.hint);
    });
  });

  group('the daily gift', () {
    test('runs through its seven days and starts again', () {
      final jokers = JokerInventory();
      final given = <List<JokerKind>>[];
      for (var day = 100; day < 108; day++) {
        // Room for every gift.
        for (final kind in JokerKind.values) {
          jokers.spend(kind);
        }
        final gift = jokers.claimDailyGift(day)!;
        expect(gift.cycleDay, (day - 100) % 7 + 1);
        given.add([for (final grant in gift.grants) grant.earned]);
      }

      expect(given, [
        [JokerKind.hint],
        [JokerKind.eraser],
        [JokerKind.hint],
        [JokerKind.eraser],
        [JokerKind.hint],
        [JokerKind.eraser],
        [JokerKind.wild, JokerKind.hint],
        [JokerKind.hint],
      ]);
    });

    test('is given once a day', () {
      final jokers = JokerInventory();
      expect(jokers.giftWaits(100), isTrue);
      expect(jokers.claimDailyGift(100), isNotNull);

      expect(jokers.giftWaits(100), isFalse);
      expect(jokers.claimDailyGift(100), isNull);
      expect(jokers.stock(JokerKind.hint), 1);

      expect(jokers.giftWaits(101), isTrue);
    });

    test('starts over after a day without one', () {
      final jokers = JokerInventory();
      jokers
        ..claimDailyGift(100)
        ..claimDailyGift(101);
      expect(jokers.giftCycleDay, 2);

      final gift = jokers.claimDailyGift(103)!;
      expect(gift.cycleDay, 1);
      expect(gift.grants.single.earned, JokerKind.hint);
    });

    test('does not take a clock set back for a new day', () {
      final jokers = JokerInventory()..claimDailyGift(100);

      expect(jokers.giftWaits(99), isFalse);
      expect(jokers.claimDailyGift(99), isNull);
      expect(jokers.claimDailyGift(42), isNull);
      expect(jokers.giftCycleDay, 1);

      // Back on the right day, the next one follows on.
      expect(jokers.claimDailyGift(101)!.cycleDay, 2);
    });

    test('numbers the days by the calendar', () {
      final evening = JokerInventory.dayNumber(DateTime(2026, 12, 8, 23, 59));
      final morning = JokerInventory.dayNumber(DateTime(2026, 12, 9, 0, 1));
      final newYear = JokerInventory.dayNumber(DateTime(2027, 1, 1));

      expect(morning, evening + 1);
      expect(newYear - evening, 24);
    });
  });

  group('a joker for an ad', () {
    test('is offered only for a kind that has run out', () {
      final jokers = JokerInventory()..grant(JokerKind.hint, JokerSource.bonus);

      expect(jokers.adCanPayFor(JokerKind.hint, 100), isFalse);
      expect(jokers.adWatchedFor(JokerKind.hint, 100), isNull);
      expect(jokers.adCanPayFor(JokerKind.eraser, 100), isTrue);

      final grant = jokers.adWatchedFor(JokerKind.eraser, 100)!;
      expect(grant.given, JokerKind.eraser);
      expect(grant.source, JokerSource.ad);
      expect(jokers.adCanPayFor(JokerKind.eraser, 100), isFalse);
    });

    test('comes three times a day', () {
      final jokers = JokerInventory();
      for (var i = 0; i < GameConfig.dailyJokerAds; i++) {
        expect(jokers.adWatchedFor(JokerKind.hint, 100), isNotNull);
        jokers.spend(JokerKind.hint);
      }
      expect(jokers.adJokersOn(100), 3);
      expect(jokers.adCanPayFor(JokerKind.hint, 100), isFalse);
      expect(jokers.adCanPayFor(JokerKind.eraser, 100), isFalse);
      expect(jokers.adWatchedFor(JokerKind.hint, 100), isNull);

      expect(jokers.adCanPayFor(JokerKind.hint, 101), isTrue);
      expect(jokers.adJokersOn(101), 0);
    });

    test('is a wild letter once a day', () {
      final jokers = JokerInventory();
      expect(jokers.adWatchedFor(JokerKind.wild, 100), isNotNull);
      jokers.spend(JokerKind.wild);

      expect(jokers.adCanPayFor(JokerKind.wild, 100), isFalse);
      expect(jokers.adCanPayFor(JokerKind.hint, 100), isTrue);
      expect(jokers.adCanPayFor(JokerKind.wild, 101), isTrue);
    });

    test('does not come back when the clock is set back', () {
      final jokers = JokerInventory();
      for (var i = 0; i < GameConfig.dailyJokerAds; i++) {
        jokers.adWatchedFor(JokerKind.hint, 100);
        jokers.spend(JokerKind.hint);
      }
      expect(jokers.adCanPayFor(JokerKind.hint, 99), isFalse);
    });
  });
}
