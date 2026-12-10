import 'ad_network.dart';

/// The ad app identifier the app was built with, and the ad units it asks
/// for ads from.
///
/// They are set in `ios/AdIdentity.xcconfig`, the one file that holds every
/// ad identifier of the app. The file is bundled with the app and read
/// from there, so the values in it are the ones in use.
class AdIds {
  const AdIds({
    required this.appId,
    required this.rewarded,
    required this.interstitial,
  });

  /// Reads the identifiers out of the text of `ios/AdIdentity.xcconfig`. A
  /// unit that is missing or does not look like one is replaced by Google's
  /// test unit: a trial ad instead of none. An app identifier that is
  /// missing or malformed stays missing: see [usable].
  factory AdIds.parse(String xcconfig) {
    String? value(String name, RegExp shape) {
      final values = RegExp(
        '^[ \\t]*$name[ \\t]*=[ \\t]*(\\S*)',
        multiLine: true,
      ).allMatches(xcconfig).map((match) => match.group(1)!).toList();
      // Defined twice, Xcode takes the last and nobody can tell which was
      // meant.
      if (values.length != 1) return null;
      return shape.hasMatch(values.single) ? values.single : null;
    }

    return AdIds(
      appId: value('WORDRIS_ADMOB_APP_ID', _app),
      rewarded: value('WORDRIS_AD_REWARDED', _unit) ?? test.rewarded,
      interstitial:
          value('WORDRIS_AD_INTERSTITIAL', _unit) ?? test.interstitial,
    );
  }

  /// Where the bundled copy of the file is.
  static const asset = 'ios/AdIdentity.xcconfig';

  /// Google's ad units for trying ads on iOS. They always have an ad, pay
  /// nothing, and may be tapped freely.
  static const test = AdIds(
    appId: 'ca-app-pub-3940256099942544~1458002511',
    rewarded: 'ca-app-pub-3940256099942544/1712485313',
    interstitial: 'ca-app-pub-3940256099942544/4411468910',
  );

  /// What stands in when the file cannot be read at all: no app identifier,
  /// so no ads.
  static const none = AdIds(
    appId: null,
    rewarded: 'ca-app-pub-3940256099942544/1712485313',
    interstitial: 'ca-app-pub-3940256099942544/4411468910',
  );

  static final _app = RegExp(r'^ca-app-pub-\d{16}~\d{10}$');
  static final _unit = RegExp(r'^ca-app-pub-\d{16}/\d{10}$');

  /// The ad app identifier the app was built with (`GADApplicationIdentifier`
  /// in `Info.plist` comes from the same line of the same file); null when
  /// the file has none that is well formed.
  final String? appId;

  /// Whether the ad company's software may be called at all. It ends the
  /// app, rather than report an error, when it is started in an app whose
  /// `Info.plist` has no well-formed app identifier; so without one it is
  /// left alone and the game goes on without ads.
  bool get usable => appId != null;

  final String rewarded;
  final String interstitial;

  String of(AdKind kind) => switch (kind) {
    AdKind.rewarded => rewarded,
    AdKind.interstitial => interstitial,
  };
}
