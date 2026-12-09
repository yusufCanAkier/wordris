import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris/app/app_name.dart';

/// The privacy policy and the support page are published with the web build
/// (`web/` is copied into it as it is). The App Store listing and the ad
/// consent message point at these addresses, so they must not go missing.
void main() {
  String read(String path) => File(path).readAsStringSync();

  const pages = {
    'web/privacy/index.html': 'tr',
    'web/privacy/en/index.html': 'en',
    'web/support/index.html': 'tr',
    'web/support/en/index.html': 'en',
  };

  test('every page names the game, its language and a way to write', () {
    for (final MapEntry(key: path, value: language) in pages.entries) {
      final page = read(path);
      expect(page, contains('<html lang="$language">'), reason: path);
      expect(page, contains(appName), reason: path);
      expect(page, contains('href="mailto:'), reason: path);
    }
  });

  test('the pages can be scrolled, unlike the game page', () {
    for (final path in pages.keys) {
      final page = read(path);
      final up = '../' * (path.split('/').length - 2);
      expect(page, contains('href="${up}pages.css"'), reason: path);
    }
    final style = read('web/pages.css');
    expect(style, isNot(contains('overflow: hidden')));
    expect(style, isNot(contains('touch-action: none')));
  });

  test('the privacy policy says who serves the ads and what is asked', () {
    for (final path in pages.keys.where((path) => path.contains('privacy'))) {
      final page = read(path);
      for (final said in [
        'Google AdMob',
        'IDFA',
        'User Messaging Platform',
        'policies.google.com/privacy',
      ]) {
        expect(page, contains(said), reason: '$path: $said');
      }
    }
  });

  test('the two languages of a page link to each other', () {
    for (final folder in ['privacy', 'support']) {
      expect(read('web/$folder/index.html'), contains('href="en/"'));
      expect(read('web/$folder/en/index.html'), contains('href="../"'));
    }
  });
}
