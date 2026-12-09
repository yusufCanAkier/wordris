import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// What became of an ad that was due between two games.
enum InterstitialResult {
  /// An ad was on screen and has been closed.
  shown,

  /// None was loaded. The game goes on without one: nobody waits for an ad
  /// they did not ask for.
  notReady,

  /// There are no such ads here.
  off,
}

/// Ads that come between two games. When one is due is not decided here:
/// see `InterstitialPacer`.
abstract class InterstitialAds {
  /// Shows an ad if one is loaded, and completes once it is closed.
  Future<InterstitialResult> showIfReady(BuildContext context);
}

/// No ads between games: the browser.
class NoInterstitialAds implements InterstitialAds {
  const NoInterstitialAds();

  @override
  Future<InterstitialResult> showIfReady(BuildContext context) async =>
      InterstitialResult.off;
}

/// A card that says where an ad would be, for trying the places and the
/// pace of these ads in the browser.
class FakeInterstitialAds implements InterstitialAds {
  const FakeInterstitialAds();

  @override
  Future<InterstitialResult> showIfReady(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const ValueKey('fake-interstitial'),
          backgroundColor: WordrisColors.panel,
          title: const Text('Reklam (deneme)'),
          content: const Text(
            'Uygulamada burada, iki oyun arasında, tam ekran bir reklam '
            'çıkar. Kapatınca oyun kaldığı yerden sürer.',
          ),
          actions: [
            TextButton(
              key: const ValueKey('close-interstitial'),
              style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Reklamı kapat'),
            ),
          ],
        ),
      ),
    );
    return InterstitialResult.shown;
  }
}
