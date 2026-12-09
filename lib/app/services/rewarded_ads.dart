import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Ads the player chooses to watch for a reward.
abstract class RewardedAds {
  /// Shows an ad for [placement]; true when it was watched to the end and
  /// the reward is due.
  Future<bool> show(BuildContext context, {required String placement});
}

/// Stands in for the ad network until there is one: a card that says it is
/// a trial ad, stays for [duration] and then always rewards. With [fails]
/// it behaves like an ad that could not be loaded.
class FakeRewardedAds implements RewardedAds {
  FakeRewardedAds({
    this.fails = false,
    this.duration = const Duration(seconds: 2),
  });

  final bool fails;
  final Duration duration;

  @override
  Future<bool> show(BuildContext context, {required String placement}) async {
    final watched = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FakeAd(duration: duration, fails: fails),
    );
    return watched ?? false;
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
  late final Timer _timer = Timer(widget.duration, () {
    if (mounted) Navigator.of(context).pop(!widget.fails);
  });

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
    return PopScope(
      canPop: false,
      child: Dialog(
        key: const ValueKey('fake-ad'),
        backgroundColor: WordrisColors.panel,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Reklam (deneme)',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: WordrisColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Burada gerçek bir reklam oynayacak. Şimdilik birkaç saniye '
                'bekle; ödülün kendiliğinden gelir.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: WordrisColors.textMuted,
                ),
              ),
              const SizedBox(height: 18),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: widget.duration,
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
