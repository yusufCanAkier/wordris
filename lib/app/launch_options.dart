import 'package:wordris_core/wordris_core.dart';

import 'game_mode.dart';

/// Options read from the page address, so a link can open a given mode,
/// language and letter sequence directly:
/// `?mod=ana|sonsuz|bonus&dil=tr|en&tohum=123&ogretici=0|1`.
class LaunchOptions {
  const LaunchOptions({this.mode, this.language, this.seed, this.tutorial});

  factory LaunchOptions.fromUri(Uri uri) {
    final parameters = uri.queryParameters;
    return LaunchOptions(
      mode: GameMode.byCode(parameters['mod']),
      language: Language.byCode(parameters['dil'] ?? ''),
      seed: int.tryParse(parameters['tohum'] ?? ''),
      tutorial: switch (parameters['ogretici']) {
        '1' => true,
        '0' => false,
        _ => null,
      },
    );
  }

  final GameMode? mode;
  final Language? language;
  final int? seed;

  /// Forces the tutorial on or off; null leaves it to whether the player
  /// has seen it.
  final bool? tutorial;
}
