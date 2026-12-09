import 'ad_network.dart';

/// The ad units the app asks for ads from.
///
/// They are set in `ios/AdIdentity.xcconfig`, the one file that holds every
/// ad identifier of the app. The file is bundled with the app and read
/// from there, so the values in it are the ones in use.
class AdIds {
  const AdIds({required this.rewarded, required this.interstitial});

  /// Reads the units out of the text of `ios/AdIdentity.xcconfig`. A unit
  /// that is missing or does not look like one is replaced by Google's
  /// test unit: a trial ad instead of none.
  factory AdIds.parse(String xcconfig) {
    String? unit(String name) {
      final value = RegExp(
        '^\\s*$name\\s*=\\s*(\\S+)',
        multiLine: true,
      ).firstMatch(xcconfig)?.group(1);
      return value != null && _unit.hasMatch(value) ? value : null;
    }

    return AdIds(
      rewarded: unit('WORDRIS_AD_REWARDED') ?? test.rewarded,
      interstitial: unit('WORDRIS_AD_INTERSTITIAL') ?? test.interstitial,
    );
  }

  /// Where the bundled copy of the file is.
  static const asset = 'ios/AdIdentity.xcconfig';

  /// Google's ad units for trying ads on iOS. They always have an ad, pay
  /// nothing, and may be tapped freely.
  static const test = AdIds(
    rewarded: 'ca-app-pub-3940256099942544/1712485313',
    interstitial: 'ca-app-pub-3940256099942544/4411468910',
  );

  static final _unit = RegExp(r'^ca-app-pub-\d{16}/\d{10}$');

  final String rewarded;
  final String interstitial;

  String of(AdKind kind) => switch (kind) {
    AdKind.rewarded => rewarded,
    AdKind.interstitial => interstitial,
  };
}
