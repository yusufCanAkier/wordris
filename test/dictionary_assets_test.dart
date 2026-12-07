import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris_core/wordris_core.dart';

/// Checks the word lists that ship with the app, not the code that reads
/// them: a bad rebuild of the lists must fail here.
void main() {
  Dictionary load(Language language) => Dictionary.fromLines(
    File('assets/dict/${language.code}.txt').readAsStringSync(),
  );

  for (final language in Language.all) {
    group('${language.code} word list', () {
      final dictionary = load(language);

      test('is large enough to play with', () {
        expect(dictionary.length, greaterThan(5000));
      });

      test('uses only letters the game can deal, 3 to 8 per word', () {
        final alphabet = language.alphabet.toSet();
        for (final word in dictionary.words) {
          expect(word.length, inInclusiveRange(3, 8), reason: word);
          for (final letter in word.split('')) {
            expect(alphabet, contains(letter), reason: word);
          }
        }
      });

      test('is already normalised', () {
        for (final word in dictionary.words) {
          expect(language.normalize(word), word);
        }
      });
    });
  }

  test('Turkish list has everyday words and no inflected forms', () {
    final dictionary = load(Language.turkish);
    for (final word in ['KEDİ', 'ELMA', 'KİTAP', 'ŞEKER', 'IŞIK', 'ÇAY']) {
      expect(dictionary.contains(word), isTrue, reason: word);
    }
    for (final word in ['EVLER', 'GELDİ', 'AAA', 'CAT']) {
      expect(dictionary.contains(word), isFalse, reason: word);
    }
  });

  test('English list has everyday words in both spellings', () {
    final dictionary = load(Language.english);
    for (final word in ['CAT', 'HOUSE', 'QUIZ', 'COLOR', 'COLOUR']) {
      expect(dictionary.contains(word), isTrue, reason: word);
    }
    for (final word in ['AAH', 'ZZZ', 'KEDİ']) {
      expect(dictionary.contains(word), isFalse, reason: word);
    }
  });

  test('every word list header names its source and licence', () {
    for (final language in Language.all) {
      final header = File('assets/dict/${language.code}.txt')
          .readAsLinesSync()
          .takeWhile((line) => line.startsWith('#'))
          .join('\n');
      expect(header, contains('docs/sozluk.md'));
      expect(header.toLowerCase(), contains('licen'));
    }
  });
}
