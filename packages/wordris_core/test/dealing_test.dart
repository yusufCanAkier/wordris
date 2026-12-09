import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

void main() {
  final english = Language.english;

  LetterGenerator aware(int seed, {Dictionary? dictionary}) => LetterGenerator(
    language: english,
    seed: seed,
    dealing: LetterDealing.boardAware,
    dictionary: dictionary,
  );

  group('Dictionary fragments', () {
    final dictionary = Dictionary(['CAT', 'CATS', 'DOG']);

    test('isWordStart is true for beginnings of longer words only', () {
      expect(dictionary.isWordStart('C'), isTrue);
      expect(dictionary.isWordStart('CA'), isTrue);
      expect(dictionary.isWordStart('CAT'), isTrue, reason: 'CATS');
      expect(dictionary.isWordStart('CATS'), isFalse);
      expect(dictionary.isWordStart('AT'), isFalse);
    });

    test('isWordEnd is true for endings of longer words only', () {
      expect(dictionary.isWordEnd('OG'), isTrue);
      expect(dictionary.isWordEnd('ATS'), isTrue);
      expect(dictionary.isWordEnd('DOG'), isFalse);
      expect(dictionary.isWordEnd('DO'), isFalse);
    });

    test('one-short checks need exactly one more letter', () {
      expect(dictionary.isOneShortAtEnd('CA'), isTrue);
      expect(dictionary.isOneShortAtEnd('C'), isFalse);
      expect(dictionary.isOneShortAtStart('OG'), isTrue);
      expect(dictionary.isOneShortAtStart('G'), isFalse);
      expect(dictionary.isOneShortAtStart('ATS'), isTrue);
    });

    test('letterOccurrences counts letters of short words', () {
      expect(dictionary.letterOccurrences(), {
        'C': 2,
        'A': 2,
        'T': 2,
        'S': 1,
        'D': 1,
        'O': 1,
        'G': 1,
      });
      expect(dictionary.letterOccurrences(maxWordLength: 3)['S'], isNull);
    });
  });

  group('bag counts', () {
    test('a small word list keeps the fixed counts of the language', () {
      expect(
        aware(1, dictionary: Dictionary(['CAT'])).bagCounts,
        english.letterCounts,
      );
    });

    test('a large word list sets the counts by letter frequency', () {
      // 1200 three-letter words: A in every word, B in none.
      final consonants = english.alphabet
          .where((l) => !english.isVowel(l) && l != 'B')
          .toList();
      final words = <String>{};
      for (final first in consonants) {
        for (final last in consonants) {
          words.add('${first}A$last');
        }
      }
      for (final first in consonants) {
        for (final last in consonants) {
          for (final middle in ['E', 'O']) {
            words.add('$first$middle$last');
          }
        }
      }
      expect(words.length, greaterThan(1000));
      final counts = aware(1, dictionary: Dictionary(words)).bagCounts;

      expect(counts.keys, unorderedEquals(english.alphabet));
      expect(counts['A'], greaterThan(counts['E']! - 1));
      expect(counts['A'], greaterThan(counts['T']!));
      expect(counts['B'], 1, reason: 'unused letters keep a single tile');
      expect(counts['U'], 1);
      expect(
        counts.values.reduce((a, b) => a + b),
        closeTo(LetterGenerator.derivedBagSize, 12),
      );
    });
  });

  group('board-aware dealing', () {
    test('the same seed deals the same letters', () {
      final finder = WordFinder(Dictionary(['CAT', 'DOG', 'TEA']));
      List<String> deal() {
        final generator = aware(31);
        final board = Board.fromRows(['....', 'CA..']);
        return [
          for (var i = 0; i < 60; i++)
            generator.nextFor(board, finder, assistChance: 0.5),
        ];
      }

      expect(deal(), deal());
    });

    test('a hand that cannot score gets a letter that can', () {
      final finder = WordFinder(Dictionary(['CAT']));
      final board = Board.fromRows(['....', 'CA..']);
      for (var seed = 0; seed < 20; seed++) {
        expect(
          aware(seed).nextFor(board, finder, assistChance: 1, hand: ['B', 'E']),
          'T',
        );
      }
    });

    test('a hand that can already score is not handed another finisher', () {
      final finder = WordFinder(Dictionary(['CAT']));
      final board = Board.fromRows(['....', 'CA..']);
      var finishers = 0;
      for (var seed = 0; seed < 60; seed++) {
        final letter = aware(
          seed,
        ).nextFor(board, finder, assistChance: 1, hand: ['T', 'E']);
        if (letter == 'T') finishers++;
      }
      expect(finishers, 0, reason: 'T is already in the hand');
    });

    test('the chance of a finisher grows as the board fills', () {
      final finder = WordFinder(Dictionary(['CAT']));
      int finishers(Board board) {
        var count = 0;
        for (var seed = 0; seed < 200; seed++) {
          final letter = aware(
            seed,
          ).nextFor(board, finder, assistChance: 0.2, hand: ['B', 'E']);
          if (letter == 'T') count++;
        }
        return count;
      }

      final empty = finishers(Board.fromRows(['....', '....', 'CA..']));
      final crowded = finishers(Board.fromRows(['...X', 'XX.X', 'CA.X']));
      expect(empty, inInclusiveRange(40, 95));
      expect(crowded, greaterThan(empty + 30));
    });

    test('a filling board does not raise the chance when that is off', () {
      final finder = WordFinder(Dictionary(['CAT']));
      final board = Board.fromRows(['...X', 'XX.X', 'CA.X']);
      var finishers = 0;
      for (var seed = 0; seed < 200; seed++) {
        final letter = aware(seed).nextFor(
          board,
          finder,
          assistChance: 0.2,
          crowdedBoardAssist: 0,
          hand: ['B', 'E'],
        );
        if (letter == 'T') finishers++;
      }
      expect(finishers, inInclusiveRange(20, 65));
    });

    test('a hand of consonants gets a vowel, a hand of vowels a consonant', () {
      final finder = WordFinder(Dictionary(const []));
      final board = Board(4, 4);
      for (var seed = 0; seed < 40; seed++) {
        expect(
          english.isVowel(
            aware(
              seed,
            ).nextFor(board, finder, assistChance: 0, hand: ['B', 'T']),
          ),
          isTrue,
        );
        expect(
          english.isVowel(
            aware(
              seed,
            ).nextFor(board, finder, assistChance: 0, hand: ['A', 'E']),
          ),
          isFalse,
        );
      }
    });

    test('does not repeat a letter of the hand while the bag has others', () {
      final finder = WordFinder(Dictionary(const []));
      final board = Board(4, 4);
      for (var seed = 0; seed < 60; seed++) {
        final letter = aware(
          seed,
        ).nextFor(board, finder, assistChance: 0, hand: ['E', 'T']);
        expect(['E', 'T'], isNot(contains(letter)));
      }
    });

    test('keeps the vowel band', () {
      final finder = WordFinder(Dictionary(['CAT', 'TEA', 'EAT']));
      final generator = aware(5);
      final board = Board.fromRows(['....', 'CA..']);
      final letters = <String>[];
      for (var i = 0; i < 200; i++) {
        final hand = letters.length < 2
            ? const <String>[]
            : letters.sublist(letters.length - 2);
        letters.add(
          generator.nextFor(board, finder, assistChance: 0.5, hand: hand),
        );
      }
      for (var start = 0; start + 8 <= letters.length; start++) {
        final vowels = letters
            .sublist(start, start + 8)
            .where(english.isVowel)
            .length;
        expect(vowels, inInclusiveRange(2, 5));
      }
    });

    test('prefers the bag letter that continues a word on the board', () {
      // Only words starting with QU: after a Q on the board, U is the one
      // letter that fits.
      final dictionary = Dictionary(['QUA', 'QUE', 'QUO']);
      final finder = WordFinder(dictionary);
      final board = Board.fromRows(['....', 'Q...']);
      var dealtU = 0, plainU = 0;
      for (var seed = 0; seed < 300; seed++) {
        if (aware(seed).nextFor(board, finder, assistChance: 0) == 'U') {
          dealtU++;
        }
        if (LetterGenerator(language: english, seed: seed).next() == 'U') {
          plainU++;
        }
      }
      expect(dealtU, greaterThan(plainU * 2));
    });
  });

  group('fitAt', () {
    final dictionary = Dictionary(['CAT', 'CATS', 'DOG']);

    test('a row one letter short of a word scores 3', () {
      final board = Board.fromRows(['....', 'C...']);
      expect(
        LetterGenerator.fitAt('A', const Cell(1, 1), board, dictionary),
        3,
      );
    });

    test('the start of a longer word scores 1', () {
      final board = Board.fromRows(['.....', 'C....']);
      final longer = Dictionary(['CARTS']);
      expect(LetterGenerator.fitAt('A', const Cell(1, 1), board, longer), 1);
    });

    test('a row that cannot be continued scores nothing', () {
      // The word would continue to the right, but the board ends there.
      final board = Board.fromRows(['..', 'C.']);
      expect(
        LetterGenerator.fitAt('A', const Cell(1, 1), board, dictionary),
        0,
      );
    });

    test('a column counts the letters below as the end of a word', () {
      final board = Board.fromRows(['.', '.', 'G']);
      expect(
        LetterGenerator.fitAt('O', const Cell(0, 1), board, dictionary),
        3,
      );
      expect(
        LetterGenerator.fitAt('X', const Cell(0, 1), board, dictionary),
        0,
      );
    });

    test('a lone letter scores nothing', () {
      final board = Board.fromRows(['....', '....']);
      expect(
        LetterGenerator.fitAt('C', const Cell(0, 1), board, dictionary),
        0,
      );
    });
  });

  group('PathWordFinder', () {
    final finder = PathWordFinder(Dictionary(['CAT', 'CATS', 'ACT', 'DOG']));

    test('finds words along touching tiles, diagonals included', () {
      final board = Board.fromRows(['CA', 'T.']);
      final words = finder.findWords(board);
      expect(words.keys, unorderedEquals(['CAT', 'ACT']));
      expect(words['CAT'], const [Cell(0, 0), Cell(1, 0), Cell(0, 1)]);
    });

    test('does not use a tile twice or jump over gaps', () {
      expect(finder.hasWord(Board.fromRows(['CA.', '...', '..T'])), isFalse);
      expect(finder.hasWord(Board.fromRows(['DO.', '...', '...'])), isFalse);
    });

    test('stops at the limit', () {
      final board = Board.fromRows(['CA', 'T.']);
      expect(finder.findWords(board, limit: 1), hasLength(1));
    });

    test('respects the minimum length', () {
      final short = PathWordFinder(Dictionary(['AT', 'CAT']), minLength: 3);
      expect(short.findWords(Board.fromRows(['CAT'])).keys, ['CAT']);
    });
  });

  group('streak', () {
    final dictionary = Dictionary(['CAT']);
    const rules = GameRules(width: 4, height: 4, assistChance: 0);

    TurnBasedGame scripted(List<String> letters) => TurnBasedGame(
      language: english,
      dictionary: dictionary,
      seed: 1,
      rules: rules,
      startingRows: ['CA..'],
      openingLetters: letters,
    );

    test('counts moves in a row that cleared a word', () {
      // Tray: T X Y, then C A T A ... as slots are used.
      final game = scripted(['T', 'X', 'Y', 'C', 'A', 'T', 'C', 'A']);
      expect(game.streak, 0);

      game.drop(0, 2); // CAT
      expect(game.words, ['CAT']);
      expect(game.streak, 1);
      expect(game.bestStreak, 1);

      game.drop(1, 3); // X: no word
      expect(game.streak, 0);
      expect(game.bestStreak, 1);
    });

    test('tap-select counts submitted words and resets on a pass', () {
      final game = TapSelectGame(
        language: english,
        dictionary: Dictionary([
          for (final a in english.alphabet)
            for (final b in english.alphabet)
              for (final c in english.alphabet) '$a$b$c',
        ]),
        seed: 3,
        rules: const GameRules(rainPerTurn: 1),
      );
      for (var turn = 0; turn < 2; turn++) {
        for (var col = 0; col < 3; col++) {
          game.tap(Cell(col, 7));
        }
        game.submit();
      }
      expect(game.streak, 2);
      game.pass();
      expect(game.streak, 0);
      expect(game.bestStreak, 2);
    });
  });

  group('scripted games', () {
    test('starting rows fill the board from the bottom', () {
      final game = TurnBasedGame(
        language: english,
        dictionary: Dictionary(const []),
        seed: 1,
        rules: const GameRules(width: 3, height: 4),
        startingRows: ['A..', 'BC.'],
      );
      expect(game.board.toRows(), ['...', '...', 'A..', 'BC.']);
      final ids = [
        for (final cell in game.board.occupiedCells)
          game.board.tileAt(cell)!.id,
        for (final tile in game.tray) tile.id,
      ];
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('opening letters are dealt first, in order, then generated ones', () {
      final game = TurnBasedGame(
        language: english,
        dictionary: Dictionary(const []),
        seed: 1,
        openingLetters: ['X', 'Y', 'Z', 'Q'],
      );
      expect(game.tray.map((t) => t.letter), ['X', 'Y', 'Z']);
      game.drop(1, 0);
      expect(game.tray.map((t) => t.letter), ['X', 'Q', 'Z']);
      game.drop(1, 0);
      expect(game.tray[1].letter, isIn(english.alphabet));
    });

    test('bad starting rows are refused', () {
      TurnBasedGame build(List<String> rows) => TurnBasedGame(
        language: english,
        dictionary: Dictionary(const []),
        seed: 1,
        rules: const GameRules(width: 3, height: 2),
        startingRows: rows,
      );
      expect(() => build(['AB']), throwsArgumentError);
      expect(() => build(['A..', '...']), throwsArgumentError);
      expect(() => build(['...', '...', '...']), throwsArgumentError);
    });
  });
}
