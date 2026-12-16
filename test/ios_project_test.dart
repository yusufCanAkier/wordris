import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris/app/app_name.dart';
import 'package:wordris/app/l10n/texts.dart';

/// The iOS project cannot be built where these tests run. They keep the
/// promises the cloud build relies on from being broken unnoticed.
void main() {
  String read(String path) => File(path).readAsStringSync();

  Iterable<String> setting(String project, String name) => RegExp(
    '^\\s*$name = (.*);\$',
    multiLine: true,
  ).allMatches(project).map((match) => match.group(1)!);

  group('the identity of the iOS app', () {
    test('is set in ios/AppIdentity.xcconfig', () {
      final identity = read('ios/AppIdentity.xcconfig');

      for (final name in [
        'WORDRIS_BUNDLE_ID',
        'WORDRIS_TEAM_ID',
        'WORDRIS_DISPLAY_NAME',
        'WORDRIS_PRODUCT_NAME',
      ]) {
        expect(
          RegExp('^$name *=', multiLine: true).allMatches(identity),
          hasLength(1),
          reason: name,
        );
      }
      // The identifiers registered in the Apple Developer account; the
      // cloud build refuses a placeholder.
      expect(identity, contains('WORDRIS_BUNDLE_ID = com.diagrun.wordgame\n'));
      expect(identity, contains('WORDRIS_TEAM_ID = 9TLRT2N8SF\n'));
    });

    test('is read by every build configuration', () {
      for (final config in ['Debug', 'Release']) {
        expect(
          read('ios/Flutter/$config.xcconfig'),
          contains('#include "../AppIdentity.xcconfig"'),
        );
      }
    });

    test('is not repeated in the Xcode project', () {
      final project = read('ios/Runner.xcodeproj/project.pbxproj');

      expect(setting(project, 'PRODUCT_BUNDLE_IDENTIFIER').toSet(), {
        r'"$(WORDRIS_BUNDLE_ID)"',
        r'"$(WORDRIS_BUNDLE_ID).RunnerTests"',
      });
      expect(setting(project, 'DEVELOPMENT_TEAM').toSet(), {
        r'"$(WORDRIS_TEAM_ID)"',
      });
      final plist = read('ios/Runner/Info.plist');
      for (final key in ['CFBundleDisplayName', 'CFBundleName']) {
        expect(
          plist,
          matches(
            RegExp(
              '<key>$key</key>\\s*'
              r'<string>\$\(WORDRIS_DISPLAY_NAME\)</string>',
            ),
          ),
          reason: key,
        );
      }
    });
  });

  group('the name of the built app', () {
    final project = read('ios/Runner.xcodeproj/project.pbxproj');
    final scheme = read(
      'ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
    );
    final productName = RegExp(
      r'^WORDRIS_PRODUCT_NAME = (.*)$',
      multiLine: true,
    ).firstMatch(read('ios/AppIdentity.xcconfig'))!.group(1)!;

    test('is the game\'s own, not the one every Flutter project starts '
        'with', () {
      expect(productName, 'Lettiko');
      // It becomes a file name and a Swift module name.
      expect(productName, matches(RegExp(r'^[A-Za-z][A-Za-z0-9]*$')));
    });

    test('reaches the app target from ios/AppIdentity.xcconfig', () {
      // Three build configurations of the app, three of its test bundle.
      expect(setting(project, 'PRODUCT_NAME').toList()..sort(), [
        for (var i = 0; i < 3; i++) r'"$(TARGET_NAME)"',
        for (var i = 0; i < 3; i++) r'"$(WORDRIS_PRODUCT_NAME)"',
      ]);
      final ofTheApp = RegExp(
        r'buildSettings = \{[^}]*INFOPLIST_FILE = Runner/Info\.plist;[^}]*\}',
      ).allMatches(project);
      expect(ofTheApp, hasLength(3));
      for (final block in ofTheApp) {
        expect(
          block.group(0),
          contains(r'PRODUCT_NAME = "$(WORDRIS_PRODUCT_NAME)";'),
        );
      }
      // The test bundle is loaded into the app under the same name.
      expect(setting(project, 'TEST_HOST').toSet(), {
        r'"$(BUILT_PRODUCTS_DIR)/$(WORDRIS_PRODUCT_NAME).app/'
            r'$(BUNDLE_EXECUTABLE_FOLDER_PATH)/$(WORDRIS_PRODUCT_NAME)"',
      });
    });

    test('is written nowhere else in the Xcode project', () {
      expect(project, isNot(contains(productName)));
      expect(scheme, isNot(contains(productName)));
      // The executable and the Swift module take their names from the
      // product name; a setting of their own would part them from it.
      for (final path in [
        'ios/Runner.xcodeproj/project.pbxproj',
        'ios/AppIdentity.xcconfig',
        'ios/AdIdentity.xcconfig',
        'ios/Linking.xcconfig',
        'ios/Flutter/Debug.xcconfig',
        'ios/Flutter/Release.xcconfig',
      ]) {
        expect(
          read(path),
          isNot(matches(RegExp(r'(EXECUTABLE_NAME|PRODUCT_MODULE_NAME)\s*='))),
          reason: path,
        );
      }
    });

    test('is what Info.plist names as the executable and as the module of '
        'the scene delegate', () {
      final plist = read('ios/Runner/Info.plist');

      expect(
        plist,
        matches(
          RegExp(
            r'<key>CFBundleExecutable</key>\s*'
            r'<string>\$\(EXECUTABLE_NAME\)</string>',
          ),
        ),
      );
      expect(
        plist,
        matches(
          RegExp(
            r'<key>UISceneDelegateClassName</key>\s*'
            r'<string>\$\(PRODUCT_MODULE_NAME\)\.SceneDelegate</string>',
          ),
        ),
      );
    });

    test('is not expected to be Runner by any file of the app', () {
      // The Swift module is no longer called Runner: nothing may ask for a
      // class or a header of that module by name.
      for (final file in [
        ...Directory('ios/Runner').listSync(recursive: true),
        ...Directory('ios/RunnerTests').listSync(recursive: true),
      ].whereType<File>()) {
        if (!RegExp(r'\.(swift|h|m|storyboard|plist)$').hasMatch(file.path)) {
          continue;
        }
        final text = file.readAsStringSync();
        for (final name in [
          'customModule="Runner"',
          'import Runner',
          'Runner-Swift.h',
          'Runner.AppDelegate',
          'Runner.SceneDelegate',
        ]) {
          expect(text, isNot(contains(name)), reason: file.path);
        }
      }
    });

    test('leaves the target, the scheme and the project with the names '
        'Flutter\'s tools look for', () {
      expect(project, contains('name = Runner;'));
      expect(project, contains('productName = Runner;'));
      expect(scheme, contains('BlueprintName = "Runner"'));
      expect(
        scheme,
        contains('ReferencedContainer = "container:Runner.xcodeproj"'),
      );
      expect(File('ios/Runner/Info.plist').existsSync(), isTrue);
      expect(
        read('codemagic.yaml'),
        contains('--project ios/Runner.xcodeproj'),
      );
    });
  });

  group('the name the player sees', () {
    test('is the store name', () {
      expect(appName, 'Lettiko');
    });

    test('is the same on iOS', () {
      expect(
        read('ios/AppIdentity.xcconfig'),
        contains('WORDRIS_DISPLAY_NAME = $appName\n'),
      );
    });

    test('is the same on the web page', () {
      final page = read('web/index.html');
      final manifest = read('web/manifest.json');

      expect(page, contains('<title>$appName</title>'));
      expect(
        page,
        contains('<meta name="apple-mobile-web-app-title" content="$appName">'),
      );
      expect(page, contains('$appName yükleniyor…'));
      expect(manifest, contains('"name": "$appName"'));
      expect(manifest, contains('"short_name": "$appName"'));
    });

    test('has replaced the code name wherever the player looks', () {
      for (final path in [
        'web/index.html',
        'web/manifest.json',
        'ios/Runner/Info.plist',
        'ios/Runner/tr.lproj/InfoPlist.strings',
        'ios/Runner/en.lproj/InfoPlist.strings',
      ]) {
        expect(
          read(path).toLowerCase().replaceAll('wordris_', ''),
          isNot(contains('wordris')),
          reason: path,
        );
      }
    });
  });

  group('the iOS app', () {
    test('is for the iPhone, held upright', () {
      final project = read('ios/Runner.xcodeproj/project.pbxproj');
      final info = read('ios/Runner/Info.plist');

      expect(setting(project, 'TARGETED_DEVICE_FAMILY').toSet(), {'1'});
      expect(
        RegExp(r'UIInterfaceOrientation\w+').allMatches(info).map((match) {
          return match.group(0);
        }),
        ['UIInterfaceOrientationPortrait'],
      );
    });

    test('says it uses no encryption of its own', () {
      expect(
        read('ios/Runner/Info.plist'),
        matches(
          RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false\s*/>'),
        ),
      );
    });

    test('ships its privacy manifest', () {
      final project = read('ios/Runner.xcodeproj/project.pbxproj');
      final manifest = read('ios/Runner/PrivacyInfo.xcprivacy');

      expect(project, contains('PrivacyInfo.xcprivacy in Resources */,'));
      expect(
        manifest,
        matches(RegExp(r'<key>NSPrivacyTracking</key>\s*<false\s*/>')),
      );
      // The save and the settings are kept in the app's preferences.
      expect(manifest, contains('NSPrivacyAccessedAPICategoryUserDefaults'));
    });

    test('takes its ad app identifier from ios/AdIdentity.xcconfig', () {
      final identity = read('ios/AdIdentity.xcconfig');

      for (final name in [
        'WORDRIS_ADMOB_APP_ID',
        'WORDRIS_AD_REWARDED',
        'WORDRIS_AD_INTERSTITIAL',
      ]) {
        expect(
          RegExp('^$name *=', multiLine: true).allMatches(identity),
          hasLength(1),
          reason: name,
        );
      }
      for (final config in ['Debug', 'Release']) {
        expect(
          read('ios/Flutter/$config.xcconfig'),
          contains('#include "../AdIdentity.xcconfig"'),
        );
      }
      expect(
        read('ios/Runner/Info.plist'),
        matches(
          RegExp(
            r'<key>GADApplicationIdentifier</key>\s*'
            r'<string>\$\(WORDRIS_ADMOB_APP_ID\)</string>',
          ),
        ),
      );
      // The game reads the ad units from the bundled copy of the file.
      expect(read('pubspec.yaml'), contains('- ios/AdIdentity.xcconfig'));
    });

    test('says why it asks to track, in Turkish and in English', () {
      final project = read('ios/Runner.xcodeproj/project.pbxproj');

      expect(
        read('ios/Runner/Info.plist'),
        contains('<key>NSUserTrackingUsageDescription</key>'),
      );
      expect(project, contains('InfoPlist.strings in Resources */,'));
      for (final language in ['tr', 'en']) {
        expect(
          read('ios/Runner/$language.lproj/InfoPlist.strings').trim(),
          matches(RegExp(r'^"NSUserTrackingUsageDescription" = ".{40,}";$')),
          reason: language,
        );
        expect(project, contains('path = $language.lproj/InfoPlist.strings;'));
      }
      expect(
        read('ios/Runner/tr.lproj/InfoPlist.strings'),
        contains('İzin verirsen'),
      );
    });

    test('says it speaks Turkish and English, English on any other device', () {
      final info = read('ios/Runner/Info.plist');
      final project = read('ios/Runner.xcodeproj/project.pbxproj');

      final listed = RegExp(
        r'<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>',
        dotAll: true,
      ).firstMatch(info)!.group(1)!;
      expect(
        RegExp(r'<string>([^<]+)</string>')
            .allMatches(listed)
            .map((match) => match.group(1)),
        unorderedEquals([
          for (final language in UiLanguage.values) language.code,
        ]),
      );
      for (final language in UiLanguage.values) {
        expect(
          File('ios/Runner/${language.code}.lproj/InfoPlist.strings')
              .existsSync(),
          isTrue,
          reason: language.code,
        );
      }
      // What iOS shows on a device set to neither: the language of the
      // plain `Info.plist`, which is English like the game's own choice.
      expect(project, contains('developmentRegion = en;'));
      expect(
        info,
        contains(
          '<key>CFBundleDevelopmentRegion</key>\n'
          '\t<string>\$(DEVELOPMENT_LANGUAGE)</string>',
        ),
      );
      expect(UiLanguage.forLocale(const Locale('de')), UiLanguage.english);
    });

    test('lists the ad networks whose installs it may report', () {
      final ids = RegExp(
        r'<key>SKAdNetworkIdentifier</key>\s*<string>([^<]+)</string>',
      ).allMatches(read('ios/Runner/Info.plist')).map((m) => m.group(1)!);

      expect(ids, hasLength(50));
      expect(ids.toSet(), hasLength(50));
      expect(ids, contains('cstr6suwn9.skadnetwork'));
      expect(
        ids.every(RegExp(r'^[a-z0-9]{10}\.skadnetwork$').hasMatch),
        isTrue,
      );
    });

    test('has one opaque 1024 px icon', () {
      final icons = Directory('ios/Runner/Assets.xcassets/AppIcon.appiconset')
          .listSync()
          .map((file) => file.uri.pathSegments.last)
          .toSet();
      expect(icons, {'AppIcon-1024.png', 'Contents.json'});

      // PNG header: width and height at bytes 16-23, colour type at byte 25.
      final png = File(
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png',
      ).readAsBytesSync();
      int at(int offset) => (png[offset + 2] << 8) | png[offset + 3];
      expect([at(16), at(20)], [1024, 1024]);
      expect(png[25], 2, reason: 'App Store icons may not have transparency');
    });
  });

  group('the web icons', () {
    // PNG header: width and height at bytes 16-23.
    List<int> sizeOf(String path) {
      final png = File(path).readAsBytesSync();
      int at(int offset) => (png[offset + 2] << 8) | png[offset + 3];
      return [at(16), at(20)];
    }

    test('are as large as the manifest says', () {
      final icons = RegExp(r'"src": "([^"]+)",\s*"sizes": "(\d+)x(\d+)"')
          .allMatches(read('web/manifest.json'))
          .toList();

      expect(icons, hasLength(4));
      for (final icon in icons) {
        expect(sizeOf('web/${icon.group(1)}'), [
          int.parse(icon.group(2)!),
          int.parse(icon.group(3)!),
        ], reason: icon.group(1));
      }
    });

    test('are drawn with the app icon, from one script', () {
      final script = read('tool/icons/make_icons.py');

      for (final path in [
        'AppIcon.appiconset/AppIcon-1024.png',
        'LaunchImage.imageset/LaunchImage',
        'web/icons/Icon-',
        'web/favicon.png',
      ]) {
        expect(script, contains(path), reason: path);
      }
      // The mark is shapes only: no letter, and so no typeface to load.
      expect(script, isNot(contains('ImageFont')));
      expect(script, isNot(contains('LETTER')));
    });

    test('wear the colours of the game, and every page starts on its '
        'ground', () {
      final theme = read('lib/app/theme.dart');
      String hex(String name) =>
          RegExp('static const $name = Color\\(0xFF([0-9A-F]{6})\\);')
              .firstMatch(theme)!
              .group(1)!;
      String tuple(String hex) =>
          '(0x${hex.substring(0, 2)}, 0x${hex.substring(2, 4)}, '
          '0x${hex.substring(4)})';

      final script = read('tool/icons/make_icons.py');
      for (final (name, colour) in [
        ('GROUND', 'ground'),
        ('DISC', 'disc'),
        ('DISC_EDGE', 'discEdge'),
        ('CORAL', 'coral'),
        ('CORAL_EDGE', 'coralEdge'),
      ]) {
        expect(script, contains('$name = ${tuple(hex(colour))}'), reason: name);
      }

      final ground = '#${hex('ground')}';
      final page = read('web/index.html');
      expect(page, contains('background: $ground;'));
      expect(page, contains('<meta name="theme-color" content="$ground">'));
      final manifest = read('web/manifest.json');
      expect(manifest, contains('"background_color": "$ground"'));
      expect(manifest, contains('"theme_color": "$ground"'));
      expect(read('web/pages.css'), contains('background: $ground;'));

      final launch = RegExp(
        r'<color key="backgroundColor" red="([\d.]+)" green="([\d.]+)" '
        r'blue="([\d.]+)" alpha="1"',
      ).firstMatch(read('ios/Runner/Base.lproj/LaunchScreen.storyboard'))!;
      final painted = [
        for (var part = 1; part <= 3; part++)
          (double.parse(launch.group(part)!) * 255)
              .round()
              .toRadixString(16)
              .padLeft(2, '0'),
      ].join();
      expect('#$painted', ground.toLowerCase());
    });
  });

  group('the cloud build', () {
    final workflow = read('codemagic.yaml');

    test('uses the Flutter version of the repository', () {
      final version = read('.flutter-version').trim();

      expect(
        RegExp(
          r'^\s*flutter: (\S+)$',
          multiLine: true,
        ).allMatches(workflow).map((match) => match.group(1)),
        [version],
      );
    });

    test('takes the version from pubspec.yaml and counts the builds '
        'itself', () {
      expect(
        read('pubspec.yaml'),
        matches(RegExp(r'^version: 1\.0\.0\+4$', multiLine: true)),
      );
      expect(workflow, isNot(contains('--build-name')));
      expect(workflow, contains('get-latest-testflight-build-number'));
      expect(workflow, contains(r'--build-number="$IOS_BUILD_NUMBER"'));
    });

    test('numbers a build no lower than pubspec.yaml says', () {
      final script = RegExp(
        r'- name: Derleme numarası\n\s*script: \|\n((?:(?: {10}.*)?\n)+)',
      ).firstMatch(workflow)!.group(1)!;
      final lines = script.split('\n').map((line) => line.trim()).toList();
      final start = lines.indexWhere(
        (line) => line.startsWith('BUILD_NUMBER='),
      );
      final end = lines.indexWhere((line) => line.startsWith('echo'), start);

      // The step, with the answer of App Store Connect put in its place.
      String number(String latest) {
        final result = Process.runSync('sh', [
          '-c',
          [
            'LATEST="$latest"',
            ...lines.sublist(start, end),
            r'echo "$BUILD_NUMBER"',
          ].join('\n'),
        ]);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        return (result.stdout as String).trim();
      }

      expect(number(''), '4');
      expect(number('1'), '4');
      expect(number('2'), '4');
      expect(number('3'), '4');
      expect(number('4'), '5');
      expect(number('41'), '42');
    });

    test('runs on the machine the free minutes are for', () {
      expect(
        RegExp(
          r'^\s*instance_type: (\S+)$',
          multiLine: true,
        ).allMatches(workflow).map((match) => match.group(1)),
        ['mac_mini_m2'],
      );
    });

    test('does not start on every push', () {
      final events = RegExp(
        r'^\s*events:\n((?:\s*- \w+\n)+)',
        multiLine: true,
      ).firstMatch(workflow)!.group(1)!;

      expect(events.trim(), '- tag');
    });

    test('writes the ad identifiers before it builds', () {
      const step = 'sh ios/ci_scripts/write_ad_identity.sh';

      expect(workflow, contains(step));
      expect(
        workflow.indexOf(step),
        lessThan(workflow.indexOf('flutter build')),
      );
      expect(workflow, isNot(contains('ca-app-pub-')));
      expect(read('ios/ci_scripts/ci_post_clone.sh'), contains(step));
    });

    test('takes the bundle identifier from ios/AppIdentity.xcconfig', () {
      expect(workflow, contains('ios/AppIdentity.xcconfig'));
      expect(workflow, isNot(contains('com.example.wordris')));
    });

    test('takes the name of the built app from there too, and has the '
        'package held to it', () {
      expect(
        workflow,
        contains(
          r"""APP_PRODUCT_NAME="$(sed -n 's/^WORDRIS_PRODUCT_NAME *= *//p' """
          'ios/AppIdentity.xcconfig',
        ),
      );
      expect(
        workflow,
        contains(r'echo "APP_PRODUCT_NAME=$APP_PRODUCT_NAME" >> "$CM_ENV"'),
      );
      expect(workflow, contains(r'--product-name "$APP_PRODUCT_NAME"'));
      expect(workflow, isNot(contains('Lettiko')));
    });
  });
}
