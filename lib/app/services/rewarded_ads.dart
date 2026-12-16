import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../kit/kit.dart';
import '../theme.dart';

/// How showing a rewarded ad ended.
enum AdResult {
  /// Watched to the end: the reward is due.
  rewarded,

  /// Closed before the end: no reward, and nothing is used up.
  dismissed,

  /// No ad could be loaded.
  failed,
}

/// Ads the player chooses to watch for a reward.
abstract class RewardedAds {
  /// False while no ad is loaded. [show] may still be called: it tries to
  /// load one first.
  bool get isReady;

  /// Tells when [isReady] has changed.
  Listenable get readiness;

  /// Shows an ad for [placement] and tells how that ended.
  Future<AdResult> show(BuildContext context, {required String placement});
}

/// Stands in for the ad network until there is one: a card that says it is
/// a trial ad, stays for [duration] and then rewards; it can be closed
/// before that. With [fails] it behaves like an ad that could not be
/// loaded.
class FakeRewardedAds implements RewardedAds {
  FakeRewardedAds({
    this.fails = false,
    this.duration = const Duration(seconds: 2),
  });

  final bool fails;
  final Duration duration;

  @override
  bool get isReady => !fails;

  @override
  final Listenable readiness = Listenable.merge(const []);

  @override
  Future<AdResult> show(
    BuildContext context, {
    required String placement,
  }) async {
    final result = await showGameCard<AdResult>(
      context,
      dismissible: false,
      builder: (_) => _FakeAd(duration: duration, fails: fails),
    );
    return result ?? AdResult.dismissed;
  }
}

class _FakeAd extends StatefulWidget {
  const _FakeAd({required this.duration, required this.fails});

  final Duration duration;
  final bool fails;

  @override
  State<_FakeAd> createState() => _FakeAdState();
}

class _FakeAdState extends State<_FakeAd> {
  late final Timer _timer = Timer(
    widget.duration,
    () => _close(widget.fails ? AdResult.failed : AdResult.rewarded),
  );
  bool _closed = false;

  // Once only: the card is still there for a moment after it was closed,
  // and a second pop would take the game's screen with it.
  void _close(AdResult result) {
    if (_closed || !mounted) return;
    _closed = true;
    _timer.cancel();
    Navigator.of(context).pop(result);
  }

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DialogCard(
      key: const ValueKey('fake-ad'),
      centered: true,
      title: widget.fails ? 'Reklam yükleniyor…' : 'Reklam (deneme)',
      body: widget.fails
          ? 'Deneme: bu reklam yüklenemeyecek.'
          : 'Burada gerçek bir reklam oynayacak. Şimdilik birkaç saniye '
                'bekle; ödülün kendiliğinden gelir. Erken kapatırsan ödül '
                'verilmez.',
      content: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: widget.duration,
        builder: (_, value, _) =>
            ProgressBar(value: value, color: WordrisColors.disc),
      ),
      actions: [
        if (!widget.fails)
          LinkButton(
            key: const ValueKey('close-ad'),
            label: 'Reklamı kapat',
            minWidth: 96,
            onPressed: () => _close(AdResult.dismissed),
          ),
      ],
    );
  }
}
