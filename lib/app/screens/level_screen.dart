import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../game/prototype_game.dart';
import '../game/turn_based_view.dart';
import '../score_display.dart';
import '../services/app_services.dart';
import '../services/rewarded_ads.dart';
import '../theme.dart';
import '../tutorial.dart';
import 'mixer_button.dart';
import 'play_widgets.dart';

/// What the player asked for when leaving a level.
enum LevelExit { back, map }

/// Loads level [id] with its word list and opens it. Completes when the
/// player leaves the level screen (which may by then show a later level).
Future<LevelExit?> openLevel(
  BuildContext context,
  AppServices services,
  Language language,
  int id,
) async {
  final dictionary = await services.dictionaries.load(language);
  final level = await services.levels.level(id);
  final script = await services.levels.script(level, language);
  if (!context.mounted) return null;
  return Navigator.of(context).push(
    MaterialPageRoute<LevelExit>(
      builder: (_) => LevelScreen(
        services: services,
        language: language,
        dictionary: dictionary,
        level: level,
        script: script,
      ),
    ),
  );
}

/// One map level: the board, the goals above it, and the cards for a win
/// or a loss. "Next level" swaps the level in place.
class LevelScreen extends StatefulWidget {
  const LevelScreen({
    super.key,
    required this.services,
    required this.language,
    required this.dictionary,
    required this.level,
    this.script,
  });

  final AppServices services;
  final Language language;
  final Dictionary dictionary;
  final LevelSpec level;
  final LevelScript? script;

  @override
  State<LevelScreen> createState() => LevelScreenState();
}

class LevelScreenState extends State<LevelScreen> with MixerHost<LevelScreen> {
  late LevelSpec _level = widget.level;
  late LevelScript? _script = widget.script;
  late TurnBasedView view;

  /// What winning this attempt opened; set once the win has been booked.
  LevelOutcome? _outcome;
  bool _lossBooked = false;
  bool _lessonRead = false;
  bool _loadingNext = false;
  bool _watchingAd = false;

  AppServices get _services => widget.services;
  ProgressStore get _progress => _services.progress;
  LevelGame get game => view.game as LevelGame;

  @override
  AppServices get mixerServices => _services;

  @override
  PrototypeGame get mixerView => view;

  @override
  String get mixerMode => 'level';

  @override
  Map<String, Object?> get mixerDetails => {'level': _level.id};

  // A guided move comes before anything else.
  @override
  bool get mixerBlocked => _watchingAd || view.guidePhase != null;

  /// The level that teaches the Mixer opens on a board with no move in
  /// it and waits for the first mix.
  bool get _teachesMixer =>
      _level.script == 'mixer' && (_script?.mixed.isNotEmpty ?? false);

  @override
  void onMixed() => view.inputLocked = false;

  // A mix that cannot help must not leave the level waiting for one.
  @override
  void onMixerAbandoned() {
    if (view.inputLocked) setState(() => view.inputLocked = false);
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    view.revision.removeListener(_onGameChanged);
    super.dispose();
  }

  /// Starts a new attempt at the current level: the same board, other
  /// letters.
  void _start() {
    final level = _level;
    final script = _script;
    final attempt = _progress.startAttempt(level.id);
    final scriptName = level.script;
    view = TurnBasedView(
      LevelGame(
        level: level,
        language: widget.language,
        dictionary: widget.dictionary,
        attempt: attempt,
        script: script,
        assistBonus: GameConfig.ddaFor(_progress.consecutiveLosses(level.id)),
      ),
      feedback: _services.feedback,
      tutorial: script != null && scriptName != null && script.moves.isNotEmpty
          ? Tutorial.fromScript(script, scriptName)
          : null,
      guide: level.guide,
    )..revision.addListener(_onGameChanged);
    view.inputLocked = _teachesMixer;
    _outcome = null;
    _lossBooked = false;
    _services.analytics.log('level_start', {
      'level': level.id,
      'attempt': attempt,
      'language': widget.language.code,
    });
  }

  void _restart() {
    view.revision.removeListener(_onGameChanged);
    setState(_start);
  }

  /// Books the result once the last animation of the game has played.
  void _onGameChanged() {
    if (!view.finished) return;
    final level = _level;
    if (view.won) {
      if (_outcome != null) return;
      final stars = game.stars ?? 1;
      _outcome = _progress.completeLevel(
        level.id,
        stars: stars,
        moves: game.moves,
        score: game.score,
        continued: game.continued,
      );
      _services.analytics.log('level_won', {
        'level': level.id,
        'stars': stars,
        'moves': game.moves,
        'continued': game.continued,
      });
    } else if (!_lossBooked) {
      _lossBooked = true;
      _progress.recordLoss(level.id);
      _services.analytics.log('level_lost', {
        'level': level.id,
        'moves': game.moves,
      });
    }
  }

  /// True when a "continue" can be offered: once per attempt; the very
  /// first one is free, later ones cost an ad, and ads start late.
  bool get _canContinue =>
      game.canContinue && (!_progress.freeContinueUsed || _progress.adsAllowed);

  Future<void> _continue() async {
    if (_watchingAd || !_canContinue) return;
    if (_progress.freeContinueUsed) {
      setState(() => _watchingAd = true);
      final result = await _services.ads.show(
        context,
        placement: 'level_continue',
      );
      if (!mounted) return;
      setState(() => _watchingAd = false);
      if (result == AdResult.failed) showAdFailed(context);
      if (result != AdResult.rewarded) return;
      _progress.countRewardedAd();
    } else {
      _progress.freeContinueUsed = true;
    }
    _services.analytics.log('level_continue', {'level': _level.id});
    view.continueAfterLoss();
  }

  Future<void> _next() async {
    if (_loadingNext) return;
    setState(() => _loadingNext = true);
    final level = await _services.levels.level(_level.id + 1);
    final script = await _services.levels.script(level, widget.language);
    if (!mounted) return;
    view.revision.removeListener(_onGameChanged);
    setState(() {
      _level = level;
      _script = script;
      _lessonRead = false;
      _loadingNext = false;
      _start();
    });
  }

  void _continueTutorial() => view.continueTutorial();

  String? get _lesson {
    if (_lessonRead || view.hasInteracted || view.guidePhase != null) {
      return null;
    }
    if (_teachesMixer) return game.mixesUsed > 0 ? LevelLessons.afterMix : null;
    return LevelLessons.intro[_level.script];
  }

  @override
  Widget build(BuildContext context) {
    return PlayFrame(
      game: view,
      feedback: _services.feedback,
      header: (context) => _LevelHeader(
        level: _level,
        game: game,
        onRestart: _restart,
        onShowRules: () => showRulesSheet(
          context,
          game: view,
          title: 'Bölüm ${_level.id} · kurallar',
          lines: _rules(_level),
        ),
      ),
      strips: (context) => [
        _GoalStrip(progress: game.progress, language: widget.language),
        _StarStrip(game: game),
      ],
      overlays: (context) => [
        if (view.mixerSpot case final spot? when !view.finished)
          Positioned(
            left: spot.x - view.mixerSize / 2,
            top: spot.y - view.mixerSize / 2,
            child: MixerButton(
              key: const ValueKey('mixer-button'),
              look: mixerLook,
              enabled: mixerEnabled,
              onPressed: useMixer,
              width: view.mixerSize,
              height: view.mixerSize,
              beckon: view.inputLocked && mixerEnabled,
            ),
          ),
        if (view.guidePhase != null)
          _GuidedMoveCard(view: view, onContinue: _continueTutorial)
        else if (view.inputLocked)
          const NoteCard(
            key: ValueKey('mixer-lesson'),
            text: LevelLessons.beforeMix,
          )
        else if (_lesson case final lesson?)
          NoteCard(
            key: const ValueKey('lesson-card'),
            text: lesson,
            actions: [
              FilledButton(
                key: const ValueKey('lesson-read'),
                style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                onPressed: () => setState(() => _lessonRead = true),
                child: const Text('Tamam'),
              ),
            ],
          )
        else if (_level.id <= GameConfig.unlosableLevels)
          FirstMoveHint(
            text:
                'Alttan bir harf seç, sonra bir sütuna dokun. '
                'Harfi sürükleyip de bırakabilirsin.',
            visible: !view.hasInteracted,
          ),
        if (view.finished && view.won)
          _WinCard(
            level: _level,
            game: game,
            outcome: _outcome,
            loadingNext: _loadingNext,
            onNext: _next,
            onReplay: _restart,
          )
        else if (view.finished)
          _LossCard(
            game: game,
            language: widget.language,
            canContinue: _canContinue,
            continueIsFree: !_progress.freeContinueUsed,
            busy: _watchingAd,
            onContinue: _continue,
            onRestart: _restart,
          ),
      ],
    );
  }

  static List<String> _rules(LevelSpec level) => [
    'Alttaki üç harften birini seç ve bir sütuna bırak.',
    'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur.',
    'En az ${level.minWordLength} harfli bir kelime oluşunca kendiliğinden '
        'patlar.',
    'Hedefe ulaşınca bölüm biter. Hamle sınırı yok; az hamle daha çok '
        'yıldız getirir.',
    'Tahta tamamen dolarsa bölüm kaybedilir.',
    'Karıştır düğmesi tahtadaki harflerin yerini değiştirir; hamle saymaz. '
        'Her denemede bir kez ücretsizdir.',
    if (level.obstacleCount > 0)
      'Taş ve buz, yanındaki bir harf patlayınca kırılır. Kilitli harf, '
          'içinde olduğu kelimeyle birlikte gider.',
    'Patlamadan sonra düşen harfler yeni kelime kurarsa zincir olur; her '
        'zincir adımı puanı katlar.',
  ];
}

/// How a goal reads, e.g. "Kelime" with "3/7".
String goalLabel(Goal goal) => switch (goal) {
  ScoreGoal() => 'Puan',
  WordsGoal() => 'Kelime',
  LongWordsGoal(:final minLen) => '$minLen+ harfli',
  ObstaclesGoal() => 'Engel',
};

IconData goalIcon(Goal goal) => switch (goal) {
  ScoreGoal() => Icons.bolt_rounded,
  WordsGoal() => Icons.text_fields_rounded,
  LongWordsGoal() => Icons.straighten_rounded,
  ObstaclesGoal() => Icons.grid_view_rounded,
};

/// The goal as a sentence, for the map and the cards.
String goalSentence(Goal goal, Language language) => switch (goal) {
  ScoreGoal() => '${shownPoints(goal.pointsFor(language.code))} puan topla',
  WordsGoal(:final count) => '$count kelime patlat',
  LongWordsGoal(:final count, :final minLen) =>
    '$minLen ve daha çok harfli $count kelime patlat',
  ObstaclesGoal() => 'Bütün engelleri temizle',
};

String kindLabel(LevelKind kind) => switch (kind) {
  LevelKind.tutorial => 'Öğretici',
  LevelKind.normal => 'Normal',
  LevelKind.hard => 'Zor',
  LevelKind.boss => 'Boss',
};

class _LevelHeader extends StatelessWidget {
  const _LevelHeader({
    required this.level,
    required this.game,
    required this.onRestart,
    required this.onShowRules,
  });

  final LevelSpec level;
  final LevelGame game;
  final VoidCallback onRestart;
  final VoidCallback onShowRules;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BackToPrevious(),
        Expanded(
          flex: 3,
          child: Stat(
            key: const ValueKey('level-number'),
            label: switch (level.kind) {
              LevelKind.hard => 'ZOR BÖLÜM',
              LevelKind.boss => 'BOSS',
              _ => 'BÖLÜM',
            },
            value: '${level.id}',
            large: true,
            color: switch (level.kind) {
              LevelKind.hard => WordrisColors.hard,
              LevelKind.boss => WordrisColors.boss,
              _ => null,
            },
          ),
        ),
        Expanded(
          flex: 3,
          child: Stat(
            key: const ValueKey('move-count'),
            label: 'HAMLE',
            value: '${game.moves}',
          ),
        ),
        Expanded(
          flex: 3,
          child: Stat(
            key: const ValueKey('score'),
            label: 'PUAN',
            value: '${shownPoints(game.score)}',
          ),
        ),
        IconButton(
          key: const ValueKey('show-rules'),
          tooltip: 'Kurallar',
          onPressed: onShowRules,
          icon: const Icon(Icons.help_outline_rounded),
        ),
        IconButton(
          key: const ValueKey('restart-level'),
          tooltip: 'Baştan başla',
          onPressed: onRestart,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }
}

/// The goals of the level and how far each has come.
class _GoalStrip extends StatelessWidget {
  const _GoalStrip({required this.progress, required this.language});

  final List<GoalProgress> progress;
  final Language language;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('goal-strip'),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        height: 26,
        child: Row(
          children: [
            for (final (index, goal) in progress.indexed) ...[
              if (index > 0) const SizedBox(width: 8),
              Expanded(
                child: _GoalChip(goal: goal, language: language),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({required this.goal, required this.language});

  final GoalProgress goal;
  final Language language;

  @override
  Widget build(BuildContext context) {
    final isScore = goal.goal is ScoreGoal;
    final current = isScore ? shownPoints(goal.current) : goal.current;
    final target = isScore ? shownPoints(goal.target) : goal.target;
    final color = goal.done ? WordrisColors.matched : WordrisColors.accent;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: WordrisColors.panel),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: goal.fraction,
            child: ColoredBox(color: color.withValues(alpha: 0.28)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    goal.done
                        ? Icons.check_circle_rounded
                        : goalIcon(goal.goal),
                    size: 17,
                    color: color,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${goalLabel(goal.goal)}  ',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: WordrisColors.textMuted,
                    ),
                  ),
                  Text(
                    '${current > target ? target : current}/$target',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: WordrisColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The stars still within reach and how many moves are left for them, and
/// the shortest word that counts.
class _StarStrip extends StatelessWidget {
  const _StarStrip({required this.game});

  final LevelGame game;

  @override
  Widget build(BuildContext context) {
    final thresholds = game.starThresholds;
    final earned = game.stars;
    final reach = earned ?? game.starsInReach;
    final String text;
    if (earned != null) {
      text = '${game.moves} hamlede bitti';
    } else if (thresholds == null || reach <= 1) {
      text = 'hamle sınırı yok';
    } else {
      final limit = reach == 3 ? thresholds.three : thresholds.two;
      text = '$reach yıldız için ${limit - game.moves} hamle kaldı';
    }
    final minimum = game.rules.minWordLength;
    return SizedBox(
      key: const ValueKey('rules-strip'),
      height: 20,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StarRow(filled: reach, size: 15),
              const SizedBox(width: 5),
              Text(text, key: const ValueKey('star-moves'), style: stripStyle),
              const SizedBox(width: 12),
              Text(
                'en az $minimum harf',
                style: minimum > 3
                    ? stripStyle.copyWith(color: WordrisColors.accent)
                    : stripStyle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tells the player what to do for the guided move, then what it showed.
class _GuidedMoveCard extends StatelessWidget {
  const _GuidedMoveCard({required this.view, required this.onContinue});

  final TurnBasedView view;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final step = view.guideStep;
    final phase = view.guidePhase;
    if (step == null || phase == null) return const SizedBox.shrink();
    final steps = view.tutorial!.steps;
    final text = switch (phase) {
      GuidePhase.pickLetter => 'Alttaki parlayan ${step.letter} harfine dokun.',
      GuidePhase.pickColumn =>
        'Şimdi parlayan sütuna dokun. Harfi sürükleyip de bırakabilirsin.',
      GuidePhase.watching => '${step.word}!',
      GuidePhase.lesson => step.lesson,
    };
    return NoteCard(
      key: const ValueKey('tutorial-card'),
      text: text,
      progress: steps.length > 1
          ? '${view.guideIndex + 1} / ${steps.length}'
          : null,
      actions: [
        if (phase == GuidePhase.lesson)
          FilledButton(
            key: const ValueKey('tutorial-continue'),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
            onPressed: onContinue,
            child: const Text('Devam'),
          ),
      ],
    );
  }
}

class _WinCard extends StatelessWidget {
  const _WinCard({
    required this.level,
    required this.game,
    required this.outcome,
    required this.loadingNext,
    required this.onNext,
    required this.onReplay,
  });

  final LevelSpec level;
  final LevelGame game;
  final LevelOutcome? outcome;
  final bool loadingNext;
  final VoidCallback onNext;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    final stars = game.stars ?? 1;
    final outcome = this.outcome;
    return ResultCard(
      key: const ValueKey('level-won'),
      children: [
        ResultTitle('Bölüm ${level.id} tamam!'),
        const SizedBox(height: 4),
        StarRow(key: ValueKey('stars-$stars'), filled: stars, size: 40),
        ResultNote(
          [
            '${game.moves} hamle',
            '${shownPoints(game.score)} puan',
            '${game.words.length} kelime',
          ].join(' · '),
        ),
        if (game.continued)
          const ResultNote('Devam kullanıldı: en çok 2 yıldız.'),
        if (outcome != null && outcome.openedEndless)
          const UnlockNote(
            key: ValueKey('endless-unlocked'),
            icon: Icons.all_inclusive_rounded,
            text: 'Sonsuz mod açıldı',
          ),
        if (outcome?.openedBonus != null)
          const UnlockNote(
            key: ValueKey('bonus-unlocked'),
            icon: Icons.card_giftcard_rounded,
            text: 'Haritada bonus bölüm açıldı',
          ),
        const SizedBox(height: 6),
        CardButton(
          key: const ValueKey('next-level'),
          label: loadingNext ? 'Yükleniyor…' : 'Sonraki bölüm',
          onPressed: loadingNext ? null : onNext,
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            CardLink(
              key: const ValueKey('replay-level'),
              label: 'Tekrar',
              onPressed: onReplay,
            ),
            CardLink(
              key: const ValueKey('to-map'),
              label: 'Harita',
              onPressed: () => Navigator.of(context).pop(LevelExit.map),
            ),
          ],
        ),
      ],
    );
  }
}

class _LossCard extends StatelessWidget {
  const _LossCard({
    required this.game,
    required this.language,
    required this.canContinue,
    required this.continueIsFree,
    required this.busy,
    required this.onContinue,
    required this.onRestart,
  });

  final LevelGame game;
  final Language language;
  final bool canContinue;
  final bool continueIsFree;
  final bool busy;
  final VoidCallback onContinue;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return ResultCard(
      key: const ValueKey('level-lost'),
      children: [
        const ResultTitle('Tahta doldu'),
        for (final goal in game.progress)
          ResultNote(
            '${goalLabel(goal.goal)}: '
            '${goal.goal is ScoreGoal ? shownPoints(goal.current) : goal.current}'
            ' / '
            '${goal.goal is ScoreGoal ? shownPoints(goal.target) : goal.target}',
            color: goal.done ? WordrisColors.matched : null,
          ),
        const SizedBox(height: 6),
        if (canContinue)
          CardButton(
            key: const ValueKey('continue-level'),
            label: 'Devam et',
            detail: continueIsFree
                ? 'ilk seferlik ücretsiz · üstten yer açılır'
                : 'reklam izle · üstten yer açılır',
            onPressed: busy ? null : onContinue,
          ),
        CardButton(
          key: const ValueKey('retry-level'),
          label: 'Baştan başla',
          detail: 'aynı tahta, yeni harfler',
          primary: !canContinue,
          onPressed: busy ? null : onRestart,
        ),
        CardLink(
          label: 'Haritaya dön',
          onPressed: () => Navigator.of(context).pop(LevelExit.map),
        ),
      ],
    );
  }
}
