import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris/app/app_name.dart';
import 'package:wordris/app/services/links.dart';

/// The privacy policy and the support page are published with the web build
/// (`web/` is copied into it as it is). The App Store listing and the ad
/// consent message point at these addresses, so they must not go missing.
///
/// The site has its own domain, so that no address a reviewer or a player
/// sees carries the code name.
void main() {
  String read(String path) => File(path).readAsStringSync();

  const pages = {
    'web/privacy/index.html': 'tr',
    'web/privacy/en/index.html': 'en',
    'web/support/index.html': 'tr',
    'web/support/en/index.html': 'en',
  };

  final domain = read('web/CNAME').trim();

  test('the site, the link in the game and the build agree on the domain', () {
    expect(domain, 'lettiko.diagrun.com');
    expect(privacyPolicyAddress.scheme, 'https');
    expect(privacyPolicyAddress.host, domain);
    expect(
      File('web${privacyPolicyAddress.path}index.html').existsSync(),
      isTrue,
    );

    // The pages are served from the root of the domain, and nothing is
    // published until GitHub Pages is set to that domain.
    final workflow = read('.github/workflows/ci.yml');
    expect(workflow, contains(RegExp(r'--base-href / ')));
    expect(workflow, contains('SITE_DOMAIN: $domain\n'));
  });

  test('no published address or page carries the code name', () {
    final published = Directory('web')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => RegExp(r'\.(html|json|css)$').hasMatch(file.path));
    expect(published, isNotEmpty);
    for (final file in published) {
      final text = file.readAsStringSync().toLowerCase();
      expect(text, isNot(contains('wordris')), reason: file.path);
      expect(text, isNot(contains('github.io')), reason: file.path);
    }
    expect('$privacyPolicyAddress'.toLowerCase(), isNot(contains('wordris')));
  });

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

  // AdMob reads this file from the root of the website the App Store
  // listing names, and checks the app's ad account against it. Only the
  // publisher identifier belongs here; the ad units stay out of the
  // repository.
  test('app-ads.txt at the root of the site names one Google seller', () {
    final lines = read('web/app-ads.txt')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !line.startsWith('#'))
        .toList();
    expect(lines, hasLength(1));
    expect(
      lines.single,
      matches(RegExp(r'^google\.com, pub-\d{16}, DIRECT, f08c47fec0942fa0$')),
    );
  });

  test('the two languages of a page link to each other', () {
    for (final folder in ['privacy', 'support']) {
      expect(read('web/$folder/index.html'), contains('href="en/"'));
      expect(read('web/$folder/en/index.html'), contains('href="../"'));
    }
  });
}
