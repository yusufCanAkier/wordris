import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris/app/l10n/texts.dart';
import 'package:wordris/app/launch_options.dart';
import 'package:wordris/app/services/links.dart';
import 'package:wordris/app/tutorial.dart';
import 'package:wordris_core/wordris_core.dart';

/// The screens speak Turkish on a device set to Turkish and English on any
/// other. What the screens look like in each is in `app_test.dart`; this
/// checks the choice and the two tables of texts.
void main() {
  final turkishLetters = RegExp('[çğıöşüÇĞİÖŞÜ]');

  T inLanguage<T>(UiLanguage language, T Function() read) {
    useUiLanguage(language);
    return read();
  }

  group('the choice', () {
    test('is Turkish for a Turkish device and English for any other', () {
      for (final locale in const [
        Locale('tr'),
        Locale('tr', 'TR'),
        Locale('tr', 'CY'),
        Locale('TR'),
      ]) {
        expect(
          UiLanguage.forLocale(locale),
          UiLanguage.turkish,
          reason: '$locale',
        );
      }
      for (final locale in const [
        Locale('en'),
        Locale('en', 'GB'),
        Locale('de', 'DE'),
        Locale('az'),
        Locale('ar'),
        Locale('ja'),
      ]) {
        expect(
          UiLanguage.forLocale(locale),
          UiLanguage.english,
          reason: '$locale',
        );
      }
    });

    test('stays Turkish for a device that has not said what it is set to', () {
      expect(UiLanguage.forLocale(const Locale('und')), UiLanguage.turkish);
    });

    test('a link sets it with `arayuz`, apart from the word language', () {
      LaunchOptions of(String query) => LaunchOptions.fromUri(
        Uri.parse('https://lettiko.diagrun.com/$query'),
      );

      expect(of('?arayuz=en').uiLanguage, UiLanguage.english);
      expect(of('?arayuz=en').language, isNull);
      expect(of('?arayuz=tr').uiLanguage, UiLanguage.turkish);
      expect(of('?dil=en').uiLanguage, isNull);
      expect(of('?dil=en').language, Language.english);
      expect(of('?arayuz=de').uiLanguage, isNull);
      expect(of('').uiLanguage, isNull);
    });

    test('a player who has not chosen gets the words of that language', () {
      expect(UiLanguage.turkish.wordLanguage, Language.turkish);
      expect(UiLanguage.english.wordLanguage, Language.english);
    });
  });

  group('the two tables', () {
    test('say which language they are', () {
      for (final language in UiLanguage.values) {
        expect(inLanguage(language, () => texts.language), language);
      }
    });

    test('teach the same lessons at the same moments', () {
      List<Object> lessons() => [
        LevelLessons.afterMove.map(
          (level, steps) => MapEntry(level, steps.length),
        ),
        LevelLessons.beforeJoker.keys.toList(),
        LevelLessons.afterJoker.keys.toList(),
        LevelLessons.intro.keys.toList(),
        texts.endless.intro.length,
      ];

      final turkish = inLanguage(UiLanguage.turkish, lessons);
      final english = inLanguage(UiLanguage.english, lessons);
      expect('$english', '$turkish');
      expect(turkish.first, isNotEmpty);
    });

    test('name every rival of the duel mode', () {
      for (final language in UiLanguage.values) {
        final rivals = inLanguage(language, () => texts.rivals);
        expect(
          rivals,
          hasLength(GameConfig.duelRivals.length),
          reason: '$language',
        );
        expect({
          for (final rival in rivals) rival.name,
        }, hasLength(rivals.length));
      }
    });

    test('name every joker, obstacle, bonus tier and kind of level', () {
      for (final language in UiLanguage.values) {
        useUiLanguage(language);
        final names = [
          for (final kind in JokerKind.values) ...[
            texts.jokerName(kind),
            texts.jokerTitle(kind),
          ],
          for (final kind in TileKind.values) texts.obstacles(2, kind),
          for (final tier in BonusTier.values) texts.tierName(tier),
        ];
        expect(names, everyElement(isNotEmpty), reason: '$language');
      }
    });

    test('the English one has no Turkish in it', () {
      final lines = File('lib/app/l10n/texts_en.dart').readAsLinesSync();
      expect([
        for (final (index, line) in lines.indexed)
          if (turkishLetters.hasMatch(line)) '${index + 1}: ${line.trim()}',
      ], isEmpty);

      useUiLanguage(UiLanguage.english);
      final endless = texts.endless;
      expect(
        [
          endless.title,
          endless.homeSummary,
          ...endless.intro,
          ...endless.rules(
            minWordLength: 3,
            wordsPerStage: 5,
            jokersPerGame: 3,
          ),
          endless.firstMoveHint,
          endless.newRecord,
          endless.next,
        ].where(turkishLetters.hasMatch),
        isEmpty,
      );
    });

    test('count in English: one word, two words', () {
      useUiLanguage(UiLanguage.english);
      expect(texts.wordCount(1), '1 word');
      expect(texts.wordCount(2), '2 words');
      expect(texts.moveCount(1), '1 move');
      expect(texts.moveCount(12), '12 moves');
      useUiLanguage(UiLanguage.turkish);
      expect(texts.wordCount(2), '2 kelime');
    });

    test('the privacy policy opens in the language of the screens', () {
      expect(privacyPolicyFor(UiLanguage.turkish), privacyPolicyAddress);
      final english = privacyPolicyFor(UiLanguage.english);
      expect('$english', 'https://lettiko.diagrun.com/privacy/en/');
      expect(File('web${english.path}index.html').existsSync(), isTrue);
    });
  });

  test('no screen writes a text of its own: they are all in the tables', () {
    // A text written in a screen would stay Turkish on an English device.
    // Only texts with a Turkish letter can be told apart here; the review
    // of a change has to catch the rest.
    final literal = RegExp(
      '\'[^\']*[çğıöşüÇĞİÖŞÜ][^\']*\'|"[^"]*[çğıöşüÇĞİÖŞÜ][^"]*"',
    );
    final found = <String>[];
    for (final entry in Directory('lib').listSync(recursive: true)) {
      final path = entry.path.replaceAll(r'\', '/');
      if (entry is! File || !path.endsWith('.dart')) continue;
      if (path.contains('/l10n/')) continue;
      for (final (index, line) in entry.readAsLinesSync().indexed) {
        if (line.trimLeft().startsWith('//')) continue;
        if (literal.hasMatch(line)) {
          found.add('$path:${index + 1}: ${line.trim()}');
        }
      }
    }
    expect(found, isEmpty, reason: found.join('\n'));
  });

  test('the page says it is loading in English to an English browser', () {
    final page = File('web/index.html').readAsStringSync();
    expect(page, contains("get('arayuz')"));
    expect(page, contains('Loading Lettiko…'));
  });
}
