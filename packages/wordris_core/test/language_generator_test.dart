import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

void main() {
  group('SeededRng', () {
    test('same seed gives the same sequence', () {
      final a = SeededRng(42);
      final b = SeededRng(42);
      expect(
        [for (var i = 0; i < 20; i++) a.nextUint32()],
        [for (var i = 0; i < 20; i++) b.nextUint32()],
      );
    });

    test('different seeds give different sequences', () {
      final a = SeededRng(1);
      final b = SeededRng(2);
      expect([
        for (var i = 0; i < 5; i++) a.nextUint32(),
      ], isNot([for (var i = 0; i < 5; i++) b.nextUint32()]));
    });

    // Pins the exact output so that a change in the algorithm, or a platform
    // that computes it differently, is caught: saved seeds must keep
    // producing the same games.
    test('sequence is pinned', () {
      final rng = SeededRng(2026);
      expect(
        [for (var i = 0; i < 4; i++) rng.nextUint32()],
        [2707732072, 3265010236, 2058150129, 820299432],
      );
    });

    test('values stay in range', () {
      final rng = SeededRng(7);
      for (var i = 0; i < 1000; i++) {
        expect(rng.nextInt(6), inInclusiveRange(0, 5));
        expect(rng.nextDouble(), allOf(greaterThanOrEqualTo(0), lessThan(1)));
      }
      expect(() => rng.nextInt(0), throwsArgumentError);
    });

    test('shuffle keeps the same elements', () {
      final items = [for (var i = 0; i < 30; i++) i];
      SeededRng(3).shuffle(items);
      expect(items.toSet(), {for (var i = 0; i < 30; i++) i});
      expect(items, isNot([for (var i = 0; i < 30; i++) i]));
    });
  });

  group('Language', () {
    test('Turkish has 29 letters and English 26', () {
      expect(Language.turkish.alphabet, hasLength(29));
      expect(Language.english.alphabet, hasLength(26));
    });

    test('Turkish dotted and dotless i map to separate tiles', () {
      final tr = Language.turkish;
      expect(tr.normalize('kedi'), 'KEDİ');
      expect(tr.normalize('ışık'), 'IŞIK');
      expect(tr.normalize('İĞNE'), 'İĞNE');
      expect(tr.normalize('ILIK'), 'ILIK');
      expect(tr.alphabet, containsAll(['I', 'İ']));
    });

    test('Turkish folds circumflexed vowels', () {
      expect(Language.turkish.normalize('kâr'), 'KAR');
      expect(Language.turkish.normalize('hâlâ'), 'HALA');
      expect(Language.turkish.normalize('millî'), 'MİLLİ');
    });

    test('characters without a tile make a word unusable', () {
      expect(Language.turkish.normalize('taxi'), isNull);
      expect(Language.turkish.normalize('show'), isNull);
      expect(Language.english.normalize('çay'), isNull);
      expect(Language.english.normalize("don't"), isNull);
    });

    test('English upper-casing is plain', () {
      expect(Language.english.normalize('Quiz'), 'QUIZ');
    });

    test('every letter has a bag count and a score', () {
      for (final language in Language.all) {
        for (final letter in language.alphabet) {
          expect(language.letterCounts[letter], greaterThan(0));
          expect(language.scoreOf(letter), greaterThan(0));
        }
        expect(language.vowels.every(language.alphabet.contains), isTrue);
      }
    });

    test('byCode finds languages', () {
      expect(Language.byCode('tr'), same(Language.turkish));
      expect(Language.byCode('en'), same(Language.english));
      expect(Language.byCode('xx'), isNull);
    });
  });

  group('Dictionary', () {
    test('fromLines skips blanks and comments', () {
      final dictionary = Dictionary.fromLines('# header\nKEDİ\n\n  ELMA  \n');
      expect(dictionary.length, 2);
      expect(dictionary.contains('KEDİ'), isTrue);
      expect(dictionary.contains('ELMA'), isTrue);
      expect(dictionary.contains('kedi'), isFalse);
    });

    test('normalized upper-cases with the language table', () {
      final dictionary = Dictionary.normalized([
        'kedi',
        'ışık',
        'taxi',
      ], Language.turkish);
      expect(dictionary.words.toSet(), {'KEDİ', 'IŞIK'});
    });
  });

  group('LetterGenerator', () {
    for (final language in Language.all) {
      group(language.code, () {
        test('same seed deals the same letters', () {
          final a = LetterGenerator(language: language, seed: 99);
          final b = LetterGenerator(language: language, seed: 99);
          expect(
            [for (var i = 0; i < 300; i++) a.next()],
            [for (var i = 0; i < 300; i++) b.next()],
          );
        });

        test('different seeds deal different letters', () {
          final a = LetterGenerator(language: language, seed: 1);
          final b = LetterGenerator(language: language, seed: 2);
          expect([
            for (var i = 0; i < 40; i++) a.next(),
          ], isNot([for (var i = 0; i < 40; i++) b.next()]));
        });

        test('only deals letters of the alphabet', () {
          final generator = LetterGenerator(language: language, seed: 5);
          for (var i = 0; i < 500; i++) {
            expect(language.alphabet, contains(generator.next()));
          }
        });

        test('every window of 8 letters has 2 to 5 vowels', () {
          for (var seed = 0; seed < 25; seed++) {
            final generator = LetterGenerator(language: language, seed: seed);
            final letters = [for (var i = 0; i < 400; i++) generator.next()];
            for (var start = 0; start + 8 <= letters.length; start++) {
              final vowels = letters
                  .sublist(start, start + 8)
                  .where(language.isVowel)
                  .length;
              expect(
                vowels,
                inInclusiveRange(2, 5),
                reason: 'seed $seed, letters $start..${start + 7}',
              );
            }
          }
        });

        test('long-run frequencies follow the bag', () {
          final generator = LetterGenerator(language: language, seed: 11);
          final counts = <String, int>{};
          const draws = 20000;
          for (var i = 0; i < draws; i++) {
            counts.update(generator.next(), (n) => n + 1, ifAbsent: () => 1);
          }
          final bagSize = language.letterCounts.values.reduce((a, b) => a + b);
          for (final letter in language.alphabet) {
            final expected = draws * language.letterCounts[letter]! / bagSize;
            expect(
              counts[letter] ?? 0,
              inInclusiveRange(expected * 0.6, expected * 1.4),
              reason: 'letter $letter',
            );
          }
        });
      });
    }

    // Pinned for the same reason as the RNG sequence: a seed identifies a
    // game (daily puzzle, bug replays), so its letters must not drift.
    test('dealt letters are pinned', () {
      String deal(Language language) {
        final generator = LetterGenerator(language: language, seed: 2026);
        return [for (var i = 0; i < 16; i++) generator.next()].join();
      }

      expect(deal(Language.turkish), 'AIŞŞUTRLPİLEFTAK');
      expect(deal(Language.english), 'BGTTUUSMRNIEETAJ');
    });

    test('helpfulLetters lists letters that complete a word', () {
      final finder = WordFinder(Dictionary(['CAT', 'CAR', 'DOG']));
      final generator = LetterGenerator(language: Language.english, seed: 1);
      final board = Board.fromRows(['....', 'CA..']);
      expect(generator.helpfulLetters(board, finder), ['R', 'T']);
      // Probing must not leave anything on the board.
      expect(board.toRows(), ['....', 'CA..']);
    });

    test('helpfulLetters considers vertical words', () {
      final finder = WordFinder(Dictionary(['CAT']));
      final generator = LetterGenerator(language: Language.english, seed: 1);
      // Dropping C on top of A over T spells CAT downwards.
      final board = Board.fromRows(['.', 'A', 'T']);
      expect(generator.helpfulLetters(board, finder), ['C']);
    });

    test('nextFor with full assist completes a word when it can', () {
      final finder = WordFinder(Dictionary(['CAT']));
      final board = Board.fromRows(['....', 'CA..']);
      for (var seed = 0; seed < 20; seed++) {
        final generator = LetterGenerator(
          language: Language.english,
          seed: seed,
        );
        expect(generator.nextFor(board, finder, assistChance: 1), 'T');
      }
    });

    test('nextFor without assist behaves like next', () {
      final finder = WordFinder(Dictionary(['CAT']));
      final board = Board.fromRows(['....', 'CA..']);
      final plain = LetterGenerator(language: Language.english, seed: 8);
      final assisted = LetterGenerator(language: Language.english, seed: 8);
      expect(
        [
          for (var i = 0; i < 50; i++)
            assisted.nextFor(board, finder, assistChance: 0),
        ],
        [for (var i = 0; i < 50; i++) plain.next()],
      );
    });

    test('assist keeps the vowel band', () {
      // Every vowel completes a word here, so an assisted generator would
      // deal only vowels if the band did not hold it back.
      final finder = WordFinder(
        Dictionary(['CAA', 'CAE', 'CAI', 'CAO', 'CAU']),
      );
      final board = Board.fromRows(['....', 'CA..']);
      final generator = LetterGenerator(language: Language.english, seed: 4);
      final letters = [
        for (var i = 0; i < 200; i++)
          generator.nextFor(board, finder, assistChance: 1),
      ];
      for (var start = 0; start + 8 <= letters.length; start++) {
        final vowels = letters
            .sublist(start, start + 8)
            .where(Language.english.isVowel)
            .length;
        expect(vowels, inInclusiveRange(2, 5));
      }
    });
  });
}
