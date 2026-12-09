import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../game/prototype_game.dart';
import '../services/app_services.dart';
import '../services/rewarded_ads.dart';
import '../theme.dart';
import 'play_widgets.dart';

/// What the Mixer button says about the next mix.
enum MixerLook {
  /// The free mix of this game is still there.
  free,

  /// The next mix is the reward of an ad, and one is ready.
  ad,

  /// The next mix needs an ad and none is loaded; a tap tries to load one.
  noAd,

  /// The day's rewarded ads have all been watched.
  doneToday,

  /// Nothing left in this game: every mix is used, or the next one needs
  /// an ad and ads are not on yet.
  spent;

  /// True when a tap on the button can lead to a mix.
  bool get offers => this == free || this == ad || this == noAd;
}

/// The Mixer on a play screen: what its button shows, and what a tap does,
/// including the ad that later mixes cost.
mixin MixerHost<T extends StatefulWidget> on State<T> {
  AppServices get mixerServices;

  PrototypeGame get mixerView;

  /// The mode, for the analytics: one of [EventMode].
  String get mixerMode;

  /// What else the analytics should know about a mix: the level.
  Map<String, Object?> get mixerDetails => const {};

  /// True while the screen has something on that a mix must wait for.
  bool get mixerBlocked => false;

  /// Called when the button has been tapped and a mix is being worked out.
  void onMixerPressed() {}

  /// Called when that tap led to nothing: no mix helps, or the ad was not
  /// watched to the end.
  void onMixerAbandoned() {}

  /// Called once a mix has been carried out.
  void onMixed() {}

  bool _mixerBusy = false;

  /// True while an ad for a mix is on screen.
  bool get mixerBusy => _mixerBusy;

  MixerLook get mixerLook {
    final progress = mixerServices.progress;
    switch (mixerView.session.mixCost) {
      case MixCost.free:
        return MixerLook.free;
      case MixCost.none:
        return MixerLook.spent;
      case MixCost.ad:
        // No ad placement shows before the ads are on.
        if (progress.completedLevels < GameConfig.adsAfterLevel) {
          return MixerLook.spent;
        }
        if (progress.rewardedAdsToday >= GameConfig.dailyRewardedAds) {
          return MixerLook.doneToday;
        }
        return mixerServices.ads.isReady ? MixerLook.ad : MixerLook.noAd;
    }
  }

  /// False while a tap would do nothing: nothing to mix, an animation is
  /// playing, the game is over.
  bool get mixerEnabled =>
      !_mixerBusy &&
      !mixerBlocked &&
      mixerLook.offers &&
      mixerView.session.canMix &&
      !mixerView.busy &&
      !mixerView.finished;

  /// Mixes the board, after an ad when this mix costs one. The mix is
  /// worked out first, so that an ad is never shown for nothing. Returns
  /// true when the board was mixed.
  Future<bool> useMixer() async {
    if (!mixerEnabled) return false;
    final look = mixerLook;
    final session = mixerView.session;
    onMixerPressed();
    final plan = session.planMix();
    final source = look == MixerLook.free ? 'free' : 'ad';
    void logMix(String result) => mixerServices.logEvent(
      'mixer_used',
      mode: mixerMode,
      language: session.language,
      parameters: {
        ...mixerDetails,
        'source': source,
        'result': result,
        'fill_pct': fillPercent(session.board),
        'moves': session.moves,
      },
    );
    if (plan == null) {
      logMix('no_effect');
      showNotice(context, 'Bu tahtada karıştırmak işe yaramıyor.');
      onMixerAbandoned();
      return false;
    }
    if (look != MixerLook.free) {
      setState(() => _mixerBusy = true);
      final result = await mixerServices.showRewardedAd(
        context,
        placement: 'mixer',
        mode: mixerMode,
        language: session.language,
      );
      if (!mounted) return false;
      setState(() => _mixerBusy = false);
      if (result != AdResult.rewarded) {
        if (result == AdResult.failed) showAdFailed(context);
        onMixerAbandoned();
        return false;
      }
    }
    if (!mixerView.mix(plan)) {
      onMixerAbandoned();
      return false;
    }
    logMix(plan.swap != null ? 'tray_swap' : 'ok');
    onMixed();
    if (mounted) setState(() {});
    return true;
  }
}

/// The Mixer button: a square that says what the next mix costs.
class MixerButton extends StatefulWidget {
  const MixerButton({
    super.key,
    required this.look,
    required this.enabled,
    required this.onPressed,
    this.width = 56,
    this.height = 56,
    this.beckon = false,
  });

  final MixerLook look;
  final bool enabled;
  final VoidCallback onPressed;
  final double width;
  final double height;

  /// Draws the eye to the button: a lesson is pointing at it.
  final bool beckon;

  @override
  State<MixerButton> createState() => _MixerButtonState();
}

class _MixerButtonState extends State<MixerButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.beckon) _pulse.repeat();
  }

  @override
  void didUpdateWidget(MixerButton old) {
    super.didUpdateWidget(old);
    if (widget.beckon == old.beckon) return;
    if (widget.beckon) {
      _pulse.repeat();
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  String get _label => switch (widget.look) {
    MixerLook.free || MixerLook.ad => 'Karıştır',
    MixerLook.noAd => 'reklam yok',
    MixerLook.doneToday => 'bugünlük bitti',
    MixerLook.spent => 'hak bitti',
  };

  String get _description => switch (widget.look) {
    MixerLook.free => 'Karıştır: 1 ücretsiz hak',
    MixerLook.ad => 'Karıştır: reklam izleyerek',
    MixerLook.noAd => 'Karıştır: reklam yok',
    MixerLook.doneToday => 'Karıştır: bugünlük bitti',
    MixerLook.spent => 'Karıştır: hak bitti',
  };

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final live = widget.enabled;
    final colour = live ? WordrisColors.accent : WordrisColors.textMuted;
    final button = Material(
      color: WordrisColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: live ? WordrisColors.accent : WordrisColors.slotHighlight,
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: live ? widget.onPressed : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shuffle_rounded, size: 24, color: colour),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _label,
                  key: const ValueKey('mixer-label'),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: live
                        ? WordrisColors.textPrimary
                        : WordrisColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final Widget? badge = switch (look) {
      MixerLook.free => const Text(
        '1',
        key: ValueKey('mixer-free'),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          height: 1,
          color: WordrisColors.tileText,
        ),
      ),
      MixerLook.ad => const Icon(
        Icons.smart_display_rounded,
        key: ValueKey('mixer-ad'),
        size: 13,
        color: WordrisColors.tileText,
      ),
      _ => null,
    };
    return Semantics(
      button: true,
      enabled: live,
      label: _description,
      excludeSemantics: true,
      child: Tooltip(
        message: _description,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              if (widget.beckon)
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) {
                    final t = _pulse.value;
                    final grow = 10 * math.sin(t * math.pi);
                    return Positioned(
                      left: -grow,
                      top: -grow,
                      right: -grow,
                      bottom: -grow,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          key: const ValueKey('mixer-beckon'),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14 + grow),
                            border: Border.all(
                              color: WordrisColors.accent.withValues(
                                alpha: 0.9 - 0.6 * t,
                              ),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              button,
              if (badge != null)
                Positioned(
                  right: -5,
                  top: -5,
                  child: IgnorePointer(
                    child: Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: live
                            ? WordrisColors.accent
                            : WordrisColors.textMuted,
                      ),
                      child: badge,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
