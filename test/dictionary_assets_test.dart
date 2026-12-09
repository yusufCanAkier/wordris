import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris_core/wordris_core.dart';

/// Checks the word lists that ship with the app, not the code that reads
/// them: a bad rebuild of the lists must fail here.
void main() {
  String read(Language language, {String layer = ''}) =>
      File('assets/dict/${language.code}$layer.txt').readAsStringSync();

  Dictionary load(Language language) => Dictionary.fromLines(
    read(language),
    wide: read(language, layer: '.wide'),
  );

  for (final language in Language.all) {
    group('${language.code} word list', () {
      final dictionary = load(language);

      test('is large enough to play with', () {
        expect(dictionary.length, greaterThan(5000));
        expect(dictionary.wideWords.length, greaterThan(5000));
      });

      test('uses only letters the game can deal, 3 to 8 per word', () {
        final alphabet = language.alphabet.toSet();
        for (final word in [...dictionary.words, ...dictionary.wideWords]) {
          expect(word.length, inInclusiveRange(3, 8), reason: word);
          for (final letter in word.split('')) {
            expect(alphabet, contains(letter), reason: word);
          }
        }
      });

      test('is already normalised', () {
        for (final word in [...dictionary.words, ...dictionary.wideWords]) {
          expect(language.normalize(word), word);
        }
      });

      test('lists every word in one layer only', () {
        final wide = Dictionary.fromLines(read(language, layer: '.wide'));
        expect(wide.words.where(dictionary.contains), isEmpty);
      });
    });
  }

  test('Turkish play layer has everyday words and their common forms', () {
    final dictionary = load(Language.turkish);
    for (final word in [
      'KEDİ', 'ELMA', 'KİTAP', 'ŞEKER', 'IŞIK', 'ÇAY', 'KAĞIT', 'SİLAH', //
      'GEL', 'GELMEK', 'EVLER', 'EVDEN', 'GELDİ', 'GELDİM', 'OLACAK', 'YAPTIK',
      // Softening, a dropped vowel, a doubled consonant, a front-vowel
      // ending on a back-vowel word, a narrowed stem, irregular words.
      'KİTABI', 'GİDİYOR', 'BURNU', 'HAKKI', 'SAATLER', 'BEKLİYOR', 'RENGİ',
      'SUYU', 'BANA', 'DEDİ', 'YEDİ',
    ]) {
      expect(dictionary.contains(word), isTrue, reason: word);
    }
  });

  test('Turkish wide layer adds the rare entries and nothing made up', () {
    final dictionary = load(Language.turkish);
    for (final word in ['MANDIRA', 'İBRİK', 'KADMİYUM', 'SÖYLEV']) {
      expect(dictionary.contains(word), isFalse, reason: word);
      expect(dictionary.accepts(word), isTrue, reason: word);
    }
    for (final word in [
      'AAA', 'CAT', 'DNA', 'LAN', 'DEN', 'NÜN', //
      'KİTAPI', 'GİTİYOR', 'BURUNU', 'HAKI', 'SAATLAR', 'BEKLEYOR', 'EVLAR',
    ]) {
      expect(dictionary.accepts(word), isFalse, reason: word);
    }
  });

  test('English list has everyday words in both spellings', () {
    final dictionary = load(Language.english);
    for (final word in ['CAT', 'HOUSE', 'QUIZ', 'COLOR', 'COLOUR']) {
      expect(dictionary.contains(word), isTrue, reason: word);
    }
    for (final word in ['AAH', 'ZAX', 'CWM', 'QUIXOTIC']) {
      expect(dictionary.contains(word), isFalse, reason: word);
      expect(dictionary.accepts(word), isTrue, reason: word);
    }
    for (final word in ['ZZZ', 'KEDİ', 'USA']) {
      expect(dictionary.accepts(word), isFalse, reason: word);
    }
  });

  test('rude words count but are marked so that the game never shows them', () {
    final hidden = {
      Language.turkish: ['BOK', 'GÖT', 'SİKTİR', 'OROSPU', 'YARAK', 'TECAVÜZ'],
      Language.english: ['FUCK', 'SHIT', 'BITCH', 'CUNT', 'NIGGER', 'RAPE'],
    };
    final shown = {
      Language.turkish: ['SİKKE', 'AMA', 'BOKS', 'GÖTÜR', 'SEKSEN'],
      Language.english: ['PIMPLE', 'SQUAWK', 'COCKPIT', 'ASSESS', 'TITLE'],
    };
    for (final language in Language.all) {
      final dictionary = load(language);
      for (final word in hidden[language]!) {
        expect(dictionary.accepts(word), isTrue, reason: word);
        expect(dictionary.isHidden(word), isTrue, reason: word);
      }
      for (final word in shown[language]!) {
        expect(dictionary.isHidden(word), isFalse, reason: word);
      }
      final marked = [
        ...dictionary.words,
        ...dictionary.wideWords,
      ].where(dictionary.isHidden);
      expect(marked.length, inInclusiveRange(50, 500));
    }
  });

  test('every word list header names its source and licence', () {
    for (final language in Language.all) {
      for (final layer in ['', '.wide']) {
        final header = read(
          language,
          layer: layer,
        ).split('\n').takeWhile((line) => line.startsWith('#')).join('\n');
        expect(header, contains('docs/sozluk.md'));
        expect(header.toLowerCase(), contains('licen'));
      }
    }
  });
}
