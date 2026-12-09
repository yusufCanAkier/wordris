import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

void main() {
  // KEDİ and BOK are common, EVLERE is rare; BOK and BOKTAN are taboo.
  Dictionary layered() => Dictionary.normalized(
    ['kedi', 'ev', 'evler', 'bok', 'elma'],
    Language.turkish,
    wide: ['evlere', 'boktan'],
    hidden: ['bok', 'boktan'],
  );

  group('layers', () {
    test('a word list file marks hidden words and keeps the layers apart', () {
      final dictionary = Dictionary.fromLines(
        '# play\nKEDİ\n!BOK\n\nEVLER\n',
        wide: '# wide\nEVLERE\n!BOKTAN\n',
      );
      expect(dictionary.length, 3);
      expect(dictionary.words, unorderedEquals(['KEDİ', 'BOK', 'EVLER']));
      expect(dictionary.wideWords, unorderedEquals(['EVLERE', 'BOKTAN']));
      expect(dictionary.isHidden('BOK'), isTrue);
      expect(dictionary.isHidden('BOKTAN'), isTrue);
      expect(dictionary.isHidden('KEDİ'), isFalse);
      expect(dictionary.contains('!BOK'), isFalse);
    });

    test('only the play layer counts on its own; both count when spelled', () {
      final dictionary = layered();
      expect(dictionary.contains('EVLER'), isTrue);
      expect(dictionary.contains('EVLERE'), isFalse);
      expect(dictionary.accepts('EVLER'), isTrue);
      expect(dictionary.accepts('EVLERE'), isTrue);
      expect(dictionary.accepts('EVLERİ'), isFalse);
    });

    test('a hidden word still counts in its layer', () {
      final dictionary = layered();
      expect(dictionary.contains('BOK'), isTrue);
      expect(dictionary.accepts('BOKTAN'), isTrue);
      expect(dictionary.contains('BOKTAN'), isFalse);
    });

    test('the dealer is not led towards hidden or wide words', () {
      final dictionary = layered();
      expect(dictionary.isWordStart('KE'), isTrue);
      expect(dictionary.isWordStart('BO'), isFalse);
      expect(dictionary.isOneShortAtEnd('BO'), isFalse);
      expect(dictionary.isWordEnd('OK'), isFalse);
      expect(dictionary.isWordStart('EVLER'), isFalse);
      expect(dictionary.letterOccurrences().containsKey('B'), isFalse);
    });
  });

  group('in play', () {
    test('a wide word does not clear on its own', () {
      final finder = WordFinder(layered());
      final board = Board.fromRows(['EVLERE']);
      expect(finder.findAll(board).map((match) => match.word), ['EVLER']);
    });

    TurnBasedGame game(String row, List<String> tray) => TurnBasedGame(
      language: Language.turkish,
      dictionary: layered(),
      seed: 1,
      rules: GameRules(width: row.length, height: 2, assistChance: 0),
      startingRows: [row],
      openingLetters: tray,
    );

    test('a hidden word clears and scores but is not the longest word', () {
      final played = game('BO....', ['K', 'Z', 'Z']);
      final events = played.drop(0, 2);
      expect(events.whereType<WordsCleared>(), hasLength(1));
      expect(played.words, ['BOK']);
      expect(played.score, greaterThan(0));
      expect(played.longestWord, isNull);
    });

    test('hints and guidance never point at a hidden word', () {
      // K makes BOK, İ makes KEDİ.
      final both = game('BO.KED.', ['K', 'İ', 'Z']);
      expect(MoveAdvisor.hint(both)!.words, ['KEDİ']);
      expect(MoveAdvisor.completions(both, 0), isEmpty);
      expect(MoveAdvisor.bestMove(both)!.words, ['KEDİ']);

      // Without the İ there is nothing the game may show.
      final onlyHidden = game('BO.KED.', ['K', 'Z', 'Z']);
      expect(MoveAdvisor.hint(onlyHidden), isNull);
      expect(MoveAdvisor.bestMove(onlyHidden)!.words, isEmpty);
    });

    test('the player may spell a wide word, hidden or not', () {
      TapSelectGame spell(String row) {
        final game = BonusGame.fromRows(
          rows: [row],
          language: Language.turkish,
          dictionary: layered(),
        );
        for (var col = 0; col < row.length; col++) {
          game.tap(Cell(col, game.board.height - 1));
        }
        return game;
      }

      final rare = spell('EVLERE');
      expect(rare.isCurrentWordValid, isTrue);
      expect(rare.submit().first, isA<WordsCleared>());

      final taboo = spell('BOKTAN');
      expect(taboo.submit().first, isA<WordsCleared>());
      expect(taboo.longestWord, isNull);

      expect(spell('EVLERİ').submit().first, isA<WordRejected>());
    });

    test('a round goes on while a wide or a hidden word is left to spell', () {
      final dictionary = Dictionary.normalized(
        ['kedi', 'bok'],
        Language.turkish,
        wide: ['evlere'],
        hidden: ['bok'],
      );
      for (final (left, word) in [('EVLERE', 'EVLERE'), ('BOKZ..', 'BOK')]) {
        final game = BonusGame.fromRows(
          rows: ['KEDİ..', left],
          language: Language.turkish,
          dictionary: dictionary,
        );
        final top = game.board.height - 2;
        for (var col = 0; col < 4; col++) {
          game.tap(Cell(col, top));
        }
        final events = game.submit();
        expect(events.whereType<WordsRanOut>(), isEmpty, reason: left);
        expect(game.isOver, isFalse, reason: left);
        expect(game.outOfWords, isFalse, reason: left);
        expect(game.canSpellWord, isTrue, reason: left);
        // Nothing the game may show is left.
        expect(game.paths.hasWord(game.board), isFalse, reason: left);

        // Once it is spelled nothing is left, and then the round does end.
        for (var col = 0; col < word.length; col++) {
          game.tap(Cell(col, game.board.height - 1));
        }
        final last = game.submit();
        expect(
          (last.last as GameEnded).reason,
          GameOverReason.noWordsLeft,
          reason: left,
        );
      }
    });

    test('a hidden word is counted in the records but never kept', () {
      final stats = PlayerStats();
      final dictionary = layered();
      stats.wordsMade(['BOKTAN', 'KEDİ'], 'tr', isHidden: dictionary.isHidden);
      expect(stats.totalWords, 2);
      expect(stats.longestWord, 'KEDİ');
    });
  });
}
