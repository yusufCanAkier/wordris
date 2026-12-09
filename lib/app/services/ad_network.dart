import 'ad_network_native.dart'
    if (dart.library.js_interop) 'ad_network_web.dart';

/// The ad network of the platform the app runs on: Google's on the iPhone,
/// none in the browser, whose ads are trial cards.
AdNetwork? createAdNetwork() => createPlatformAdNetwork();

/// The kinds of full-screen ad the game shows.
enum AdKind {
  /// One the player chose to watch, for a reward.
  rewarded,

  /// One that comes between two games.
  interstitial,
}

/// How a full-screen ad ended.
enum AdOutcome {
  /// Closed after the reward was earned.
  rewarded,

  /// Closed without a reward: before the end, or it was not a rewarded ad.
  closed,

  /// It could not be put on screen.
  failed,
}

/// What the player answered when the phone asked whether this app may
/// track them across other companies' apps and sites.
enum TrackingChoice {
  /// The phone has not asked yet.
  notAsked,
  allowed,

  /// Refused, or the phone is set up never to ask.
  refused,
}

/// An ad that is loaded and can be shown once.
abstract class LoadedAd {
  /// Puts the ad on screen; completes when it is gone again.
  Future<AdOutcome> show();

  void dispose();
}

/// The ad company's software, as far as the game uses it. Everything here
/// may throw; `NetworkAds` catches it.
abstract class AdNetwork {
  /// Asks the network what this player has to be asked about their data.
  /// Completes normally when that could not be found out; what was known
  /// from the last run then stands.
  Future<void> refreshConsent();

  /// True where the law wants an answer from the player that has not been
  /// given yet.
  Future<bool> consentFormDue();

  /// Shows the network's consent form; completes when it is closed.
  Future<void> showConsentForm();

  /// False while ads must not be asked for: an answer is due and missing.
  Future<bool> canRequestAds();

  /// True where the player must be able to change their answer later.
  Future<bool> privacyOptionsDue();

  /// Shows the form for changing the answer; completes when it is closed.
  Future<void> showPrivacyOptions();

  Future<TrackingChoice> tracking();

  /// Has the phone ask its tracking question, and completes with the
  /// answer.
  Future<TrackingChoice> askTracking();

  /// Gets the network going. To be called once, before the first [load].
  Future<void> start();

  /// Whether the ads are to play without sound.
  Future<void> setMuted(bool muted);

  /// Loads an ad; null when there was none to be had. Without
  /// [personalised] the ad is not chosen by what is known of the player.
  Future<LoadedAd?> load(AdKind kind, {required bool personalised});
}
