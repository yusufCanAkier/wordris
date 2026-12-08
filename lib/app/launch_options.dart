import 'package:wordris_core/wordris_core.dart';

import 'mechanic.dart';

/// Options read from the page address, so a link can open a given mechanic,
/// language and letter sequence directly:
/// `?mod=sira|gercek|dokun&dil=tr|en&tohum=123`.
class LaunchOptions {
  const LaunchOptions({this.mechanic, this.language, this.seed});

  factory LaunchOptions.fromUri(Uri uri) {
    final parameters = uri.queryParameters;
    return LaunchOptions(
      mechanic: Mechanic.byCode(parameters['mod']),
      language: Language.byCode(parameters['dil'] ?? ''),
      seed: int.tryParse(parameters['tohum'] ?? ''),
    );
  }

  final Mechanic? mechanic;
  final Language? language;
  final int? seed;
}
