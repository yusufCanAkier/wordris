import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../app_name.dart';
import '../build_info.dart';
import '../game_mode.dart';
import '../launch_options.dart';
import '../services/app_services.dart';
import '../services/links.dart';
import '../theme.dart';
import 'bonus_screen.dart';
import 'duel_screen.dart';
import 'endless_screen.dart';
import 'joker_bar.dart';
import 'level_screen.dart';
import 'licenses_screen.dart';
import 'map_screen.dart';
import 'play_widgets.dart';
import 'stats_screen.dart';

/// Start screen: the duel first, the next level under it, the map (and the
/// endless mode, in a build that has it) beneath them, and the few
/// settings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.services,
    this.launchOptions = const LaunchOptions(),
  });

  final AppServices services;
  final LaunchOptions launchOptions;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// What is being opened; the matching button shows a spinner meanwhile.
enum _Opening { duel, level, map, endless, other }

class _HomeScreenState extends State<HomeScreen> {
  late Language _language =
      widget.launchOptions.language ??
      Language.byCode(_services.feedback.settings.gameLanguage ?? '') ??
      Language.turkish;
  _Opening? _opening;

  /// The day's gift, when this visit was the one that brought it.
  DailyGift? _gift;

  AppServices get _services => widget.services;
  MemoryProgressStore get _progress => _services.progress;

  @override
  void initState() {
    super.initState();
    _services.feedback.settings.addListener(_onSettingsChanged);
    _services.adConsent.changes.addListener(_onSettingsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _settleAds());
    final options = widget.launchOptions;
    final completed = options.completed;
    if (completed != null) {
      // A link has no results to show, so the levels get sample stars.
      const sample = [3, 2, 3, 3, 1, 2];
      for (var id = 1; id <= completed; id++) {
        _progress.completeLevel(
          id,
          stars: sample[id % sample.length],
          moves: 0,
          score: 0,
        );
      }
    }
    final level = options.level;
    if (level != null) _progress.unlockThrough(level);
    final jokers = options.jokers;
    if (jokers != null) _services.jokers.fill(jokers);
    _gift = _services.jokers.claimDailyGift(_services.today);
    final gift = _gift;
    if (gift != null) {
      _services.analytics.log('daily_gift', {
        'cycle_day': gift.cycleDay,
        'streak': _services.stats.streakOn(_services.today),
      });
      for (final grant in gift.grants) {
        logJokerEarned(_services, grant);
      }
    }
    if (level == null && options.mode == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (level != null) {
        _openLevel(level);
        return;
      }
      switch (options.mode!) {
        case GameMode.main:
          _openLevel(_progress.nextLevel);
        case GameMode.endless:
          if (_services.endlessEnabled) {
            _openEndless(seed: options.seed, fromLink: true);
          }
        case GameMode.bonus:
          _open(
            _Opening.other,
            () => openBonus(context, _services, _language, options.bonus ?? 1),
          );
        case GameMode.map:
          _openMap();
        case GameMode.duel:
          _openDuel(
            rival: options.rival,
            twoPlayers: options.twoPlayers,
            seed: options.seed,
          );
      }
    });
  }

  @override
  void dispose() {
    _services.feedback.settings.removeListener(_onSettingsChanged);
    _services.adConsent.changes.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() => setState(() {});

  /// The start screen is a quiet place to ask what ads have to ask first.
  /// It is asked only while this screen is the one in front.
  Future<void> _settleAds() async {
    final consent = _services.adConsent;
    await consent.prepare();
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    await consent.settle(context);
  }

  void _chooseLanguage(Language language) {
    if (language == _language) return;
    _services.analytics.log('lang_changed', {
      'from': _language.code,
      'to': language.code,
    });
    _services.feedback.settings.gameLanguage = language.code;
    setState(() => _language = language);
  }

  Future<void> _confirmReset() async {
    final reset = await showGameDialog<bool>(
      context,
      key: const ValueKey('confirm-reset'),
      title: 'İlerleme sıfırlansın mı?',
      body:
          'Bölümler, yıldızlar, en iyi puanlar, jokerler ve istatistikler '
          'silinir; oyun 1. bölümden başlar. Ses, titreşim ve dil ayarları '
          'kalır. Bu geri alınamaz.',
      actions: (context) => [
        LinkButton(
          key: const ValueKey('confirm-reset-no'),
          label: 'Vazgeç',
          onPressed: () => Navigator.of(context).pop(false),
        ),
        PillButton(
          key: const ValueKey('confirm-reset-yes'),
          label: 'Sıfırla',
          tone: PillTone.danger,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
    if (reset != true || !mounted) return;
    _services.resetProgress();
    setState(() => _gift = null);
    showNotice(context, 'İlerleme sıfırlandı.');
  }

  /// Runs [open] with the buttons locked; the screen is rebuilt when the
  /// player comes back, since progress may have changed.
  Future<T?> _open<T>(_Opening what, Future<T?> Function() open) async {
    if (_opening != null) return null;
    setState(() => _opening = what);
    try {
      return await open();
    } finally {
      if (mounted) {
        setState(() => _opening = null);
        unawaited(_settleAds());
      }
    }
  }

  Future<void> _openLevel(int id) async {
    final exit = await _open(
      _Opening.level,
      () => openLevel(context, _services, _language, id),
    );
    if (exit == LevelExit.map && mounted) await _openMap();
  }

  Future<void> _openMap() =>
      _open(_Opening.map, () => openMap(context, _services, _language));

  Future<void> _openDuel({int? rival, bool twoPlayers = false, int? seed}) =>
      _open(
        _Opening.duel,
        () => openDuelLobby(
          context,
          _services,
          _language,
          rival: rival,
          twoPlayers: twoPlayers,
          seed: seed,
        ),
      );

  /// The policy opens in the browser; where that fails the address is
  /// shown, so it can still be read and typed.
  Future<void> _openPrivacyPolicy() async {
    if (await _services.openLink(privacyPolicyAddress) || !mounted) return;
    showNotice(
      context,
      'Sayfa açılamadı. Adres: $privacyPolicyAddress',
      duration: const Duration(seconds: 10),
    );
  }

  /// The endless mode opens once level 10 is done; a link gets in anyway.
  Future<void> _openEndless({int? seed, bool fromLink = false}) async {
    if (!fromLink && !_progress.endlessUnlocked) {
      showNotice(
        context,
        'Sonsuz mod, ${GameConfig.endlessUnlockLevel}. bölümü '
        'bitirince açılır.',
      );
      return;
    }
    await _open(
      _Opening.endless,
      () => openEndless(context, _services, _language, seed: seed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feedback = _services.feedback;
    final settings = feedback.settings;
    final canVibrate = feedback.haptics.isAvailable;
    final next = _progress.nextLevel;
    final endlessOpen = _progress.endlessUnlocked;
    return Scaffold(
      body: Listener(
        onPointerDown: (_) => feedback.userActed(),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Wordmark(),
                    const SizedBox(height: 6),
                    const Text(
                      'Kelimeyi rakibinden önce kur',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: WordrisColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _PlayButton(
                      id: 'play-duel',
                      icon: Glyph.bolt,
                      title: 'Kapışma',
                      detail: _progress.duelWins == 0
                          ? 'Aynı tahtada rakibine karşı'
                          : 'Sıradaki rakip: '
                                '${rivalNumbered(_progress.openRival).name}',
                      detailKey: 'play-duel-detail',
                      loading: _opening == _Opening.duel,
                      onTap: _openDuel,
                    ),
                    const SizedBox(height: 12),
                    _PlayButton(
                      id: 'play-main',
                      icon: Glyph.play,
                      title: 'Bölümler',
                      detail: next == 1 ? 'Bölüm 1' : 'Devam: Bölüm $next',
                      detailKey: 'play-level',
                      leading: false,
                      loading: _opening == _Opening.level,
                      onTap: () => _openLevel(next),
                    ),
                    const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _SideEntry(
                              key: const ValueKey('open-map'),
                              icon: Glyph.map,
                              title: 'Harita',
                              summary: next == 1
                                  ? 'Bölümler ve bonuslar'
                                  : '${_progress.completedLevels} bölüm · '
                                        '${_progress.totalStars} yıldız',
                              loading: _opening == _Opening.map,
                              onTap: _openMap,
                            ),
                          ),
                          if (_services.endlessEnabled) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: _SideEntry(
                                key: const ValueKey('play-endless'),
                                icon: endlessOpen ? Glyph.endless : Glyph.lock,
                                title: 'Sonsuz mod',
                                summary: endlessOpen
                                    ? 'Harfler kendiliğinden gelir, hız artar'
                                    : '${GameConfig.endlessUnlockLevel}. '
                                          'bölümü bitirince açılır',
                                dimmed: !endlessOpen,
                                loading: _opening == _Opening.endless,
                                onTap: _openEndless,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_gift case final gift?) ...[
                      const SizedBox(height: 12),
                      _GiftNote(gift: gift),
                    ],
                    const SizedBox(height: 20),
                    const _SectionLabel('KELİME DİLİ'),
                    const SizedBox(height: 8),
                    ChoicePills<Language>(
                      key: const ValueKey('language-choice'),
                      choices: {
                        for (final language in Language.all)
                          language: language.name,
                      },
                      selected: _language,
                      onSelected: _chooseLanguage,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _Toggle(
                            key: const ValueKey('toggle-sound'),
                            icon: settings.soundOn
                                ? Glyph.soundOn
                                : Glyph.soundOff,
                            label: 'Ses',
                            value: settings.soundOn,
                            onChanged: (value) => settings.soundOn = value,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _Toggle(
                            key: const ValueKey('toggle-haptics'),
                            icon: Glyph.vibration,
                            label: 'Titreşim',
                            value: canVibrate && settings.hapticsOn,
                            onChanged: canVibrate
                                ? (value) => settings.hapticsOn = value
                                : null,
                          ),
                        ),
                      ],
                    ),
                    if (!canVibrate) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Bu tarayıcı titreşimi desteklemiyor.',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 12,
                          color: WordrisColors.inkMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        LinkButton(
                          key: const ValueKey('open-stats'),
                          label: 'İstatistikler',
                          glyph: Glyph.stats,
                          onPressed: () async {
                            await openStats(context, _services);
                            if (mounted) setState(() {});
                          },
                        ),
                        LinkButton(
                          key: const ValueKey('how-to-play'),
                          label: 'Nasıl oynanır?',
                          glyph: Glyph.help,
                          onPressed: () => _openLevel(1),
                        ),
                      ],
                    ),
                    Align(
                      child: LinkButton(
                        key: const ValueKey('reset-progress'),
                        label: 'İlerlemeyi sıfırla',
                        glyph: Glyph.restart,
                        color: WordrisColors.inkMuted,
                        onPressed: _confirmReset,
                      ),
                    ),
                    if (_services.adConsent.hasPrivacyOptions)
                      Align(
                        child: LinkButton(
                          key: const ValueKey('privacy-options'),
                          label: 'Reklam gizlilik seçenekleri',
                          glyph: Glyph.shield,
                          color: WordrisColors.inkMuted,
                          onPressed: _services.adConsent.showPrivacyOptions,
                        ),
                      ),
                    const Text(
                      kIsWeb
                          ? 'İlerleme yalnızca bu cihazda, bu tarayıcıda '
                                'saklanır. Tarayıcı verileri silinirse ya da '
                                'uygulama kaldırılırsa kayıt da gider.'
                          : 'İlerleme yalnızca bu cihazda saklanır. Uygulama '
                                'kaldırılırsa kayıt da gider.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: WordrisColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.spaceEvenly,
                      children: [
                        LinkButton(
                          key: const ValueKey('privacy-policy'),
                          label: 'Gizlilik politikası',
                          onPressed: _openPrivacyPolicy,
                        ),
                        LinkButton(
                          key: const ValueKey('open-licenses'),
                          label: 'Sözlük ve lisanslar',
                          onPressed: () => openLicenses(context),
                        ),
                      ],
                    ),
                    const Text(
                      'Sürüm: $buildLabel',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: WordrisColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Says what the day's gift was.
class _GiftNote extends StatelessWidget {
  const _GiftNote({required this.gift});

  final DailyGift gift;

  @override
  Widget build(BuildContext context) {
    final given = [
      for (final grant in gift.grants)
        if (grant.given case final kind?) '1 ${jokerName(kind)}',
    ];
    return Container(
      key: const ValueKey('daily-gift'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: WordrisColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: WordrisColors.cardEdge, width: 1.5),
      ),
      child: Row(
        children: [
          const GameIcon(Glyph.gift, size: 20, color: WordrisColors.coral),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              given.isEmpty
                  ? 'Günlük hediye · ${gift.cycleDay}. gün: joker stoğu dolu'
                  : 'Günlük hediye · ${gift.cycleDay}. gün: '
                        '${given.join(' ve ')}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: WordrisColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The name of the game under two discs of the board, one in each of its
/// two colours.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  static Widget _disc(Color face, Color rim) => Container(
    width: 38,
    height: 42,
    alignment: Alignment.topCenter,
    decoration: BoxDecoration(
      color: rim,
      borderRadius: BorderRadius.circular(21),
      border: Border.all(
        color: WordrisColors.ground,
        width: 3,
        strokeAlign: BorderSide.strokeAlignOutside,
      ),
    ),
    child: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: face, shape: BoxShape.circle),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 66,
          height: 42,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                child: _disc(WordrisColors.disc, WordrisColors.discEdge),
              ),
              Positioned(
                right: 0,
                child: _disc(WordrisColors.coral, WordrisColors.coralEdge),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          appName,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: WordrisColors.disc,
            height: 1,
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: WordrisColors.inkMuted,
      ),
    );
  }
}

/// One of the two big ways in. The [leading] one is the largest thing on
/// the screen and is drawn like a disc of the board, a round shape on a
/// darker rim; the other stands under it as a white card.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.id,
    required this.icon,
    required this.title,
    required this.detail,
    required this.detailKey,
    required this.loading,
    required this.onTap,
    this.leading = true,
  });

  final String id;
  final Glyph icon;
  final String title;

  /// What it opens: which level, which rival.
  final String detail;
  final String detailKey;
  final bool loading;
  final bool leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = leading ? WordrisColors.onDisc : WordrisColors.ink;
    final onBadge = leading ? WordrisColors.onDisc : WordrisColors.disc;
    final badge = leading ? 56.0 : 44.0;
    return Pill(
      key: ValueKey(id),
      onPressed: onTap,
      tone: leading ? PillTone.primary : PillTone.plain,
      height: leading ? 90 : 68,
      rim: leading ? 6 : 4,
      padding: 20,
      expand: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: badge,
            height: badge,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: leading ? WordrisColors.coral : WordrisColors.wellLit,
              shape: BoxShape.circle,
            ),
            child: loading
                ? Spinner(size: badge * 0.56, color: onBadge)
                : GameIcon(icon, size: badge * 0.62, color: onBadge),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(fontSize: leading ? 30 : 22, height: 1.1),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    detail,
                    key: ValueKey(detailKey),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: leading ? 14 : 13,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: leading ? ink : WordrisColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A smaller entry: the map, the endless mode.
class _SideEntry extends StatelessWidget {
  const _SideEntry({
    super.key,
    required this.icon,
    required this.title,
    required this.summary,
    required this.loading,
    required this.onTap,
    this.dimmed = false,
  });

  final Glyph icon;
  final String title;
  final String summary;
  final bool loading;

  /// Drawn muted: the entry is still locked.
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      builder: (context, pressed) => DecoratedBox(
        decoration: cardDecoration(
          radius: 24,
          color: pressed ? WordrisColors.well : WordrisColors.card,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (loading)
                    const Spinner(size: 22)
                  else
                    GameIcon(
                      icon,
                      size: 22,
                      color: dimmed
                          ? WordrisColors.inkMuted
                          : WordrisColors.coral,
                    ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: dimmed
                              ? WordrisColors.inkMuted
                              : WordrisColors.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                summary,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.25,
                  color: WordrisColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A labelled on/off switch as one large touch target. Disabled when
/// [onChanged] is null.
class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Glyph icon;
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final color = !enabled
        ? WordrisColors.inkMuted.withValues(alpha: 0.5)
        : (value ? WordrisColors.ink : WordrisColors.inkMuted);
    return Semantics(
      toggled: value,
      button: true,
      enabled: enabled,
      label: label,
      child: Pressable(
        onTap: enabled ? () => onChanged!(!value) : null,
        fade: false,
        builder: (context, pressed) => DecoratedBox(
          decoration: ShapeDecoration(
            color: pressed ? WordrisColors.well : WordrisColors.card,
            shape: const StadiumBorder(
              side: BorderSide(color: WordrisColors.cardEdge, width: 1.5),
            ),
          ),
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  GameIcon(icon, size: 20, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                  Text(
                    value ? 'Açık' : 'Kapalı',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: value && enabled
                          ? WordrisColors.matchedEdge
                          : color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
