import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cloud build checks the package it has built before uploading it
/// (`ios/ci_scripts/check_ipa.py`). No iOS app can be built where these
/// tests run, so the check is tried on small packages made up here.
void main() {
  const appId = 'ca-app-pub-1234567890123456~1234567890';
  const identity =
      '// Written for this build.\n'
      'WORDRIS_ADMOB_APP_ID = $appId\n'
      'WORDRIS_AD_REWARDED = ca-app-pub-1234567890123456/1111111111\n'
      'WORDRIS_AD_INTERSTITIAL = ca-app-pub-1234567890123456/2222222222\n';
  const marketplaceKit =
      '/System/Library/Frameworks/MarketplaceKit.framework/MarketplaceKit';
  // WORDRIS_PRODUCT_NAME of ios/AppIdentity.xcconfig.
  const productName = 'Lettiko';

  Map<String, Object> goodInfo() => {
    'CFBundleExecutable': productName,
    'CFBundleIdentifier': 'com.diagrun.wordgame',
    'CFBundleShortVersionString': '1.0.0',
    'CFBundleVersion': '3',
    'MinimumOSVersion': '15.0',
    'GADApplicationIdentifier': appId,
    'NSUserTrackingUsageDescription': 'Why the app asks to track.',
    'SKAdNetworkItems': [
      {'SKAdNetworkIdentifier': 'cstr6suwn9.skadnetwork'},
    ],
    'UILaunchStoryboardName': 'LaunchScreen',
    'UIApplicationSceneManifest': {
      'UISceneConfigurations': {
        'UIWindowSceneSessionRoleApplication': [
          {'UISceneConfigurationName': 'flutter'},
        ],
      },
    },
  };

  String plist(Object value) => switch (value) {
    final String text => '<string>${htmlEscape.convert(text)}</string>',
    final bool flag => flag ? '<true/>' : '<false/>',
    final List<Object> items => '<array>${items.map(plist).join()}</array>',
    final Map<String, Object> entries =>
      '<dict>${entries.entries.map((entry) => '<key>${entry.key}</key>'
          '${plist(entry.value)}').join()}</dict>',
    _ => throw ArgumentError.value(value),
  };

  /// A 64-bit Mach-O file that holds nothing but the libraries it loads.
  Uint8List machO(Map<String, bool> libraries) {
    final commands = BytesBuilder();
    libraries.forEach((name, required) {
      final text = utf8.encode(name);
      final size = (24 + text.length + 1 + 7) & ~7;
      final command = ByteData(size)
        ..setUint32(0, required ? 0x0C : 0x80000018, Endian.little)
        ..setUint32(4, size, Endian.little)
        ..setUint32(8, 24, Endian.little);
      commands.add(command.buffer.asUint8List()..setAll(24, text));
    });
    final header = ByteData(32)
      ..setUint32(0, 0xFEEDFACF, Endian.little)
      ..setUint32(4, 0x0100000C, Endian.little)
      ..setUint32(12, 2, Endian.little)
      ..setUint32(16, libraries.length, Endian.little)
      ..setUint32(20, commands.length, Endian.little);
    return Uint8List.fromList([
      ...header.buffer.asUint8List(),
      ...commands.toBytes(),
    ]);
  }

  const flutter = '@rpath/Flutter.framework/Flutter';
  const dartCode = '@rpath/App.framework/App';
  const uiKit = '/System/Library/Frameworks/UIKit.framework/UIKit';

  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('wordris_ipa'));
  tearDown(() => folder.deleteSync(recursive: true));

  /// Builds a package and has it checked.
  ProcessResult check({
    Map<String, Object>? info,
    String? bundledIdentity = identity,
    Map<String, bool>? executable,
    Set<String> frameworks = const {'Flutter', 'App'},
    String builtAs = productName,
    List<String> arguments = const [
      '--bundle-id',
      'com.diagrun.wordgame',
      '--build-number',
      '3',
      '--version',
      '1.0.0',
      '--product-name',
      productName,
    ],
    Map<String, String> environment = const {},
  }) {
    final app = 'Payload/$builtAs.app';
    final archive = Archive()
      ..addFile(
        ArchiveFile.string(
          '$app/Info.plist',
          '<?xml version="1.0" encoding="UTF-8"?>\n'
              '<plist version="1.0">${plist(info ?? goodInfo())}</plist>\n',
        ),
      )
      ..addFile(
        ArchiveFile.bytes(
          '$app/$builtAs',
          machO(executable ?? {flutter: true, dartCode: true, uiKit: true}),
        ),
      );
    for (final name in frameworks) {
      archive.addFile(
        ArchiveFile.bytes(
          '$app/Frameworks/$name.framework/$name',
          machO({uiKit: true}),
        ),
      );
    }
    if (bundledIdentity != null) {
      archive.addFile(
        ArchiveFile.string(
          '$app/Frameworks/App.framework/flutter_assets/ios/'
          'AdIdentity.xcconfig',
          bundledIdentity,
        ),
      );
    }
    final ipa = File('${folder.path}/wordris.ipa')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
    return Process.runSync(
      'python3',
      ['ios/ci_scripts/check_ipa.py', ipa.path, ...arguments],
      environment: {'PATH': Platform.environment['PATH']!, ...environment},
      includeParentEnvironment: false,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
  }

  void expectRefused(ProcessResult result, String because) {
    expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
    expect(result.stdout, contains('HATA'));
    expect(result.stdout, contains(because));
  }

  group('the check of the built package', () {
    test('passes a package that is whole, without printing identifiers', () {
      final result = check(environment: {'WORDRIS_ADMOB_APP_ID': '$appId\n'});

      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect(result.stdout, contains('Paket denetimi temiz.'));
      expect(
        result.stdout,
        contains(
          'Uygulama: Payload/Lettiko.app, çalıştırılabilir dosya: Lettiko.',
        ),
      );
      expect(result.stdout, isNot(contains('HATA')));
      expect(result.stdout, isNot(contains('UYARI')));
      expect('${result.stdout}${result.stderr}', isNot(contains('1234567890')));
    });

    test('warns about a build with Google\'s test identifiers', () {
      const testId = 'ca-app-pub-3940256099942544~1458002511';
      final result = check(
        info: goodInfo()..['GADApplicationIdentifier'] = testId,
        bundledIdentity: File('ios/AdIdentity.xcconfig').readAsStringSync(),
      );

      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect(result.stdout, contains('UYARI'));
    });

    test('refuses a package without a well-formed ad app identifier', () {
      for (final value in <String?>[
        null,
        '',
        r'$(WORDRIS_ADMOB_APP_ID)',
        'ca-app-pub-1234567890123456/1111111111',
        'ca-app-pub-123~1',
        ' $appId',
      ]) {
        final info = goodInfo()..remove('GADApplicationIdentifier');
        if (value != null) info['GADApplicationIdentifier'] = value;

        expectRefused(check(info: info), 'GADApplicationIdentifier');
      }
    });

    test('refuses a build setting that was left unresolved anywhere', () {
      final info = goodInfo()..['CFBundleDisplayName'] = r'$(NO_SUCH_SETTING)';

      expectRefused(check(info: info), 'Info.plist:CFBundleDisplayName');
    });

    test('refuses an identifier other than the one the build was given', () {
      expectRefused(
        check(
          environment: {
            'WORDRIS_ADMOB_APP_ID': 'ca-app-pub-1234567890123456~9999999999',
          },
        ),
        'WORDRIS_ADMOB_APP_ID',
      );
    });

    test('refuses ad units that are not those of the ad app', () {
      expectRefused(check(bundledIdentity: null), 'AdIdentity.xcconfig');
      expectRefused(
        check(
          bundledIdentity: identity.replaceFirst(
            appId,
            'ca-app-pub-1234567890123456~9999999999',
          ),
        ),
        'AdIdentity.xcconfig',
      );
      expectRefused(
        check(
          bundledIdentity: identity.replaceFirst(
            'ca-app-pub-1234567890123456/1111111111',
            'ca-app-pub-9999999999999999/1111111111',
          ),
        ),
        'WORDRIS_AD_REWARDED',
      );
      expectRefused(
        check(
          bundledIdentity: identity.replaceFirst(
            'ca-app-pub-1234567890123456/2222222222',
            'none',
          ),
        ),
        'WORDRIS_AD_INTERSTITIAL',
      );
    });

    test('refuses a package without what iOS asks for', () {
      for (final key in [
        'NSUserTrackingUsageDescription',
        'SKAdNetworkItems',
        'UILaunchStoryboardName',
        'UIApplicationSceneManifest',
      ]) {
        expectRefused(check(info: goodInfo()..remove(key)), key);
      }
    });

    test('refuses a package that is not the build that was asked for', () {
      expectRefused(
        check(info: goodInfo()..['CFBundleVersion'] = '2'),
        'derleme numarası',
      );
      expectRefused(
        check(info: goodInfo()..['CFBundleShortVersionString'] = '1.0.1'),
        'sürüm',
      );
      expectRefused(
        check(info: goodInfo()..['CFBundleIdentifier'] = 'com.example.app'),
        'bundle kimliği',
      );
    });

    test('refuses a package that still carries the name every Flutter '
        'project starts with', () {
      // Built without the product name of ios/AppIdentity.xcconfig.
      final template = check(
        info: goodInfo()..['CFBundleExecutable'] = 'Runner',
        builtAs: 'Runner',
      );
      expectRefused(template, "uygulama klasörünün adı 'Runner'");
      expectRefused(template, "(CFBundleExecutable) 'Runner'");
      expectRefused(template, "beklenen 'Lettiko'");

      // The folder alone, and the executable alone.
      expectRefused(
        check(builtAs: 'Runner'),
        "uygulama klasörünün adı 'Runner'",
      );
      final executable = check(
        info: goodInfo()..['CFBundleExecutable'] = 'Runner',
      );
      expectRefused(executable, "(CFBundleExecutable) 'Runner'");
      expect(executable.stdout, isNot(contains('uygulama klasörünün adı')));
    });

    test('asks for the name ios/AppIdentity.xcconfig gives', () {
      expect(
        File('ios/AppIdentity.xcconfig').readAsStringSync(),
        contains('WORDRIS_PRODUCT_NAME = $productName\n'),
      );
    });

    test('says what the package is called when no name is asked for', () {
      final result = check(
        info: goodInfo()..['CFBundleExecutable'] = 'Runner',
        builtAs: 'Runner',
        arguments: const [],
      );

      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect(
        result.stdout,
        contains(
          'Uygulama: Payload/Runner.app, çalıştırılabilir dosya: Runner.',
        ),
      );
    });

    test('refuses a system framework the oldest supported iOS lacks', () {
      final needsIt = {flutter: true, dartCode: true, marketplaceKit: true};

      expectRefused(check(executable: needsIt), 'MarketplaceKit');
      expectRefused(check(executable: needsIt), 'weak_framework');
    });

    test('passes that framework when it is asked for weakly, or when every '
        'supported iOS has it', () {
      final weakly = check(
        executable: {flutter: true, dartCode: true, marketplaceKit: false},
      );
      final everywhere = check(
        info: goodInfo()..['MinimumOSVersion'] = '17.4',
        executable: {flutter: true, dartCode: true, marketplaceKit: true},
      );

      expect(weakly.exitCode, 0, reason: '${weakly.stdout}');
      expect(everywhere.exitCode, 0, reason: '${everywhere.stdout}');
    });

    test('refuses a package that lacks a framework its code loads', () {
      expectRefused(
        check(
          executable: {
            flutter: true,
            dartCode: true,
            '@rpath/objective_c.framework/objective_c': true,
          },
        ),
        'objective_c',
      );
      expectRefused(check(frameworks: {'App'}), 'Flutter');
    });

    test('refuses what is not a package', () {
      final notOne = File('${folder.path}/not.ipa')..writeAsStringSync('no');
      final result = Process.runSync(
        'python3',
        ['ios/ci_scripts/check_ipa.py', notOne.path],
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );

      expect(result.exitCode, 1);
      expect(result.stdout, contains('HATA'));
    });
  });

  group('the cloud build', () {
    final workflow = File('codemagic.yaml').readAsStringSync();

    test('checks the package after building it, and takes a refused one out '
        'of the folder that is uploaded', () {
      const step = 'python3 ios/ci_scripts/check_ipa.py build/ios/ipa/*.ipa';

      expect(workflow, contains(step));
      expect(
        workflow.indexOf('flutter build ipa'),
        lessThan(workflow.indexOf(step)),
      );
      expect(workflow.indexOf(step), lessThan(workflow.indexOf('artifacts:')));
      expect(workflow, contains(r'--bundle-id "$BUNDLE_ID"'));
      expect(workflow, contains(r'--build-number "$IOS_BUILD_NUMBER"'));
      expect(workflow, contains(r'--product-name "$APP_PRODUCT_NAME"'));
      expect(workflow, contains('mv build/ios/ipa/*.ipa build/ios/refused/'));
      expect(workflow, contains('- build/ios/ipa/*.ipa'));
    });
  });

  group('the linker', () {
    test('is told to ask for MarketplaceKit weakly, in every build '
        'configuration', () {
      for (final config in ['Debug', 'Release']) {
        expect(
          File('ios/Flutter/$config.xcconfig').readAsStringSync(),
          contains('#include "../Linking.xcconfig"'),
        );
      }
      expect(
        File('ios/Linking.xcconfig').readAsStringSync(),
        contains(
          r'OTHER_LDFLAGS = $(inherited) -Wl,-weak_framework,MarketplaceKit',
        ),
      );
      // A setting of the target would take the place of the one above.
      expect(
        File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
        isNot(contains('OTHER_LDFLAGS')),
      );
    });
  });
}
