import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../game/prototype_game.dart';
import '../game/tap_select_view.dart';
import '../score_display.dart';
import '../services/app_services.dart';
import '../theme.dart';
import 'joker_bar.dart';
import 'mixer_button.dart';
import 'play_widgets.dart';

/// Loads the word list and opens bonus round [number].
Future<void> openBonus(
  BuildContext context,
  AppServices services,
  Language language,
  int number,
) async {
  final dictionary = await services.dictionaries.loadWide(language);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BonusScreen(
        services: services,
        language: language,
        dictionary: dictionary,
        number: number,
      ),
    ),
  );
}

String tierName(BonusTier tier) => switch (tier) {
  BonusTier.none => 'Kademe yok',
  BonusTier.bronze => 'Bronz',
  BonusTier.silver => 'Gümüş',
  BonusTier.gold => 'Altın',
};

Color tierColor(BonusTier tier) => switch (tier) {
  BonusTier.none => WordrisColors.textMuted,
  BonusTier.bronze => WordrisColors.bronze,
  BonusTier.silver => WordrisColors.silver,
  BonusTier.gold => WordrisColors.gold,
};

/// A bonus round: a full board, words picked by hand, no way to lose. It is
/// played once; the tier reached is kept.
class BonusScreen extends StatefulWidget {
  const BonusScreen({
    super.key,
    required this.services,
    required this.language,
    required this.dictionary,
    required this.number,
    this.game,
  });

  final AppServices services;
  final Language language;
  final Dictionary dictionary;
  final int number;

  /// The round to play instead of the one [number] deals; for tests.
  @visibleForTesting
  final BonusGame? game;

  @override
  State<BonusScreen> createState() => BonusScreenState();
}

class BonusScreenState extends State<BonusScreen> with MixerHost<BonusScreen> {
  late final TapSelectView view = TapSelectView(
    widget.game ??
        BonusGame(
          number: widget.number,
          language: widget.language,
          dictionary: widget.dictionary,
        ),
    feedback: widget.services.feedback,
  )..revision.addListener(_onGameChanged);

  bool _booked = false;
  bool _leavingResult = false;

  /// The joker the round's tier earned.
  JokerGrant? _reward;

  BonusGame get game => view.game as BonusGame;

  @override
  AppServices get mixerServices => widget.services;

  @override
  PrototypeGame get mixerView => view;

  @override
  String get mixerMode => EventMode.bonus;

  @override
  Map<String, Object?> get mixerDetails => {'bonus': widget.number};

  /// True while the round is out of words and the offer to mix is up.
  bool get _offersMix => game.outOfWords && !view.busy && !view.finished;

  @override
  void initState() {
    super.initState();
    _log('bonus_start');
  }

  @override
  void dispose() {
    view.revision.removeListener(_onGameChanged);
    widget.services.bookPlay(game, widget.language);
    super.dispose();
  }

  void _log(String event, [Map<String, Object?> parameters = const {}]) =>
      widget.services.logEvent(
        event,
        mode: EventMode.bonus,
        language: widget.language,
        parameters: {'bonus': widget.number, ...parameters},
      );

  void _onGameChanged() {
    if (view.finished) _book();
    // Out of words with no mix left to offer: the round is over.
    if (_offersMix && !mixerLook.offers) view.endOutOfWords();
  }

  /// Keeps the result; a round counts as played once anything was scored
  /// or it was ended.
  void _book() {
    if (_booked) return;
    _booked = true;
    _reward = widget.services.jokers.bonusPlayed(widget.number, game.tier);
    reportJokerGrants(context, widget.services, [?_reward]);
    widget.services.progress.recordBonus(widget.number, game.tier, game.score);
    widget.services.bookPlay(game, widget.language);
    _log('bonus_end', {
      'score': game.score,
      'tier': game.tier.name,
      'words': game.words.length,
      'longest': game.longestWord?.runes.length ?? 0,
      'ended_by': game.outOfWords ? 'no_words' : 'player',
    });
  }

  Future<bool> _confirmStop() async {
    final stop = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('confirm-finish'),
        backgroundColor: WordrisColors.panel,
        title: const Text('Bonus bitsin mi?'),
        content: Text(
          'Bu bonus bir kez oynanır. Şu anki kademen: ${tierName(game.tier)}.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Sürdür'),
          ),
          FilledButton(
            key: const ValueKey('confirm-finish-yes'),
            style: FilledButton.styleFrom(minimumSize: const Size(72, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Bitir'),
          ),
        ],
      ),
    );
    return stop ?? false;
  }

  Future<void> _finish() async {
    if (view.busy || game.isOver) return;
    if (await _confirmStop()) view.stop();
  }

  /// Leaving in the middle ends the round, so that is asked first. A round
  /// nothing was done in is left untouched.
  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    if (!game.isOver && view.hasInteracted) {
      if (!await _confirmStop()) return;
      _book();
    }
    navigator.pop();
  }

  /// Leaves the result card: what comes between two games comes now.
  Future<void> _leaveResult() async {
    if (_leavingResult) return;
    setState(() => _leavingResult = true);
    await widget.services.betweenGames(
      context,
      placement: 'bonus_end',
      mode: EventMode.bonus,
      language: widget.language,
    );
    if (mounted) Navigator.of(context).pop();
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      view.submit();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      view.clearSelection();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: PlayFrame(
        game: view,
        feedback: widget.services.feedback,
        refresh: widget.services.ads.readiness,
        onKey: _onKey,
        header: (context) => Row(
          children: [
            const BackToPrevious(),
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
                key: const ValueKey('word-count'),
                label: 'KELİME',
                value: '${game.words.length}',
              ),
            ),
            Expanded(
              flex: 4,
              child: Stat(
                key: const ValueKey('bonus-tier'),
                label: 'KADEME',
                value: game.tier == BonusTier.none ? '-' : tierName(game.tier),
                color: tierColor(game.tier),
              ),
            ),
            IconButton(
              key: const ValueKey('show-rules'),
              tooltip: 'Kurallar',
              onPressed: () => showRulesSheet(
                context,
                game: view,
                title: 'Bonus · kurallar',
                lines: [
                  'Birbirine değen harfleri sırayla seç; çapraz da olur.',
                  'En az ${game.rules.minWordLength} harfli kelimeyi Gönder '
                      'ile onayla.',
                  'Yukarıdan yeni harf gelmez. Kelime kalmayınca bonus biter.',
                  'Karıştır düğmesi harflerin yerini değiştirir; bir kez '
                      'ücretsizdir. Kelime kalmayınca da önerilir.',
                  'Kaybetmek yok, süre yok. Topladığın puan kademeni belirler.',
                  'Bitir ile istediğin an bitirebilirsin. Her bonus bir kez '
                      'oynanır.',
                ],
              ),
              icon: const Icon(Icons.help_outline_rounded),
            ),
          ],
        ),
        strips: (context) => [
          TierBar(score: view.displayedScore, thresholds: game.thresholds),
          RulesStrip(
            minWordLength: game.rules.minWordLength,
            freeDirection: true,
          ),
        ],
        overlays: (context) => [
          FirstMoveHint(
            text:
                'Komşu harflerin üzerinden parmağını kaydır ya da sırayla '
                'dokun, sonra Gönder.',
            visible: !view.hasInteracted,
            height: -1,
          ),
          if (_offersMix && mixerLook.offers)
            ResultCard(
              key: const ValueKey('out-of-words'),
              children: [
                const ResultTitle('Kelime kalmadı'),
                const ResultNote(
                  'Harfleri karıştırırsan yeni kelimeler çıkar. İstersen '
                  'bonusu burada bitir.',
                ),
                CardButton(
                  key: const ValueKey('mix-and-continue'),
                  label: 'Karıştır ve sürdür',
                  detail: switch (mixerLook) {
                    MixerLook.free => 'ücretsiz',
                    MixerLook.ad => 'reklam izle',
                    _ => 'reklam yok · yine de dene',
                  },
                  onPressed: mixerBusy ? null : useMixer,
                ),
                CardButton(
                  key: const ValueKey('end-bonus'),
                  label: 'Bonusu bitir',
                  primary: false,
                  onPressed: mixerBusy ? null : view.endOutOfWords,
                ),
                const SizedBox(height: 8),
              ],
            ),
          if (view.finished)
            ResultCard(
              key: const ValueKey('bonus-result'),
              children: [
                const ResultTitle('Bonus bitti'),
                Icon(
                  game.tier == BonusTier.none
                      ? Icons.sentiment_neutral_rounded
                      : Icons.workspace_premium_rounded,
                  size: 56,
                  color: tierColor(game.tier),
                ),
                Text(
                  tierName(game.tier),
                  key: const ValueKey('result-tier'),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: tierColor(game.tier),
                  ),
                ),
                ResultNote(
                  '${shownPoints(game.score)} puan · '
                  '${game.words.length} kelime',
                ),
                if (_reward case final grant?)
                  UnlockNote(
                    key: const ValueKey('bonus-reward'),
                    icon: grant.given == null
                        ? Icons.inventory_2_rounded
                        : jokerIcon(grant.given!),
                    text: grantText(grant),
                  )
                else
                  ResultNote(
                    game.tier == BonusTier.none
                        ? 'Bronz ve üstü bir joker kazandırır.'
                        : 'Bu bonusun ödülü daha önce alındı.',
                    key: const ValueKey('bonus-no-reward'),
                  ),
                CardButton(
                  key: const ValueKey('leave-bonus'),
                  label: 'Haritaya dön',
                  onPressed: _leavingResult ? null : _leaveResult,
                ),
                const SizedBox(height: 8),
              ],
            ),
        ],
        controls: (context) => _WordControls(
          view: view,
          onFinish: _finish,
          mixer: MixerButton(
            key: const ValueKey('mixer-button'),
            look: mixerLook,
            enabled: mixerEnabled,
            onPressed: useMixer,
            width: 52,
            height: 48,
          ),
        ),
      ),
    );
  }
}

/// The score on a bar with the three tier marks.
class TierBar extends StatelessWidget {
  const TierBar({super.key, required this.score, required this.thresholds});

  /// Raw score.
  final int score;
  final List<int> thresholds;

  @override
  Widget build(BuildContext context) {
    final full = thresholds.last * 1.12;
    const tiers = [BonusTier.bronze, BonusTier.silver, BonusTier.gold];
    return Padding(
      key: const ValueKey('tier-bar'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: SizedBox(
        height: 26,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: WordrisColors.panel,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                Container(
                  height: 10,
                  width: width * (score / full).clamp(0.0, 1.0),
                  decoration: BoxDecoration(
                    color: WordrisColors.accent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                for (final (index, threshold) in thresholds.indexed)
                  Positioned(
                    left: width * threshold / full - 11,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: score >= threshold
                            ? tierColor(tiers[index])
                            : WordrisColors.slot,
                        border: Border.all(
                          color: tierColor(tiers[index]),
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: score >= threshold
                            ? WordrisColors.tileText
                            : tierColor(tiers[index]),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Clear, submit (showing the word being spelled) and finish, in one row of
/// 48 point buttons.
class _WordControls extends StatelessWidget {
  const _WordControls({
    required this.view,
    required this.onFinish,
    required this.mixer,
  });

  final TapSelectView view;
  final VoidCallback onFinish;
  final Widget mixer;

  static final _side = OutlinedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    minimumSize: const Size(0, 48),
  );

  @override
  Widget build(BuildContext context) {
    final game = view.game;
    final word = game.currentWord;
    final isWord = game.isCurrentWordValid;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: OutlinedButton(
            key: const ValueKey('clear-word'),
            onPressed: word.isEmpty ? null : view.clearSelection,
            style: _side,
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Temizle', maxLines: 1),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: FilledButton(
            key: const ValueKey('submit-word'),
            onPressed: word.isEmpty ? null : view.submit,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 48),
              backgroundColor: isWord ? WordrisColors.matched : null,
              foregroundColor: isWord ? WordrisColors.tileText : null,
            ),
            child: word.isEmpty
                ? const Text(
                    'Harf seç',
                    key: ValueKey('current-word'),
                    maxLines: 1,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isWord
                              ? '$word  +${shownPoints(game.currentWordScore)}'
                              : word,
                          key: const ValueKey('current-word'),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const Text(
                        'GÖNDER',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: OutlinedButton(
            key: const ValueKey('finish-bonus'),
            onPressed: game.isOver ? null : onFinish,
            style: _side,
            child: const Text('Bitir', maxLines: 1),
          ),
        ),
        const SizedBox(width: 8),
        mixer,
      ],
    );
  }
}
