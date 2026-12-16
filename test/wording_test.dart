import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The game no longer describes itself as letters that fall and words that
/// burst; what a player reads says that words are built, counted and leave
/// the board. The endless mode, where letters do fall, is not in this build
/// (`Features.endless`), so its screen and its texts are left out.
void main() {
  final turkish = RegExp(r'düşen|düşür|düşer|patla', caseSensitive: false);
  final english = RegExp(
    r'\bfalling\b|\bdrop|\bpop(s|ped|ping)?\b|\bburst',
    caseSensitive: false,
  );

  /// The lines of [path] that a player may read: for Dart, those with a
  /// string in them, comments left out.
  Iterable<(int, String)> shownLines(String path) sync* {
    final lines = File(path).readAsLinesSync();
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      if (path.endsWith('.dart')) {
        if (line.trimLeft().startsWith('//')) continue;
        if (!line.contains("'") && !line.contains('"')) continue;
      }
      yield (index + 1, line);
    }
  }

  List<String> filesUnder(String directory, bool Function(String) wanted) => [
    for (final entry in Directory(directory).listSync(recursive: true))
      if (entry is File && wanted(entry.path.replaceAll(r'\', '/')))
        entry.path.replaceAll(r'\', '/'),
  ]..sort();

  void expectNone(Iterable<String> paths, RegExp words) {
    final found = <String>[];
    for (final path in paths) {
      for (final (number, line) in shownLines(path)) {
        if (words.hasMatch(line)) found.add('$path:$number: ${line.trim()}');
      }
    }
    expect(found, isEmpty, reason: found.join('\n'));
  }

  test('the screens do not speak of falling letters or bursting words', () {
    final screens = filesUnder(
      'lib/app',
      (path) =>
          path.endsWith('.dart') &&
          !path.endsWith('/endless_screen.dart') &&
          !path.endsWith('/endless_texts.dart'),
    );
    expect(screens, contains('lib/app/screens/home_screen.dart'));
    expect(screens, contains('lib/app/tutorial.dart'));
    expect(screens, contains('lib/app/l10n/texts_tr.dart'));
    expectNone(screens, turkish);
  });

  test('nor do they in English', () {
    expectNone(['lib/app/l10n/texts_en.dart'], english);
  });

  test('the published pages do not either, in Turkish or in English', () {
    final pages = filesUnder(
      'web',
      (path) => path.endsWith('.html') || path.endsWith('manifest.json'),
    );
    expect(pages, contains('web/index.html'));
    expect(pages, contains('web/support/en/index.html'));
    expectNone(pages, turkish);
    expectNone(pages.where((path) => path.contains('/en/')), english);
  });

  test('the support pages do not answer questions about the endless mode', () {
    for (final path in [
      'web/support/index.html',
      'web/support/en/index.html',
    ]) {
      final page = File(path).readAsStringSync().toLowerCase();
      expect(page, isNot(contains('sonsuz')), reason: path);
      expect(page, isNot(contains('endless')), reason: path);
    }
  });

  test('neither does what iOS shows under the icon or when it asks', () {
    final strings = filesUnder(
      'ios/Runner',
      (path) => path.endsWith('.strings') || path.endsWith('Info.plist'),
    );
    expect(strings, isNotEmpty);
    expectNone(strings, turkish);
    expectNone(strings, english);
  });
}
