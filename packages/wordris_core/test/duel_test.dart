import 'package:test/test.dart';
import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

/// Rules without the word-completing assist, so letters depend on the seed
/// only.
const _plain = GameRules(assistChance: 0, crowdedBoardAssist: 0);

void main() {
  final turkish = Language.turkish;
  final words = Dictionary(const ['KUŞ', 'ÇAY', 'KAT', 'KAZ']);

  /// A duel on a board with KU and ÇA on the floor; the tray holds
  /// [letters], then whatever the seed deals.
  DuelGame newGame({
    List<String> rows = const ['KU.ÇA.'],
    List<String> letters = const ['Ş', 'Y', 'B', 'B', 'B', 'B'],
    Dictionary? dictionary,
    int turns = 3,
    DuelSide starts = DuelSide.first,
  }) => DuelGame(
    language: turkish,
    dictionary: dictionary ?? words,
    seed: 5,
    rules: _plain,
    turnsPerSide: turns,
    startingRows: rows,
    openingLetters: letters,
    starts: starts,
  );

  group('DuelGame', () {
    test('opens with a row of letters that make no word, and a tray', () {
      final game = DuelGame(language: turkish, dictionary: words, seed: 11);

      expect(game.board.tileCount, game.board.width);
      expect(game.board.columnHeight(0), 1);
      expect(game.finder.findAll(game.board), isEmpty);
      expect(game.tray, hasLength(3));
      expect(game.toMove, DuelSide.first);
      expect(game.lastMover, isNull);
      expect(game.round, 1);
      expect(game.turnsLeft(DuelSide.first), GameConfig.duelTurnsPerSide);
    });

    test('the same seed opens the same board', () {
      final one = duelOpening(turkish, words, 77);
      expect(duelOpening(turkish, words, 77), one);
      expect(one.single, hasLength(6));
      expect(duelOpening(turkish, words, 78), isNot(one));
      expect(duelOpening(turkish, words, 77, rows: 0), isEmpty);
    });

    test('the sides take turns, whichever starts', () {
      final game = newGame(starts: DuelSide.second);
      expect(game.toMove, DuelSide.second);

      game.drop(2, 5);
      expect(game.toMove, DuelSide.first);
      expect(game.lastMover, DuelSide.second);
      expect(game.turnsTaken(DuelSide.second), 1);
      expect(game.turnsTaken(DuelSide.first), 0);
      expect(game.round, 1);

      game.drop(2, 5);
      expect(game.toMove, DuelSide.second);
      expect(game.round, 2);
    });

    test('the side that completes a word gets its points', () {
      final game = newGame();
      game.drop(2, 5);
      expect(game.scoreOf(DuelSide.first), 0);

      final events = game.drop(0, 2);

      final cleared = events.whereType<WordsCleared>().single;
      expect(cleared.words.single.word, 'KUŞ');
      final points = Scoring.wordScore('KUŞ', turkish);
      expect(game.scoreOf(DuelSide.second), points);
      expect(game.scoreOf(DuelSide.first), 0);
      expect(game.wordsOf(DuelSide.second), ['KUŞ']);
      expect(game.wordsOf(DuelSide.first), isEmpty);
      expect(game.longestWordOf(DuelSide.second), 'KUŞ');
      expect(game.score, points);
      expect(game.leader, DuelSide.second);
      expect(game.winner, isNull);
    });

    test('a letter left in the tray is there for the other side', () {
      final game = newGame();

      game.drop(0, 2);
      expect(game.tray[1].letter, 'Y');
      game.drop(1, 5);

      expect(game.wordsOf(DuelSide.first), ['KUŞ']);
      expect(game.wordsOf(DuelSide.second), ['ÇAY']);
    });

    test('a chain belongs to the side that set it off', () {
      // Ş completes KUŞ on the floor; the A and the Z above it then fall
      // in beside the first K.
      final game = newGame(
        rows: const ['.AZ...', 'KKU...'],
        dictionary: Dictionary(const ['KUŞ', 'KAZ']),
        letters: const ['Ş', 'B', 'B', 'B'],
      );

      final events = game.drop(0, 3);

      final steps = events.whereType<WordsCleared>().toList();
      expect(steps.map((step) => step.chain), [1, 2]);
      expect(game.wordsOf(DuelSide.first), ['KUŞ', 'KAZ']);
      expect(game.bestChainOf(DuelSide.first), 2);
      expect(
        game.scoreOf(DuelSide.first),
        Scoring.wordScore('KUŞ', turkish) +
            Scoring.wordScore('KAZ', turkish, chain: 2),
      );
      expect(game.scoreOf(DuelSide.second), 0);
    });

    test('remembers who put each letter on the board', () {
      final game = newGame();
      final opening = game.board.at(0, 7)!;
      final dropped = game.tray[2];
      expect(game.ownerOf(dropped), isNull);

      game.drop(2, 5);

      expect(game.ownerOf(dropped), DuelSide.first);
      expect(game.ownerOf(opening), isNull);
      final next = game.tray[2];
      game.drop(2, 5);
      expect(game.ownerOf(next), DuelSide.second);
    });

    test('a streak is a side\'s own', () {
      final game = newGame(turns: 4);
      game.drop(0, 2);
      expect(game.streak, 1);
      game.drop(2, 0);
      expect(game.streak, 0);
      game.drop(1, 5);
      expect(game.streak, 2);
    });

    test(
      'ends when both sides have had their turns; the higher score wins',
      () {
        final game = newGame(turns: 2);
        game.drop(0, 2);
        game.drop(2, 0);
        game.drop(2, 0);
        expect(game.isOver, isFalse);

        final events = game.drop(2, 0);

        expect((events.last as GameEnded).reason, GameOverReason.turnsDone);
        expect(game.isOver, isTrue);
        expect(game.winner, DuelSide.first);
        expect(game.isDraw, isFalse);
        expect(game.turnsLeft(DuelSide.first), 0);
        expect(game.turnsLeft(DuelSide.second), 0);
        expect(game.round, 2);
        expect(game.drop(0, 1), isEmpty);
      },
    );

    test('equal scores are a draw', () {
      final game = newGame(turns: 1);
      game.drop(2, 0);
      game.drop(2, 0);

      expect(game.isOver, isTrue);
      expect(game.winner, isNull);
      expect(game.isDraw, isTrue);
    });

    test('a move that is not allowed keeps the turn', () {
      final game = newGame();

      expect(game.drop(7, 0), isEmpty);
      expect(game.drop(0, 9), isEmpty);

      expect(game.toMove, DuelSide.first);
      expect(game.turnsTaken(DuelSide.first), 0);
      expect(game.ownerOf(game.tray[0]), isNull);
    });

    test('a full board ends the game before the turns are up', () {
      final game = DuelGame(
        language: turkish,
        dictionary: Dictionary(const []),
        seed: 3,
        rules: const GameRules(width: 3, height: 2, assistChance: 0),
        startingRows: const [],
      );
      List<GameEvent> last = const [];
      for (var move = 0; move < 6; move++) {
        last = game.drop(0, move % 3);
      }

      expect((last.last as GameEnded).reason, GameOverReason.boardFull);
      expect(game.turnsLeft(DuelSide.first), greaterThan(0));
    });

    test('is played without jokers and without the Mixer', () {
      final game = newGame(rows: const ['KUBÇAB', 'BBKBBK']);

      expect(game.canUseJoker, isFalse);
      expect(game.takeHint(), isNull);
      expect(game.offerWild(), isEmpty);
      expect(game.erase(const Cell(0, 6)), isEmpty);
      expect(game.canMix, isFalse);
      expect(game.planMix(), isNull);
    });
  });

  group('DuelRival', () {
    const sharp = RivalSkill(notice: 1, care: 0);
    const blind = RivalSkill(notice: 0, care: 0);
    const wary = RivalSkill(notice: 1, care: 1);

    test('takes the word worth most among those it sees', () {
      // Z makes KAZ; Ş makes KUŞ, which is worth more.
      final game = newGame(
        rows: const ['KU.KA.'],
        letters: const ['Ş', 'Z', 'B', 'B'],
      );
      expect(
        Scoring.wordScore('KUŞ', turkish),
        greaterThan(Scoring.wordScore('KAZ', turkish)),
      );

      for (var seed = 0; seed < 20; seed++) {
        final move = DuelRival(sharp, seed: seed).choose(game)!;
        expect((move.slot, move.col), (0, 2), reason: 'seed $seed');
      }
    });

    test(
      'a word it does not see is not played while there is another move',
      () {
        final game = newGame();
        for (var seed = 0; seed < 20; seed++) {
          final move = DuelRival(blind, seed: seed).choose(game)!;
          expect(game.preview(move.slot, move.col)!.chains, 0);
        }
      },
    );

    test('does not play for a word the game must not show', () {
      final game = newGame(
        dictionary: Dictionary(const ['KUŞ', 'ÇAY'], hidden: const ['KUŞ']),
      );
      for (var seed = 0; seed < 20; seed++) {
        final move = DuelRival(sharp, seed: seed).choose(game)!;
        expect((move.slot, move.col), (1, 5), reason: 'seed $seed');
      }
    });

    test('plays the only move there is, whatever it makes', () {
      final game = DuelGame(
        language: turkish,
        dictionary: Dictionary(const ['KUŞ'], hidden: const ['KUŞ']),
        seed: 1,
        rules: const GameRules(width: 3, height: 1, assistChance: 0),
        startingRows: const ['KU.'],
        openingLetters: const ['Ş', 'Ş', 'Ş'],
      );

      final move = DuelRival(blind, seed: 1).choose(game)!;

      expect(move.col, 2);
    });

    test('a careless rival sets up a word; a careful one leaves none for the '
        'letters in the tray', () {
      // A beside the K, or T one further on, leaves KAT for the other
      // tray letter.
      DuelGame game() => newGame(
        rows: const ['K.....'],
        letters: const ['A', 'T', 'B', 'B'],
        dictionary: Dictionary(const ['KAT']),
      );
      bool leavesWord(DuelMove move) =>
          (move.slot == 0 && move.col == 1) ||
          (move.slot == 1 && move.col == 2);

      var setUps = 0;
      for (var seed = 0; seed < 30; seed++) {
        if (leavesWord(DuelRival(blind, seed: seed).choose(game())!)) setUps++;
        expect(
          leavesWord(DuelRival(wary, seed: seed).choose(game())!),
          isFalse,
          reason: 'seed $seed',
        );
      }
      expect(setUps, greaterThan(15));
    });

    test('a careful rival passes up a small word that hands over a big '
        'one', () {
      // T makes KAT; the K and the U above it then come down beside the
      // Z, where the Ş left in the tray makes KUŞ.
      DuelGame game() => newGame(
        rows: const ['.KU...', 'ZKA...'],
        letters: const ['T', 'Ş', 'B', 'B'],
        dictionary: Dictionary(const ['KAT', 'KUŞ']),
      );
      expect(game().preview(0, 3)!.words, ['KAT']);
      expect(
        Scoring.wordScore('KUŞ', turkish),
        greaterThan(Scoring.wordScore('KAT', turkish)),
      );

      for (var seed = 0; seed < 20; seed++) {
        final taken = DuelRival(sharp, seed: seed).choose(game())!;
        expect((taken.slot, taken.col), (0, 3), reason: 'seed $seed');

        final duel = game();
        final move = DuelRival(wary, seed: seed).choose(duel)!;
        expect(
          duel.preview(move.slot, move.col)!.chains,
          0,
          reason: 'seed $seed',
        );
      }
    });

    test('the same seed plays the same game', () {
      final dictionary = Dictionary.normalized(_commonWords, Language.english);
      List<String> play() {
        final game = DuelGame(
          language: Language.english,
          dictionary: dictionary,
          seed: 42,
        );
        final rivals = {
          DuelSide.first: DuelRival(wary, seed: rivalSeed(42, 1)),
          DuelSide.second: DuelRival(sharp, seed: rivalSeed(42, 2)),
        };
        final moves = <String>[];
        while (!game.isOver) {
          final move = rivals[game.toMove]!.choose(game)!;
          moves.add('${game.tray[move.slot].letter}${move.col}');
          game.drop(move.slot, move.col);
        }
        moves.add('${game.scoreOf(DuelSide.first)}');
        moves.add('${game.scoreOf(DuelSide.second)}');
        return moves;
      }

      final first = play();
      expect(first, hasLength(2 * GameConfig.duelTurnsPerSide + 2));
      expect(play(), first);
    });

    test('rivals are numbered from 1, weakest first', () {
      const rivals = GameConfig.duelRivals;
      expect(rivalSkill(1), same(rivals.first));
      expect(rivalSkill(rivals.length), same(rivals.last));
      expect(rivalSkill(99), same(rivals.last));
      for (var index = 1; index < rivals.length; index++) {
        expect(rivals[index].notice, greaterThan(rivals[index - 1].notice));
        expect(rivals[index].care, greaterThan(rivals[index - 1].care));
      }
    });
  });

  group('duel simulation', () {
    final dictionary = Dictionary.normalized(_commonWords, Language.english);

    test('a rival that sees more wins more', () {
      final stats = simulateDuels(
        Language.english,
        dictionary,
        first: const RivalSkill(notice: 0.9, care: 0.5),
        second: const RivalSkill(notice: 0.2, care: 0),
        games: 40,
      );

      expect(stats.games, 40);
      expect(stats.firstWins, greaterThan(2 * stats.secondWins));
      expect(stats.firstScore, greaterThan(stats.secondScore));
      expect(stats.wordsPerGame, greaterThan(2));
      expect(stats.fullBoards, 0);
    });

    test('the same call gives the same numbers', () {
      DuelStats run() => simulateDuels(
        Language.english,
        dictionary,
        first: GameConfig.duelRivals[1],
        second: GameConfig.duelRivals[3],
        games: 10,
        firstSeed: 9,
      );
      final one = run();
      final two = run();
      expect(two.firstScore, one.firstScore);
      expect(two.secondScore, one.secondScore);
      expect(two.words, one.words);
    });
  });

  group('duel records', () {
    test('beating the rival that is open opens the next', () {
      final progress = MemoryProgressStore();
      expect(progress.openRival, 1);
      expect(progress.isRivalOpen(1), isTrue);
      expect(progress.isRivalOpen(2), isFalse);

      expect(progress.recordDuel(1, DuelResult.loss), isFalse);
      expect(progress.recordDuel(1, DuelResult.draw), isFalse);
      expect(progress.openRival, 1);
      expect(progress.recordDuel(1, DuelResult.win), isTrue);

      expect(progress.openRival, 2);
      expect(progress.duel(1).wins, 1);
      expect(progress.duel(1).losses, 1);
      expect(progress.duel(1).draws, 1);
      expect(progress.duel(1).games, 3);
      expect(progress.duel(2).games, 0);
      expect(progress.duelWins, 1);
    });

    test('a win against an earlier rival opens nothing again', () {
      final progress = MemoryProgressStore()..unlockRivalsThrough(3);

      expect(progress.recordDuel(1, DuelResult.win), isFalse);

      expect(progress.openRival, 3);
    });

    test('no rival comes after the last', () {
      final last = GameConfig.duelRivals.length;
      final progress = MemoryProgressStore()..unlockRivalsThrough(99);
      expect(progress.openRival, last);

      expect(progress.recordDuel(last, DuelResult.win), isFalse);

      expect(progress.openRival, last);
    });

    test('are kept with the save', () {
      var changes = 0;
      final progress = MemoryProgressStore()..onChange = () => changes++;
      progress
        ..recordDuel(1, DuelResult.win)
        ..recordDuel(2, DuelResult.loss)
        ..recordSharedDuel();
      expect(changes, 3);

      final read = MemoryProgressStore.fromJson(progress.toJson());

      expect(read.openRival, 2);
      expect(read.duel(1).wins, 1);
      expect(read.duel(2).losses, 1);
      expect(read.sharedDuels, 1);
      expect(read.toJson(), progress.toJson());
    });

    test('a save from before the duel mode starts at the first rival', () {
      final old = MemoryProgressStore().toJson()..remove('duel');

      final read = MemoryProgressStore.fromJson(old);

      expect(read.openRival, 1);
      expect(read.duelWins, 0);
      expect(read.sharedDuels, 0);
    });
  });
}

/// Common short words, so that words come up often.
const _commonWords = [
  'ate', 'eat', 'tea', 'tan', 'ant', 'net', 'ten', 'one', 'ion', 'tin', //
  'sit', 'its', 'sea', 'ear', 'era', 'are', 'art', 'rat', 'tar', 'oat', //
  'toe', 'not', 'ton', 'sun', 'run', 'sin', 'air', 'lie', 'oil', 'nil', //
  'rain', 'tone', 'note', 'nose', 'rose', 'east', 'seat', 'tear', 'rate', //
  'line', 'lion', 'iron', 'tile', 'late', 'tale', 'neat', 'earn', 'near',
];
