import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:wordris/app/services/links.dart';

/// Stands in for the device: records what it was asked to open.
class _FakeLauncher extends UrlLauncherPlatform {
  final opened = <(String, PreferredLaunchMode)>[];
  bool opens = true;
  bool broken = false;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    if (broken) throw PlatformException(code: 'no-browser');
    opened.add((url, options.mode));
    return opens;
  }
}

void main() {
  late _FakeLauncher device;

  setUp(() {
    device = _FakeLauncher();
    UrlLauncherPlatform.instance = device;
  });

  test('the privacy policy is a page of the published site', () {
    expect(
      privacyPolicyAddress.toString(),
      'https://yusufcanakier.github.io/wordris/privacy/',
    );
  });

  test('a link opens in the browser, not inside the game', () async {
    expect(await openInBrowser(privacyPolicyAddress), isTrue);

    expect(device.opened, [
      (
        'https://yusufcanakier.github.io/wordris/privacy/',
        PreferredLaunchMode.externalApplication,
      ),
    ]);
  });

  test('says so when the page could not be opened', () async {
    device.opens = false;
    expect(await openInBrowser(privacyPolicyAddress), isFalse);

    device.broken = true;
    expect(await openInBrowser(privacyPolicyAddress), isFalse);
  });
}
