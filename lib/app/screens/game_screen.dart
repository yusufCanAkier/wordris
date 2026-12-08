import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../feedback/game_feedback.dart';
import '../game/prototype_game.dart';
import '../game/realtime_view.dart';
import '../game/tap_select_view.dart';
import '../game/turn_based_view.dart';
import '../game_mode.dart';
import '../score_display.dart';
import '../theme.dart';
import '../tutorial.dart';

/// Hosts one game of the chosen mode: the header with the score, the line
/// that states the rules, the Flame board, the mode's buttons and the
/// game-over card.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.mode,
    required this.language,
    required this.dictionary,
    required this.feedback,
    this.seed,
    this.tutorial = false,
  });

  final GameMode mode;
  final Language language;
  final Dictionary dictionary;
  final GameFeedback feedback;

  /// Fixes the letter sequence of the first game; later games are random.
  final int? seed;

  /// Starts the main mode with the guided first moves.
  final bool tutorial;

  @override
  State<GameScreen> createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen> {
  late bool _inTutorial = widget.tutorial && widget.mode == GameMode.main;
  late PrototypeGame game = _newGame(widget.seed);

  PrototypeGame _newGame(int? seed) {
    final language = widget.language;
    final dictionary = widget.dictionary;
    final feedback = widget.feedback;
    final gameSeed = seed ?? math.Random().nextInt(0x7FFFFFFF);
    if (_inTutorial) {
      final tutorial = Tutorial.forLanguage(language);
      return TurnBasedView(
        tutorial.newGame(language: language, dictionary: dictionary),
        feedback: feedback,
        tutorial: tutorial,
      );
    }
    return switch (widget.mode) {
      GameMode.main => TurnBasedView(
        TurnBasedGame(
          language: language,
          dictionary: dictionary,
          seed: gameSeed,
        ),
        feedback: feedback,
      ),
      GameMode.endless => RealtimeView(
        RealtimeGame(
          language: language,
          dictionary: dictionary,
          seed: gameSeed,
        ),
        feedback: feedback,
      ),
      GameMode.bonus => TapSelectView(
        TapSelectGame(
          language: language,
          dictionary: dictionary,
          seed: gameSeed,
        ),
        feedback: feedback,
      ),
    };
  }

  void _restart() => setState(() => game = _newGame(null));

  /// Leaves the tutorial, finished or skipped, for a normal game. The
  /// player is not shown it again unless they ask.
  void _endTutorial() {
    widget.feedback.settings.tutorialSeen = true;
    setState(() {
      _inTutorial = false;
      game = _newGame(widget.seed);
    });
  }

  void _startTutorial() {
    setState(() {
      _inTutorial = true;
      game = _newGame(null);
    });
  }

  void _continueTutorial() {
    final view = game;
    if (view is! TurnBasedView) return;
    view.continueTutorial();
    if (view.tutorialDone) _endTutorial();
  }

  Future<void> _showRules() async {
    final shown = game..pauseEngine();
    final replay = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: WordrisColors.panel,
      isScrollControlled: true,
      builder: (context) => _RulesSheet(
        mode: widget.mode,
        minWordLength: shown.session.rules.minWordLength,
      ),
    );
    shown.resumeEngine();
    if (replay == true && mounted) _startTutorial();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final view = game;
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    widget.feedback.userActed();
    final key = event.logicalKey;
    if (view is RealtimeView) {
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
    if (view is TapSelectView && event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.enter) {
        view.submit();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.escape) {
        view.clearSelection();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Listener(
        onPointerDown: (_) => widget.feedback.userActed(),
        child: SafeArea(
          child: Focus(
            autofocus: true,
            onKeyEvent: _onKey,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ValueListenableBuilder<int>(
                  valueListenable: game.revision,
                  builder: (context, _, _) => Column(
                    children: [
                      _Header(
                        game: game,
                        onRestart: _restart,
                        onShowRules: _showRules,
                      ),
                      _RulesStrip(
                        mode: widget.mode,
                        minWordLength: game.session.rules.minWordLength,
                      ),
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _BoardArea(game: game),
                            if (_inTutorial)
                              _TutorialCard(
                                view: game as TurnBasedView,
                                onContinue: _continueTutorial,
                                onSkip: _endTutorial,
                              )
                            else
                              _FirstMoveHint(
                                mode: widget.mode,
                                visible: !game.hasInteracted,
                              ),
                            if (game.finished)
                              _GameOverCard(game: game, onRestart: _restart),
                          ],
                        ),
                      ),
                      _Controls(game: game),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Flame canvas, fed raw pointer events so a touch registers on contact
/// instead of after a gesture has been recognised.
class _BoardArea extends StatelessWidget {
  const _BoardArea({required this.game});

  final PrototypeGame game;

  static Vector2 _point(PointerEvent event) =>
      Vector2(event.localPosition.dx, event.localPosition.dy);

  @override
  Widget build(BuildContext context) {
    return Listener(
      key: const ValueKey('board-area'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => game.pointerDown(_point(event)),
      onPointerMove: (event) => game.pointerMove(_point(event)),
      onPointerUp: (event) => game.pointerUp(_point(event)),
      onPointerCancel: (_) => game.pointerCancel(),
      child: GameWidget<PrototypeGame>(
        key: ObjectKey(game),
        game: game,
        // Keys are handled by the screen; a focused GameWidget swallows them.
        autofocus: false,
      ),
    );
  }
}

/// One compact row: back, the running numbers, rules and restart. Every
/// button is 48 points square.
class _Header extends StatelessWidget {
  const _Header({
    required this.game,
    required this.onRestart,
    required this.onShowRules,
  });

  final PrototypeGame game;
  final VoidCallback onRestart;
  final VoidCallback onShowRules;

  @override
  Widget build(BuildContext context) {
    final session = game.session;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Ana ekrana dön',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          Expanded(
            flex: 4,
            child: _Stat(
              key: const ValueKey('score'),
              label: 'PUAN',
              value: '${shownPoints(game.displayedScore)}',
              large: true,
            ),
          ),
          Expanded(
            flex: 3,
            child: _Stat(
              key: const ValueKey('word-count'),
              label: 'KELİME',
              value: '${session.words.length}',
            ),
          ),
          Expanded(
            flex: 3,
            child: session is RealtimeGame
                ? _Stat(
                    key: const ValueKey('speed'),
                    label: 'HIZ',
                    value: '${session.level + 1}',
                  )
                : _Stat(
                    key: const ValueKey('streak'),
                    label: 'SERİ',
                    value: session.streak > 1 ? 'x${session.streak}' : '-',
                  ),
          ),
          IconButton(
            key: const ValueKey('show-rules'),
            tooltip: 'Kurallar',
            onPressed: onShowRules,
            icon: const Icon(Icons.help_outline_rounded),
          ),
          IconButton(
            tooltip: 'Yeniden başlat',
            onPressed: onRestart,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.label,
    required this.value,
    this.large = false,
  });

  final String label;
  final String value;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            height: 1.1,
            color: WordrisColors.textMuted,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: large ? 24 : 18,
              fontWeight: FontWeight.w700,
              height: 1.15,
              color: large ? WordrisColors.accent : WordrisColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Always on screen: which way words read and how short they may be.
class _RulesStrip extends StatelessWidget {
  const _RulesStrip({required this.mode, required this.minWordLength});

  final GameMode mode;
  final int minWordLength;

  static const _style = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.1,
    color: WordrisColors.textMuted,
  );

  @override
  Widget build(BuildContext context) {
    Widget direction(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: WordrisColors.accent),
        const SizedBox(width: 3),
        Text(text, style: _style),
      ],
    );
    const gap = SizedBox(width: 12);
    final minimum = Text('en az $minWordLength harf', style: _style);
    return SizedBox(
      key: const ValueKey('rules-strip'),
      height: 22,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: mode == GameMode.bonus
                ? [
                    direction(
                      Icons.open_with_rounded,
                      'komşu harfler, her yöne',
                    ),
                    gap,
                    minimum,
                    gap,
                    const Text('Gönder ile onayla', style: _style),
                  ]
                : [
                    direction(Icons.arrow_forward_rounded, 'soldan sağa'),
                    gap,
                    direction(
                      Icons.arrow_downward_rounded,
                      'yukarıdan aşağıya',
                    ),
                    gap,
                    minimum,
                  ],
          ),
        ),
      ),
    );
  }
}

/// Tells the player what to do for the guided move, then what it showed.
class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.view,
    required this.onContinue,
    required this.onSkip,
  });

  final TurnBasedView view;
  final VoidCallback onContinue;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final step = view.guideStep;
    final phase = view.guidePhase;
    if (step == null || phase == null) return const SizedBox.shrink();
    final steps = view.tutorial!.steps;
    final isLast = view.guideIndex == steps.length - 1;
    final text = switch (phase) {
      GuidePhase.pickLetter => 'Alttaki parlayan ${step.letter} harfine dokun.',
      GuidePhase.pickColumn =>
        'Şimdi parlayan sütuna dokun. Harfi sürükleyip de bırakabilirsin.',
      GuidePhase.watching => '${step.word}!',
      GuidePhase.lesson => step.lesson,
    };
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        key: const ValueKey('tutorial-card'),
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 6),
        decoration: BoxDecoration(
          color: WordrisColors.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WordrisColors.accent, width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                text,
                key: const ValueKey('tutorial-text'),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                  color: WordrisColors.textPrimary,
                ),
              ),
            ),
            Row(
              children: [
                Text(
                  '${view.guideIndex + 1} / ${steps.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: WordrisColors.textMuted,
                  ),
                ),
                const Spacer(),
                TextButton(
                  key: const ValueKey('tutorial-skip'),
                  style: TextButton.styleFrom(minimumSize: const Size(56, 48)),
                  onPressed: onSkip,
                  child: const Text('Geç'),
                ),
                if (phase == GuidePhase.lesson) ...[
                  const SizedBox(width: 4),
                  FilledButton(
                    key: const ValueKey('tutorial-continue'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(96, 48),
                    ),
                    onPressed: onContinue,
                    child: Text(isLast ? 'Oyuna başla' : 'Devam'),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// How to make the first move, shown over the board until it is made.
/// Touches pass through it.
class _FirstMoveHint extends StatelessWidget {
  const _FirstMoveHint({required this.mode, required this.visible});

  final GameMode mode;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final (text, height) = switch (mode) {
      GameMode.main => (
        'Alttan bir harf seç, sonra bir sütuna dokun. '
            'Harfi sürükleyip de bırakabilirsin.',
        -0.35,
      ),
      GameMode.endless => (
        'Bir sütuna dokun: harf oraya düşer. '
            'Parmağını kaydırarak yer seç, bırakınca düşer.',
        0.15,
      ),
      GameMode.bonus => (
        'Komşu harflerin üzerinden parmağını kaydır ya da sırayla dokun, '
            'sonra Gönder.',
        -0.45,
      ),
    };
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: Align(
          alignment: Alignment(0, height),
          child: Container(
            key: const ValueKey('first-move-hint'),
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xE622264A),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: WordrisColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The buttons under the board; the main mode needs none.
class _Controls extends StatelessWidget {
  const _Controls({required this.game});

  final PrototypeGame game;

  @override
  Widget build(BuildContext context) {
    final view = game;
    final Widget content;
    switch (view) {
      case RealtimeView():
        content = Row(
          children: [
            Expanded(
              child: _PadButton(
                key: const ValueKey('steer-left'),
                icon: Icons.chevron_left_rounded,
                tooltip: 'Sola',
                onPressed: () => view.steer(-1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PadButton(
                key: const ValueKey('drop-now'),
                icon: Icons.keyboard_double_arrow_down_rounded,
                tooltip: 'Hemen bırak',
                highlighted: true,
                onPressed: view.dropNow,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PadButton(
                key: const ValueKey('steer-right'),
                icon: Icons.chevron_right_rounded,
                tooltip: 'Sağa',
                onPressed: () => view.steer(1),
              ),
            ),
          ],
        );
      case TapSelectView():
        content = _WordControls(view: view);
      default:
        return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: content,
    );
  }
}

/// Bonus mode: clear, submit (showing the word being spelled) and pass, in
/// one row of 48 point buttons.
class _WordControls extends StatelessWidget {
  const _WordControls({required this.view});

  final TapSelectView view;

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
            child: const Text('Temizle', maxLines: 1),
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
            key: const ValueKey('pass-turn'),
            onPressed: view.pass,
            style: _side,
            child: const Text('Pas', maxLines: 1),
          ),
        ),
      ],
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

/// The rules in full, behind the "?" button. Pops `true` when the player
/// asks to see the tutorial again.
class _RulesSheet extends StatelessWidget {
  const _RulesSheet({required this.mode, required this.minWordLength});

  final GameMode mode;
  final int minWordLength;

  @override
  Widget build(BuildContext context) {
    final lines = switch (mode) {
      GameMode.main => [
        'Alttaki üç harften birini seç ve bir sütuna bırak.',
        'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur.',
        'En az $minWordLength harfli bir kelime oluşunca kendiliğinden patlar.',
        'Patlamadan sonra düşen harfler yeni kelime kurarsa zincir olur; '
            'her zincir adımı puanı katlar.',
        'Art arda kelime çıkaran hamleler seri yapar.',
        'Tahta tamamen dolarsa oyun biter.',
      ],
      GameMode.endless => [
        'Harfler yukarıdan düşer. Bir sütuna dokun: harf oraya düşer.',
        'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur.',
        'En az $minWordLength harfli bir kelime oluşunca kendiliğinden patlar.',
        'Her 5 kelimede harfler biraz daha hızlı düşer.',
        'Harfin çıktığı sütun tepeye kadar dolarsa oyun biter.',
      ],
      GameMode.bonus => [
        'Birbirine değen harfleri sırayla seç; çapraz da olur.',
        'En az $minWordLength harfli kelimeyi Gönder ile onayla.',
        'Her kelimeden sonra yukarıda bekleyen harfler düşer.',
        'Kelime bulamazsan Pas de; harfler yine düşer.',
        'Bekleyen harflere yer kalmazsa oyun biter.',
      ],
    };
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          key: const ValueKey('rules-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${mode.title} · kurallar',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: WordrisColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 7, right: 10),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: WordrisColors.accent,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.35,
                          color: WordrisColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: mode != GameMode.main
                      ? const SizedBox.shrink()
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            key: const ValueKey('replay-tutorial'),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 48),
                            ),
                            onPressed: () => Navigator.of(context).pop(true),
                            child: const Text('Öğreticiyi oyna', maxLines: 1),
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('close-rules'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, 48),
                  ),
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Tamam'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GameOverCard extends StatelessWidget {
  const _GameOverCard({required this.game, required this.onRestart});

  final PrototypeGame game;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final session = game.session;
    final longest = session.longestWord;
    return ColoredBox(
      color: const Color(0xB3101226),
      child: Center(
        child: SingleChildScrollView(
          child: Container(
            key: const ValueKey('game-over'),
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
            decoration: BoxDecoration(
              color: WordrisColors.panel,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Oyun bitti',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: WordrisColors.textPrimary,
                  ),
                ),
                Text(
                  '${shownPoints(session.score)}',
                  key: const ValueKey('final-score'),
                  style: const TextStyle(
                    fontSize: 50,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    color: WordrisColors.accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${session.words.length} kelime',
                    if (longest != null) 'en uzun: $longest',
                    if (session.bestChain > 1)
                      'en iyi zincir: x${session.bestChain}',
                    if (session.bestStreak > 1)
                      'en iyi seri: x${session.bestStreak}',
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: WordrisColors.textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tohum: ${session.seed}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WordrisColors.textMuted,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const ValueKey('play-again'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(160, 48),
                  ),
                  onPressed: onRestart,
                  child: const Text(
                    'Tekrar oyna',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Ana ekrana dön'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
