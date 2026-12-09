import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../feedback/haptics.dart';
import '../feedback/sound.dart';
import '../game/prototype_game.dart';
import '../game/realtime_view.dart';
import '../score_display.dart';
import '../services/app_services.dart';
import '../services/rewarded_ads.dart';
import '../theme.dart';
import 'joker_bar.dart';
import 'mixer_button.dart';
import 'play_widgets.dart';

/// Loads the word list and opens the endless mode.
Future<void> openEndless(
  BuildContext context,
  AppServices services,
  Language language, {
  int? seed,
}) async {
  final dictionary = await services.dictionaries.load(language);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EndlessScreen(
        services: services,
        language: language,
        dictionary: dictionary,
        seed: seed,
      ),
    ),
  );
}

/// The endless mode: letters fall, the fall speeds up stage by stage, and
/// the best score is the thing to beat.
class EndlessScreen extends StatefulWidget {
  const EndlessScreen({
    super.key,
    required this.services,
    required this.language,
    required this.dictionary,
    this.seed,
    this.game,
  });

  final AppServices services;
  final Language language;
  final Dictionary dictionary;

  /// Fixes the letter sequence of the first game; later games are random.
  final int? seed;

  /// The first game to play instead of a newly dealt one; for tests.
  @visibleForTesting
  final RealtimeGame? game;

  @override
  State<EndlessScreen> createState() => EndlessScreenState();
}

class EndlessScreenState extends State<EndlessScreen>
    with MixerHost<EndlessScreen>, JokerHost<EndlessScreen> {
  static const _introSteps = [
    'Harf yukarıdan düşer. Bir sütuna dokun ya da parmağını kaydır: harf o '
        'sütuna geçer.',
    'Parmağını kaldırınca harf hemen yerine oturur. Alttaki orta düğme de '
        'aynı işi yapar.',
    'Sağ üstte sıradaki iki harf görünür. Kelimeni onlara göre kur.',
  ];

  late RealtimeView view;

  /// The best score before this game; the line to beat.
  int _bestBefore = 0;
  bool _recordCelebrated = false;
  bool _booked = false;
  bool _longWordBooked = false;
  bool _watchingAd = false;
  bool _endLogged = false;

  /// True once this game set a new best score.
  bool _newBest = false;

  /// When the game started, for the analytics.
  DateTime _startedAt = DateTime.now();

  /// Step of the first-visit walk-through on screen, or null.
  int? _introStep;

  /// Seconds left before a continued game resumes, or null.
  int? _countdown;
  Timer? _countdownTimer;

  AppServices get _services => widget.services;
  RealtimeGame get game => view.game;

  @override
  AppServices get mixerServices => _services;

  @override
  PrototypeGame get mixerView => view;

  @override
  String get mixerMode => EventMode.endless;

  @override
  bool get mixerBlocked =>
      _watchingAd ||
      jokerBusy ||
      jokersOpen ||
      view.erasing ||
      _introStep != null ||
      _countdown != null;

  @override
  AppServices get jokerServices => _services;

  @override
  PrototypeGame get jokerView => view;

  @override
  String get jokerMode => EventMode.endless;

  @override
  bool get jokerBlocked =>
      _watchingAd ||
      mixerBusy ||
      view.mixing ||
      _introStep != null ||
      _countdown != null;

  @override
  bool useHint() => view.showHint();

  @override
  bool toggleWild() => view.turnWild();

  // The falling letter waits while the jokers are being looked at; the
  // eraser keeps it waiting until a letter has been chosen.
  @override
  void onJokersOpened({required bool open}) =>
      view.onHold = open || view.erasing;

  @override
  void onHintFoundNothing() {
    _mixerBeckonTimer?.cancel();
    setState(() => _mixerBeckons = true);
    _mixerBeckonTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _mixerBeckons = false);
    });
  }

  /// True for a moment after a hint found no word: the Mixer is the way
  /// out, so its button draws the eye.
  bool _mixerBeckons = false;
  Timer? _mixerBeckonTimer;

  /// The joker this game earned, for the card at its end.
  JokerGrant? _earned;

  @override
  void onMixed() => _mixerBeckons = false;

  // The falling letter waits from the tap on; after a mix the view lets
  // it go again by itself.
  @override
  void onMixerPressed() => view.onHold = true;

  @override
  void onMixerAbandoned() => view.onHold = false;

  @override
  void initState() {
    super.initState();
    _start(widget.seed, widget.game);
    if (!_services.endlessIntroSeen) {
      _introStep = 0;
      view.onHold = true;
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _mixerBeckonTimer?.cancel();
    view.revision.removeListener(_onGameChanged);
    _leaveGame();
    super.dispose();
  }

  void _start(int? seed, [RealtimeGame? game]) {
    view = RealtimeView(
      game ??
          RealtimeGame(
            language: widget.language,
            dictionary: widget.dictionary,
            seed: seed ?? math.Random().nextInt(0x7FFFFFFF),
          ),
      feedback: _services.feedback,
    )..revision.addListener(_onGameChanged);
    attachJokers();
    _earned = null;
    _longWordBooked = false;
    _mixerBeckons = false;
    _bestBefore =
        _services.progress.endlessBest(widget.language.code)?.score ?? 0;
    _recordCelebrated = false;
    _booked = false;
    _endLogged = false;
    _newBest = false;
    _startedAt = _services.clock();
    _log('endless_start');
  }

  void _log(String event, [Map<String, Object?> parameters = const {}]) =>
      _services.logEvent(
        event,
        mode: EventMode.endless,
        language: widget.language,
        parameters: parameters,
      );

  /// Logs the end of the game once: when it is over and no "continue" is
  /// left, or when the player leaves a game that is over.
  void _logEnd() {
    if (_endLogged || !game.isOver) return;
    _endLogged = true;
    _log('endless_end', {
      'score': game.score,
      'stage': game.stage,
      'words': game.words.length,
      'duration_s': _services.clock().difference(_startedAt).inSeconds,
      'continued': game.continued,
      'best': _newBest,
    });
  }

  void _leaveGame() {
    _services.bookPlay(game, widget.language);
    _logEnd();
  }

  void _restart() {
    _countdownTimer?.cancel();
    view.revision.removeListener(_onGameChanged);
    _leaveGame();
    setState(() {
      _countdown = null;
      _start(null);
    });
  }

  /// Leaves the card of a finished game by one of its buttons: what comes
  /// between two games comes now. False when the screen has gone
  /// meanwhile.
  Future<bool> _leaveGameOver(String placement) async {
    if (_watchingAd) return false;
    setState(() => _watchingAd = true);
    await _services.betweenGames(
      context,
      placement: placement,
      mode: EventMode.endless,
      language: widget.language,
    );
    if (!mounted) return false;
    setState(() => _watchingAd = false);
    return true;
  }

  Future<void> _playAgain() async {
    if (await _leaveGameOver('endless_again')) _restart();
  }

  Future<void> _toHome() async {
    if (!await _leaveGameOver('endless_home') || !mounted) return;
    await Navigator.of(context).maybePop();
  }

  bool get _beatsRecord => _bestBefore > 0 && view.displayedScore > _bestBefore;

  void _onGameChanged() {
    if (_beatsRecord && !_recordCelebrated) {
      _recordCelebrated = true;
      _services.feedback
        ..play(SoundKind.streak, step: 2)
        ..buzz(HapticStrength.heavy);
    }
    if (view.finished && !_booked) {
      _booked = true;
      final best = _services.progress.recordEndless(
        widget.language.code,
        EndlessRecord(
          score: game.score,
          stage: game.stage,
          words: game.words.length,
        ),
      );
      _newBest = _newBest || best;
      _services.bookPlay(game, widget.language, finished: true);
      if (_canContinue) {
        _log('continue_offer', {'ad_ready': _services.ads.isReady});
      } else {
        _logEnd();
      }
      // One long word a game counts towards a wild letter.
      if (!_longWordBooked && game.earnedLongWord) {
        _longWordBooked = true;
        _earned = _services.jokers.longWordMade();
        reportJokerGrants(context, _services, [?_earned]);
      }
    }
  }

  void _nextIntroStep({bool skip = false}) {
    final step = _introStep;
    if (step == null) return;
    setState(() {
      if (skip || step + 1 >= _introSteps.length) {
        _introStep = null;
        _services.endlessIntroSeen = true;
        view.onHold = false;
      } else {
        _introStep = step + 1;
      }
    });
  }

  bool get _canContinue => game.canContinue && _services.progress.adsAllowed;

  /// One "continue" per game, for an ad; the game resumes after a count
  /// from three.
  Future<void> _continue() async {
    if (_watchingAd || !_canContinue) return;
    setState(() => _watchingAd = true);
    final result = await _services.showRewardedAd(
      context,
      placement: 'continue',
      mode: EventMode.endless,
      language: widget.language,
    );
    if (!mounted) return;
    setState(() => _watchingAd = false);
    if (result == AdResult.failed) showAdFailed(context);
    if (result != AdResult.rewarded) return;
    if (!view.continueAfterLoss()) return;
    _log('continue_used', {'free': false});
    _booked = false;
    setState(() => _countdown = GameConfig.endlessResumeCountdown);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() {
        final left = _countdown! - 1;
        if (left <= 0) {
          timer.cancel();
          _countdown = null;
          view.onHold = false;
        } else {
          _countdown = left;
        }
      });
    });
  }

  KeyEventResult _onKey(KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      view.steer(-1);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      view.steer(1);
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) view.dropNow();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final introStep = _introStep;
    final countdown = _countdown;
    return PlayFrame(
      game: view,
      feedback: _services.feedback,
      refresh: _services.ads.readiness,
      onKey: _onKey,
      header: (context) => Row(
        children: [
          const BackToPrevious(tooltip: 'Ana ekrana dön'),
          Expanded(
            flex: 4,
            child: Stat(
              key: const ValueKey('score'),
              label: 'PUAN',
              value: '${shownPoints(view.displayedScore)}',
              large: true,
            ),
          ),
          Expanded(
            flex: 3,
            child: Stat(
              key: const ValueKey('stage'),
              label: 'KADEME',
              value: '${game.stage}',
            ),
          ),
          Expanded(
            flex: 4,
            child: Stat(
              key: const ValueKey('words-to-next-stage'),
              label: 'SONRAKİ KADEME',
              value: '${game.wordsToNextStage} kelime',
            ),
          ),
          IconButton(
            key: const ValueKey('show-rules'),
            tooltip: 'Kurallar',
            onPressed: () => showRulesSheet(
              context,
              game: view,
              title: 'Sonsuz mod · kurallar',
              lines: [
                'Harfler yukarıdan düşer. Bir sütuna dokun: harf oraya düşer.',
                'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur.',
                'En az ${game.rules.minWordLength} harfli bir kelime oluşunca '
                    'kendiliğinden patlar.',
                'Her ${game.rules.wordsPerLevel} kelimede kademe artar: '
                    'harfler hızlanır, kelimeler daha çok puan getirir.',
                'Yığın tepeye yaklaşınca düşüş biraz yavaşlar.',
                'Harfin çıktığı sütun tepeye kadar dolarsa oyun biter.',
                'Karıştır düğmesi yığındaki harflerin yerini değiştirir. '
                    'Her oyunda bir kez ücretsizdir.',
                'Jokerler: ipucu düşen harf için bir sütun gösterir, silgi '
                    'bir harfi siler, joker harf düşen harfi her harfin '
                    'yerine geçen bir harfe çevirir. Bir oyunda en çok '
                    '${GameConfig.jokersPerGame} joker kullanılır.',
              ],
            ),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          IconButton(
            tooltip: 'Yeniden başlat',
            onPressed: _restart,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      strips: (context) => [
        RulesStrip(
          minWordLength: game.rules.minWordLength,
          // Nothing to beat on the first game: the strip stays short enough
          // to read at full size.
          trailing: _beatsRecord || _bestBefore > 0
              ? Text(
                  _beatsRecord
                      ? 'Yeni rekor!'
                      : 'en iyi: ${shownPoints(_bestBefore)}',
                  key: const ValueKey('best-score'),
                  style: stripStyle.copyWith(
                    color: _beatsRecord ? WordrisColors.matched : null,
                  ),
                )
              : null,
        ),
      ],
      overlays: (context) => [
        if (jokersOpen)
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('joker-scrim'),
              behavior: HitTestBehavior.opaque,
              onTap: closeJokers,
            ),
          ),
        if (view.erasing)
          NoteCard(
            key: const ValueKey('eraser-pick'),
            text: 'Silmek istediğin en üstteki harfe dokun.',
            actions: [
              TextButton(
                key: const ValueKey('eraser-cancel'),
                style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
                onPressed: view.stopErasing,
                child: const Text('Vazgeç'),
              ),
            ],
          )
        else if (introStep != null)
          NoteCard(
            key: const ValueKey('endless-intro'),
            text: _introSteps[introStep],
            progress: '${introStep + 1} / ${_introSteps.length}',
            actions: [
              TextButton(
                key: const ValueKey('intro-skip'),
                style: TextButton.styleFrom(minimumSize: const Size(56, 48)),
                onPressed: () => _nextIntroStep(skip: true),
                child: const Text('Geç'),
              ),
              const SizedBox(width: 4),
              FilledButton(
                key: const ValueKey('intro-continue'),
                style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                onPressed: _nextIntroStep,
                child: Text(
                  introStep + 1 == _introSteps.length ? 'Başla' : 'Devam',
                ),
              ),
            ],
          )
        else
          FirstMoveHint(
            text:
                'Bir sütuna dokun: harf oraya düşer. '
                'Parmağını kaydırarak yer seç, bırakınca düşer.',
            visible: !view.hasInteracted && countdown == null,
            height: 0.6,
          ),
        if (countdown != null)
          IgnorePointer(
            child: Center(
              child: Text(
                '$countdown',
                key: const ValueKey('resume-countdown'),
                style: const TextStyle(
                  fontSize: 96,
                  fontWeight: FontWeight.w700,
                  color: WordrisColors.accent,
                ),
              ),
            ),
          ),
        if (view.finished)
          ResultCard(
            key: const ValueKey('game-over'),
            children: [
              const ResultTitle('Oyun bitti'),
              Text(
                '${shownPoints(game.score)}',
                key: const ValueKey('final-score'),
                style: const TextStyle(
                  fontSize: 50,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: WordrisColors.accent,
                ),
              ),
              if (game.score > _bestBefore && game.score > 0)
                const ResultNote('Yeni rekor!', color: WordrisColors.matched)
              else if (_bestBefore > 0)
                ResultNote('En iyi: ${shownPoints(_bestBefore)}'),
              ResultNote(
                [
                  '${game.words.length} kelime',
                  'kademe ${game.stage}',
                  if (game.longestWord case final longest?) 'en uzun: $longest',
                  if (game.bestChain > 1) 'en iyi zincir: x${game.bestChain}',
                ].join(' · '),
              ),
              if (_earned case final grant?)
                UnlockNote(
                  key: const ValueKey('joker-earned'),
                  icon: grant.given == null
                      ? Icons.inventory_2_rounded
                      : jokerIcon(grant.given!),
                  text: grantText(grant),
                ),
              if (_canContinue)
                CardButton(
                  key: const ValueKey('continue-endless'),
                  label: 'Devam et',
                  detail: 'reklam izle · üstten yer açılır',
                  onPressed: _watchingAd ? null : _continue,
                ),
              CardButton(
                key: const ValueKey('play-again'),
                label: 'Tekrar oyna',
                primary: !_canContinue,
                onPressed: _watchingAd ? null : _playAgain,
              ),
              CardLink(
                label: 'Ana ekrana dön',
                onPressed: _watchingAd ? null : _toHome,
              ),
            ],
          ),
      ],
      controls: (context) => jokersOpen
          ? Row(
              children: [
                jokerToggle(size: 52),
                for (final kind in JokerKind.values) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => jokerButton(
                        kind,
                        size: 52,
                        width: constraints.maxWidth,
                      ),
                    ),
                  ),
                ],
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: _PadButton(
                    key: const ValueKey('steer-left'),
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Sola',
                    onPressed: () => view.steer(-1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PadButton(
                    key: const ValueKey('drop-now'),
                    icon: Icons.keyboard_double_arrow_down_rounded,
                    tooltip: 'Hemen bırak',
                    highlighted: true,
                    onPressed: view.dropNow,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PadButton(
                    key: const ValueKey('steer-right'),
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Sağa',
                    onPressed: () => view.steer(1),
                  ),
                ),
                const SizedBox(width: 8),
                jokerToggle(size: 52),
                const SizedBox(width: 8),
                MixerButton(
                  key: const ValueKey('mixer-button'),
                  look: mixerLook,
                  enabled: mixerEnabled,
                  onPressed: useMixer,
                  width: 52,
                  height: 52,
                  beckon: _mixerBeckons && mixerEnabled,
                ),
              ],
            ),
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.highlighted = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: highlighted ? WordrisColors.accent : WordrisColors.panel,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // Fires on contact: in a falling game the release is too late.
          onTapDown: (_) => onPressed(),
          child: SizedBox(
            height: 52,
            child: Icon(
              icon,
              size: 34,
              color: highlighted
                  ? WordrisColors.tileText
                  : WordrisColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
