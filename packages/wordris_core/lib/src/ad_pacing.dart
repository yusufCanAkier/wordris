import 'config.dart';

/// Decides when an ad may come between two games.
///
/// Such an ad never comes in the first levels, never right after the app
/// was opened, and never soon after another ad: one the player chose to
/// watch for a reward counts as an ad too.
class InterstitialPacer {
  InterstitialPacer({
    required DateTime Function() clock,
    this.firstAfter = GameConfig.interstitialFirstAfter,
    this.gap = GameConfig.interstitialGap,
  }) : _clock = clock,
       _openedAt = clock();

  /// How long the app must have been open before the first ad.
  final Duration firstAfter;

  /// The least time between two ads.
  final Duration gap;

  final DateTime Function() _clock;
  DateTime _openedAt;
  DateTime? _lastAd;

  /// True when an ad may be shown now to a player who has completed
  /// [completedLevels] levels.
  bool allows({required int completedLevels}) {
    if (completedLevels < GameConfig.adsAfterLevel) return false;
    final now = _clock();
    // A clock that was set back must not hold the ads off for longer than
    // the waits it interrupts.
    if (now.isBefore(_openedAt)) _openedAt = now;
    if (_lastAd case final last? when now.isBefore(last)) _lastAd = now;
    if (now.difference(_openedAt) < firstAfter) {
      return false;
    }
    final last = _lastAd;
    return last == null || now.difference(last) >= gap;
  }

  /// To be called when an ad was shown, of either kind.
  void adShown() => _lastAd = _clock();
}
