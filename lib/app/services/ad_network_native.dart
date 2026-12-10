import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_ids.dart';
import 'ad_network.dart';

/// The iPhone shows Google's ads; an Android app, when there is one, is to
/// be set up and tried before it does. Tests have no network.
AdNetwork? createPlatformAdNetwork() =>
    Platform.isIOS ? GoogleAdNetwork() : null;

/// Google Mobile Ads (AdMob), its consent forms (UMP) and the iPhone's
/// tracking question (ATT).
class GoogleAdNetwork implements AdNetwork {
  /// The consent question goes over the network; a player who is offline
  /// is not kept waiting for it.
  static const _consentWait = Duration(seconds: 8);

  /// The phone only shows its question to an app that is in front and
  /// still: after the explanation before it has gone.
  static const _beforeAsking = Duration(milliseconds: 400);

  GoogleAdNetwork({Future<AdIds> Function()? readIds})
    : _readIds = readIds ?? _bundledIds;

  final Future<AdIds> Function() _readIds;
  late final Future<AdIds> _ids = _readIds();

  static Future<AdIds> _bundledIds() async {
    try {
      return AdIds.parse(await rootBundle.loadString(AdIds.asset));
    } on Object {
      return AdIds.none;
    }
  }

  /// The identifiers, once it is certain that Google's software may be
  /// called. It ends the app when it is started without a well-formed app
  /// identifier in `Info.plist`; a build that has none is refused by the
  /// cloud build, and should one get out all the same, every call into the
  /// software stops here and the game goes on without ads.
  Future<AdIds> _usableIds() async {
    final ids = await _ids;
    if (!ids.usable) throw const AdsUnavailable();
    return ids;
  }

  @override
  Future<void> refreshConsent() async {
    await _usableIds();
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      finish,
      (_) => finish(),
    );
    await done.future.timeout(_consentWait, onTimeout: () {});
  }

  @override
  Future<bool> consentFormDue() async {
    await _usableIds();
    return await ConsentInformation.instance.getConsentStatus() ==
        ConsentStatus.required;
  }

  @override
  Future<void> showConsentForm() async {
    await _usableIds();
    final done = Completer<void>();
    unawaited(
      ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!done.isCompleted) done.complete();
      }),
    );
    return done.future;
  }

  @override
  Future<bool> canRequestAds() async {
    await _usableIds();
    return ConsentInformation.instance.canRequestAds();
  }

  @override
  Future<bool> privacyOptionsDue() async {
    await _usableIds();
    return await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
  }

  @override
  Future<void> showPrivacyOptions() async {
    await _usableIds();
    final done = Completer<void>();
    unawaited(
      ConsentForm.showPrivacyOptionsForm((_) {
        if (!done.isCompleted) done.complete();
      }),
    );
    return done.future;
  }

  static TrackingChoice _choice(TrackingStatus status) => switch (status) {
    TrackingStatus.notDetermined => TrackingChoice.notAsked,
    TrackingStatus.authorized => TrackingChoice.allowed,
    TrackingStatus.denied ||
    TrackingStatus.restricted ||
    TrackingStatus.notSupported => TrackingChoice.refused,
  };

  @override
  Future<TrackingChoice> tracking() async =>
      _choice(await AppTrackingTransparency.trackingAuthorizationStatus);

  @override
  Future<TrackingChoice> askTracking() async {
    await Future<void>.delayed(_beforeAsking);
    return _choice(
      await AppTrackingTransparency.requestTrackingAuthorization(),
    );
  }

  @override
  Future<void> start() async {
    await _usableIds();
    await MobileAds.instance.initialize();
  }

  @override
  Future<void> setMuted(bool muted) async {
    await _usableIds();
    await MobileAds.instance.setAppMuted(muted);
  }

  @override
  Future<LoadedAd?> load(AdKind kind, {required bool personalised}) async {
    final unit = (await _usableIds()).of(kind);
    final request = AdRequest(nonPersonalizedAds: personalised ? null : true);
    final loaded = Completer<LoadedAd?>();
    switch (kind) {
      case AdKind.rewarded:
        await RewardedAd.load(
          adUnitId: unit,
          request: request,
          rewardedAdLoadCallback: RewardedAdLoadCallback(
            onAdLoaded: (ad) => loaded.complete(_GoogleRewardedAd(ad)),
            onAdFailedToLoad: (_) => loaded.complete(null),
          ),
        );
      case AdKind.interstitial:
        await InterstitialAd.load(
          adUnitId: unit,
          request: request,
          adLoadCallback: InterstitialAdLoadCallback(
            onAdLoaded: (ad) => loaded.complete(_GoogleInterstitialAd(ad)),
            onAdFailedToLoad: (_) => loaded.complete(null),
          ),
        );
    }
    return loaded.future;
  }
}

/// Thrown instead of calling Google's software in an app that was built
/// without a well-formed ad app identifier.
class AdsUnavailable implements Exception {
  const AdsUnavailable();

  @override
  String toString() =>
      'AdsUnavailable: the app has no well-formed ad app identifier';
}

/// Completes once with how a full-screen ad ended.
class _Ending {
  final _done = Completer<AdOutcome>();

  Future<AdOutcome> get outcome => _done.future;

  void call(AdOutcome outcome) {
    if (!_done.isCompleted) _done.complete(outcome);
  }
}

class _GoogleRewardedAd implements LoadedAd {
  _GoogleRewardedAd(this._ad);

  /// The reward is usually told before the ad closes, but not always.
  static const _rewardWait = Duration(milliseconds: 300);

  final RewardedAd _ad;

  @override
  Future<AdOutcome> show() {
    final ending = _Ending();
    var earned = false;
    _ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) async {
        if (!earned) await Future<void>.delayed(_rewardWait);
        ending(earned ? AdOutcome.rewarded : AdOutcome.closed);
      },
      onAdFailedToShowFullScreenContent: (_, _) => ending(AdOutcome.failed),
    );
    unawaited(
      _ad
          .show(onUserEarnedReward: (_, _) => earned = true)
          .catchError((Object _) => ending(AdOutcome.failed)),
    );
    return ending.outcome;
  }

  @override
  void dispose() => unawaited(_ad.dispose());
}

class _GoogleInterstitialAd implements LoadedAd {
  _GoogleInterstitialAd(this._ad);

  final InterstitialAd _ad;

  @override
  Future<AdOutcome> show() {
    final ending = _Ending();
    _ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) => ending(AdOutcome.closed),
      onAdFailedToShowFullScreenContent: (_, _) => ending(AdOutcome.failed),
    );
    unawaited(_ad.show().catchError((Object _) => ending(AdOutcome.failed)));
    return ending.outcome;
  }

  @override
  void dispose() => unawaited(_ad.dispose());
}
