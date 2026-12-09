import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../game/prototype_game.dart';
import '../services/app_services.dart';
import '../services/rewarded_ads.dart';
import '../theme.dart';
import 'play_widgets.dart';

/// What a joker is called, as in "1 ipucu".
String jokerName(JokerKind kind) => switch (kind) {
  JokerKind.hint => 'ipucu',
  JokerKind.eraser => 'silgi',
  JokerKind.wild => 'joker harf',
};

String jokerTitle(JokerKind kind) => switch (kind) {
  JokerKind.hint => 'İpucu',
  JokerKind.eraser => 'Silgi',
  JokerKind.wild => 'Joker harf',
};

IconData jokerIcon(JokerKind kind) => switch (kind) {
  JokerKind.hint => Icons.lightbulb_rounded,
  JokerKind.eraser => Icons.backspace_rounded,
  JokerKind.wild => Icons.star_rounded,
};

/// How an earned joker reads on a card, e.g. "Seri ödülü: 1 silgi".
String grantText(JokerGrant grant) {
  final source = switch (grant.source) {
    JokerSource.lesson => 'Hediye',
    JokerSource.bonus => 'Bonus ödülü',
    JokerSource.threeStars => '3 yıldız ödülü',
    JokerSource.streak => 'Seri ödülü',
    JokerSource.longWord => 'Uzun kelime ödülü',
    JokerSource.dailyGift => 'Günlük hediye',
    JokerSource.ad => 'Reklam ödülü',
  };
  final given = grant.given;
  if (given == null) {
    return '$source: stok dolu, ${jokerName(grant.earned)} eklenemedi';
  }
  if (given != grant.earned) {
    return '$source: 1 ${jokerName(given)} '
        '(${jokerName(grant.earned)} stoğu dolu)';
  }
  return '$source: 1 ${jokerName(given)}';
}

/// What a joker's button says about the next use.
enum JokerLook {
  /// There is one in stock.
  stock,

  /// None in stock; an ad is ready that pays for one.
  ad,

  /// None in stock, and no ad is loaded; a tap tries to load one.
  noAd,

  /// None in stock and none to be had now.
  none,
}

/// Records an earned joker for the analytics and says so when it was lost
/// to a full stock.
void reportJokerGrants(
  BuildContext context,
  AppServices services,
  Iterable<JokerGrant> grants,
) {
  for (final grant in grants) {
    logJokerEarned(services, grant);
    if (grant.lost && context.mounted) {
      showNotice(context, 'Joker stoğu dolu: kazanılan joker eklenemedi.');
    }
  }
}

/// The event codes of [JokerSource].
const _sourceCodes = {
  JokerSource.lesson: 'tutorial',
  JokerSource.bonus: 'bonus',
  JokerSource.threeStars: 'three_star',
  JokerSource.streak: 'streak',
  JokerSource.longWord: 'long_word',
  JokerSource.dailyGift: 'daily',
  JokerSource.ad: 'ad',
};

/// The event code of a joker kind: `wild`, `eraser` or `hint`.
String jokerCode(JokerKind kind) => kind.name;

void logJokerEarned(AppServices services, JokerGrant grant) =>
    services.analytics.log('joker_earned', {
      'type': jokerCode(grant.earned),
      'source': _sourceCodes[grant.source],
      'overflow': grant.given != grant.earned,
    });

/// True when an ad may pay for a [kind] joker now: its stock is empty, the
/// ads are on, and the day's limits leave room.
bool adCanPayForJoker(AppServices services, JokerKind kind) =>
    services.progress.adsAllowed &&
    services.jokers.adCanPayFor(kind, services.today);

/// Shows an ad for a [kind] joker and, when it was watched to the end, puts
/// the joker in stock. Returns the grant, or null.
Future<JokerGrant?> watchAdForJoker(
  BuildContext context,
  AppServices services,
  JokerKind kind, {
  required String mode,
  required Language language,
}) async {
  if (!adCanPayForJoker(services, kind)) return null;
  final result = await services.showRewardedAd(
    context,
    placement: 'joker',
    mode: mode,
    language: language,
  );
  if (!context.mounted) return null;
  if (result == AdResult.failed) showAdFailed(context);
  if (result != AdResult.rewarded) return null;
  final grant = services.jokers.adWatchedFor(kind, services.today);
  if (grant != null) reportJokerGrants(context, services, [grant]);
  return grant;
}

/// The jokers on a play screen: what their buttons show and what a tap
/// does, including the ad that pays for a joker that has run out.
mixin JokerHost<T extends StatefulWidget> on State<T> {
  AppServices get jokerServices;

  PrototypeGame get jokerView;

  /// The mode, for the analytics: one of [EventMode].
  String get jokerMode;

  /// What else the analytics should know, e.g. the level.
  Map<String, Object?> get jokerDetails => const {};

  /// True while the screen has something on that the jokers must wait for.
  bool get jokerBlocked => false;

  /// Shows a hint; false when there is no word to show.
  bool useHint();

  /// Brings the wild letter into play, or takes back the one on offer.
  bool toggleWild();

  /// True while a wild letter is in the tray, not yet dropped.
  bool get wildOnOffer => false;

  /// Called when the drawer with the jokers opens or closes.
  void onJokersOpened({required bool open}) {}

  /// Called when a hint was asked for and no word can be made.
  void onHintFoundNothing() {}

  /// Called once a joker has done its work.
  void onJokerUsed(JokerKind kind) {}

  bool _jokersOpen = false;
  bool _jokerBusy = false;

  /// True while the drawer with the three jokers is open.
  bool get jokersOpen => _jokersOpen;

  /// True while an ad for a joker is on screen.
  bool get jokerBusy => _jokerBusy;

  JokerInventory get _stock => jokerServices.jokers;

  /// Jokers that may still be used in this game.
  int get jokerUsesLeft =>
      GameConfig.jokersPerGame - jokerView.session.jokersUsed;

  /// Ties a newly started game to the stock.
  void attachJokers() {
    _jokersOpen = false;
    jokerView
      ..onJokerUsed = _jokerUsed
      ..onEraseRefused = () {
        if (!mounted) return;
        showNotice(
          context,
          'Silgi yalnızca sütunun en üstündeki harfi siler; taşı, buzu '
          've kilidi silemez.',
        );
      };
  }

  void _jokerUsed(JokerKind kind) {
    _stock.spend(kind);
    final session = jokerView.session;
    jokerServices.logEvent(
      'joker_used',
      mode: jokerMode,
      language: session.language,
      parameters: {
        ...jokerDetails,
        'type': jokerCode(kind),
        'moves': session.moves,
        'fill_pct': fillPercent(session.board),
      },
    );
    onJokerUsed(kind);
    if (mounted) setState(() {});
  }

  /// False while the drawer cannot be opened: the game is over or
  /// something else is on.
  bool get jokersEnabled =>
      !_jokerBusy &&
      !jokerBlocked &&
      !jokerView.finished &&
      !jokerView.session.isOver &&
      jokerView.session.allowsJokers;

  JokerLook jokerLook(JokerKind kind) {
    if (_stock.stock(kind) > 0) return JokerLook.stock;
    if (!adCanPayForJoker(jokerServices, kind)) return JokerLook.none;
    return jokerServices.ads.isReady ? JokerLook.ad : JokerLook.noAd;
  }

  /// True while the [kind] button shows that its joker is being used: the
  /// wild letter is on offer, the eraser waits for a letter.
  bool jokerActive(JokerKind kind) => switch (kind) {
    JokerKind.wild => wildOnOffer,
    JokerKind.eraser => jokerView.erasing,
    JokerKind.hint => false,
  };

  bool jokerEnabled(JokerKind kind) {
    if (!jokersEnabled || jokerView.busy) return false;
    if (jokerActive(kind)) return true;
    final session = jokerView.session;
    return jokerLook(kind) != JokerLook.none &&
        (kind == JokerKind.wild ? session.canUseWild : session.canUseJoker) &&
        !jokerView.erasing;
  }

  void toggleJokers() {
    if (!_jokersOpen && !jokersEnabled) return;
    _setJokersOpen(!_jokersOpen);
  }

  void closeJokers() => _setJokersOpen(false);

  void _setJokersOpen(bool open) {
    if (_jokersOpen == open) return;
    setState(() => _jokersOpen = open);
    onJokersOpened(open: open);
  }

  /// A tap on the [kind] button: uses the joker, takes it back, or shows
  /// the ad that pays for one.
  Future<void> pressJoker(JokerKind kind) async {
    if (!jokerEnabled(kind)) return;
    if (jokerActive(kind)) {
      if (kind == JokerKind.wild) {
        toggleWild();
      } else {
        jokerView.stopErasing();
      }
      closeJokers();
      return;
    }
    if (jokerLook(kind) != JokerLook.stock) {
      setState(() => _jokerBusy = true);
      final grant = await watchAdForJoker(
        context,
        jokerServices,
        kind,
        mode: jokerMode,
        language: jokerView.session.language,
      );
      if (!mounted) return;
      setState(() => _jokerBusy = false);
      if (grant != null && !grant.lost) {
        showNotice(context, '1 ${jokerName(kind)} eklendi.');
      }
      return;
    }
    switch (kind) {
      case JokerKind.hint:
        if (!useHint()) {
          showNotice(context, 'Şu an kurulabilecek kelime yok.');
          onHintFoundNothing();
        }
      case JokerKind.wild:
        toggleWild();
      case JokerKind.eraser:
        jokerView.startErasing();
    }
    closeJokers();
    if (mounted) setState(() {});
  }

  /// The button that opens the drawer.
  Widget jokerToggle({double size = 56, bool beckon = false}) => JokerButton(
    key: const ValueKey('joker-toggle'),
    icon: _jokersOpen ? Icons.close_rounded : Icons.auto_awesome_rounded,
    label: _jokersOpen
        ? 'Kapat'
        : jokerUsesLeft <= 0
        ? 'hak bitti'
        : 'Joker',
    description: _jokersOpen
        ? 'Jokerleri kapat'
        : 'Jokerler: bu oyunda $jokerUsesLeft hak',
    badge: _jokersOpen || jokerUsesLeft <= 0 ? null : '$jokerUsesLeft',
    enabled: _jokersOpen || (jokersEnabled && jokerUsesLeft > 0),
    beckon: beckon && !_jokersOpen,
    onPressed: toggleJokers,
    width: size,
    height: size,
  );

  /// The button of one joker, for the open drawer.
  Widget jokerButton(
    JokerKind kind, {
    double size = 56,
    double? width,
    bool beckon = false,
  }) {
    final look = jokerLook(kind);
    final active = jokerActive(kind);
    final count = _stock.stock(kind);
    return JokerButton(
      key: ValueKey('joker-${kind.name}'),
      icon: jokerIcon(kind),
      label: active
          ? (kind == JokerKind.wild ? 'Geri al' : 'Vazgeç')
          : switch (look) {
              JokerLook.stock || JokerLook.none => jokerTitle(kind),
              JokerLook.ad => 'reklamla',
              JokerLook.noAd => 'reklam yok',
            },
      description: switch (look) {
        JokerLook.stock => '${jokerTitle(kind)}: $count adet',
        JokerLook.ad => '${jokerTitle(kind)}: reklam izleyerek',
        JokerLook.noAd => '${jokerTitle(kind)}: reklam yok',
        JokerLook.none => '${jokerTitle(kind)}: yok',
      },
      badge: look == JokerLook.ad || look == JokerLook.noAd ? null : '$count',
      badgeIcon: look == JokerLook.ad ? Icons.smart_display_rounded : null,
      enabled: jokerEnabled(kind),
      active: active,
      beckon: beckon,
      onPressed: () => pressJoker(kind),
      width: width ?? size,
      height: size,
    );
  }

  /// How far above its buttons the open drawer reaches.
  static const drawerHeadroom = 26.0;

  /// The open drawer: how many jokers may still be used in this game, and
  /// under that the three jokers side by side.
  Widget jokerDrawer({double size = 56, JokerKind? beckon}) => Material(
    key: const ValueKey('joker-drawer'),
    color: WordrisColors.background,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: drawerHeadroom,
            child: Center(
              child: Text(
                jokerUsesLeft > 0
                    ? 'bu oyunda kalan hak: $jokerUsesLeft'
                    : 'bu oyunda joker hakkı bitti',
                key: const ValueKey('joker-uses'),
                style: stripStyle.copyWith(fontSize: 11),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final kind in JokerKind.values) ...[
                if (kind != JokerKind.values.first) const SizedBox(width: 8),
                jokerButton(kind, size: size, beckon: beckon == kind),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

/// A square button for a joker or for the drawer that holds them: an icon,
/// a word under it, and in the corner how many there are.
class JokerButton extends StatefulWidget {
  const JokerButton({
    super.key,
    required this.icon,
    required this.label,
    required this.description,
    required this.enabled,
    required this.onPressed,
    this.badge,
    this.badgeIcon,
    this.active = false,
    this.beckon = false,
    this.width = 56,
    this.height = 56,
  });

  final IconData icon;
  final String label;

  /// What the button is, for the tooltip and for screen readers.
  final String description;
  final bool enabled;
  final VoidCallback onPressed;

  /// The number in the corner, or an icon there instead.
  final String? badge;
  final IconData? badgeIcon;

  /// True while the joker is in use: the button is filled in.
  final bool active;

  /// Draws the eye to the button: a lesson is pointing at it.
  final bool beckon;
  final double width;
  final double height;

  @override
  State<JokerButton> createState() => _JokerButtonState();
}

class _JokerButtonState extends State<JokerButton>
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
  void didUpdateWidget(JokerButton old) {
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

  @override
  Widget build(BuildContext context) {
    final live = widget.enabled;
    final active = widget.active;
    final tint = WordrisColors.wild;
    final colour = active
        ? WordrisColors.tileText
        : live
        ? tint
        : WordrisColors.textMuted;
    final button = Material(
      color: active ? tint : WordrisColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: live ? tint : WordrisColors.slotHighlight,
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
              Icon(widget.icon, size: 22, color: colour),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: active
                        ? WordrisColors.tileText
                        : live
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
    final badge = widget.badge;
    final badgeIcon = widget.badgeIcon;
    return Semantics(
      button: true,
      enabled: live,
      label: widget.description,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.description,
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
                          key: const ValueKey('joker-beckon'),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14 + grow),
                            border: Border.all(
                              color: tint.withValues(alpha: 0.9 - 0.6 * t),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              button,
              if (badge != null || badgeIcon != null)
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
                        color: live ? tint : WordrisColors.textMuted,
                      ),
                      child: badgeIcon != null
                          ? Icon(
                              badgeIcon,
                              size: 13,
                              color: WordrisColors.tileText,
                            )
                          : Text(
                              badge!,
                              key: const ValueKey('joker-count'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                height: 1,
                                color: WordrisColors.tileText,
                              ),
                            ),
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

/// The jokers the player owns, as a line of small counts.
class JokerStockRow extends StatelessWidget {
  const JokerStockRow({super.key, required this.jokers});

  final JokerInventory jokers;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final kind in JokerKind.values) ...[
        if (kind != JokerKind.values.first) const SizedBox(width: 12),
        Icon(jokerIcon(kind), size: 16, color: WordrisColors.wild),
        const SizedBox(width: 4),
        Text(
          '${jokerTitle(kind)} ${jokers.stock(kind)}',
          key: ValueKey('stock-${kind.name}'),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: WordrisColors.textPrimary,
          ),
        ),
      ],
    ],
  );
}

/// How far the three counters that earn jokers have got.
class JokerCounters extends StatelessWidget {
  const JokerCounters({super.key, required this.jokers});

  final JokerInventory jokers;

  @override
  Widget build(BuildContext context) => Text(
    '3 yıldız ${jokers.threeStarCount}/${GameConfig.threeStarsPerJoker} · '
    'Seri ${jokers.streakCount}/${GameConfig.streakPerJoker} · '
    'Uzun kelime ${jokers.longWordCount}/${GameConfig.longWordsPerJoker}',
    key: const ValueKey('joker-counters'),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(fontSize: 12, color: WordrisColors.textMuted),
  );
}

/// The jokers in stock before a level starts; one that has run out can be
/// had for an ad here.
class JokerShelf extends StatefulWidget {
  const JokerShelf({super.key, required this.services, required this.language});

  final AppServices services;
  final Language language;

  @override
  State<JokerShelf> createState() => _JokerShelfState();
}

class _JokerShelfState extends State<JokerShelf> {
  bool _busy = false;

  Future<void> _watch(JokerKind kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    await watchAdForJoker(
      context,
      widget.services,
      kind,
      mode: EventMode.map,
      language: widget.language,
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    return Row(
      key: const ValueKey('joker-shelf'),
      children: [
        for (final kind in JokerKind.values) ...[
          if (kind != JokerKind.values.first) const SizedBox(width: 8),
          Expanded(
            child: _ShelfSlot(
              kind: kind,
              stock: services.jokers.stock(kind),
              onAd: !_busy && adCanPayForJoker(services, kind)
                  ? () => _watch(kind)
                  : null,
            ),
          ),
        ],
      ],
    );
  }
}

class _ShelfSlot extends StatelessWidget {
  const _ShelfSlot({
    required this.kind,
    required this.stock,
    required this.onAd,
  });

  final JokerKind kind;
  final int stock;

  /// Shows the ad that pays for one, or null when there is none to offer.
  final VoidCallback? onAd;

  @override
  Widget build(BuildContext context) {
    final offersAd = stock == 0 && onAd != null;
    final body = Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: WordrisColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: offersAd
            ? Border.all(color: WordrisColors.wildEdge, width: 1.5)
            : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            offersAd ? Icons.smart_display_rounded : jokerIcon(kind),
            size: 18,
            color: WordrisColors.wild,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  jokerTitle(kind),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: WordrisColors.textPrimary,
                  ),
                ),
                Text(
                  offersAd ? 'reklamla +1' : '$stock adet',
                  key: ValueKey('shelf-${kind.name}'),
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 11,
                    color: WordrisColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!offersAd) return body;
    return Semantics(
      button: true,
      label: '${jokerTitle(kind)}: reklamla 1 tane al',
      child: GestureDetector(
        key: ValueKey('shelf-ad-${kind.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onAd,
        child: body,
      ),
    );
  }
}
