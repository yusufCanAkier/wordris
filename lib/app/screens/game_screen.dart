import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../game/prototype_game.dart';
import '../game/realtime_view.dart';
import '../game/tap_select_view.dart';
import '../game/turn_based_view.dart';
import '../mechanic.dart';
import '../theme.dart';

/// Hosts one game of the chosen mechanic: score bar, the Flame board, the
/// mechanic's buttons and the game-over card.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.mechanic,
    required this.language,
    required this.dictionary,
    this.seed,
  });

  final Mechanic mechanic;
  final Language language;
  final Dictionary dictionary;

  /// Fixes the letter sequence of the first game; later games are random.
  final int? seed;

  @override
  State<GameScreen> createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen> {
  late PrototypeGame game;

  @override
  void initState() {
    super.initState();
    game = _newGame(widget.seed);
  }

  PrototypeGame _newGame(int? seed) {
    final gameSeed = seed ?? math.Random().nextInt(0x7FFFFFFF);
    return switch (widget.mechanic) {
      Mechanic.turnBased => TurnBasedView(
        TurnBasedGame(
          language: widget.language,
          dictionary: widget.dictionary,
          seed: gameSeed,
        ),
      ),
      Mechanic.realtime => RealtimeView(
        RealtimeGame(
          language: widget.language,
          dictionary: widget.dictionary,
          seed: gameSeed,
        ),
      ),
      Mechanic.tapSelect => TapSelectView(
        TapSelectGame(
          language: widget.language,
          dictionary: widget.dictionary,
          seed: gameSeed,
        ),
      ),
    };
  }

  void _restart() => setState(() => game = _newGame(null));

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final view = game;
    if (event is KeyUpEvent) return KeyEventResult.ignored;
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
      body: SafeArea(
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
                    _TopBar(mechanic: widget.mechanic, onRestart: _restart),
                    _ScoreBar(game: game, language: widget.language),
                    _Hint(
                      mechanic: widget.mechanic,
                      visible: !game.hasInteracted,
                    ),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _BoardArea(game: game),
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

class _TopBar extends StatelessWidget {
  const _TopBar({required this.mechanic, required this.onRestart});

  final Mechanic mechanic;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Mekanik seçimine dön',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          Expanded(
            child: Text(
              '${mechanic.badge} · ${mechanic.title}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: WordrisColors.textPrimary,
              ),
            ),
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

class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.game, required this.language});

  final PrototypeGame game;
  final Language language;

  @override
  Widget build(BuildContext context) {
    final session = game.session;
    final lastWord = game.lastWord;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _Stat(label: 'PUAN', value: '${game.displayedScore}', large: true),
          const SizedBox(width: 22),
          _Stat(label: 'KELİME', value: '${session.words.length}'),
          const SizedBox(width: 22),
          if (session is RealtimeGame)
            _Stat(label: 'HIZ', value: '${session.level + 1}')
          else if (session is! TapSelectGame)
            _Stat(
              label: 'EN İYİ ZİNCİR',
              value: session.bestChain > 1 ? 'x${session.bestChain}' : '-',
            ),
          Expanded(
            child: lastWord == null
                ? const SizedBox.shrink()
                : _Stat(
                    label: 'SON KELİME',
                    value: '$lastWord +${game.lastWordScore}',
                    alignEnd: true,
                  ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.large = false,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool large;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            color: WordrisColors.textMuted,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: large ? 30 : 17,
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

class _Hint extends StatelessWidget {
  const _Hint({required this.mechanic, required this.visible});

  final Mechanic mechanic;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 400),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 2),
        child: SizedBox(
          height: 36,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              mechanic.hint,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.25,
                color: WordrisColors.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The buttons under the board; each mechanic has its own set.
class _Controls extends StatelessWidget {
  const _Controls({required this.game});

  final PrototypeGame game;

  @override
  Widget build(BuildContext context) {
    final view = game;
    final Widget content = switch (view) {
      RealtimeView() => Row(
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
      ),
      TapSelectView() => _WordControls(view: view),
      _ => const SizedBox.shrink(),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: content,
    );
  }
}

class _WordControls extends StatelessWidget {
  const _WordControls({required this.view});

  final TapSelectView view;

  static final _compact = OutlinedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 6),
  );

  @override
  Widget build(BuildContext context) {
    final game = view.game;
    final word = game.currentWord;
    final isWord = game.isCurrentWordValid;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 40,
          child: Center(
            child: Text(
              word.isEmpty
                  ? 'Harf seç'
                  : (isWord ? '$word  +${game.currentWordScore}' : word),
              key: const ValueKey('current-word'),
              style: TextStyle(
                fontSize: word.isEmpty ? 15 : 26,
                fontWeight: FontWeight.w700,
                letterSpacing: word.isEmpty ? 0 : 2,
                color: word.isEmpty
                    ? WordrisColors.textMuted
                    : (isWord
                          ? WordrisColors.matched
                          : WordrisColors.textPrimary),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: OutlinedButton(
                key: const ValueKey('clear-word'),
                onPressed: word.isEmpty ? null : view.clearSelection,
                style: _compact,
                child: const Text('Temizle', maxLines: 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 4,
              child: FilledButton(
                key: const ValueKey('submit-word'),
                onPressed: word.isEmpty ? null : view.submit,
                style: FilledButton.styleFrom(
                  backgroundColor: isWord ? WordrisColors.matched : null,
                  foregroundColor: isWord ? WordrisColors.tileText : null,
                ),
                child: const Text('Gönder'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: OutlinedButton(
                key: const ValueKey('pass-turn'),
                onPressed: view.pass,
                style: _compact,
                child: const Text('Pas', maxLines: 1),
              ),
            ),
          ],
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
    return Tooltip(
      message: tooltip,
      child: Material(
        color: highlighted ? WordrisColors.accent : WordrisColors.panel,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // Fires on contact: in a falling game the release is too late.
          onTapDown: (_) => onPressed(),
          child: SizedBox(
            height: 56,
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
        child: Container(
          key: const ValueKey('game-over'),
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(22),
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
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: WordrisColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${session.score}',
                style: const TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  color: WordrisColors.accent,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  '${session.words.length} kelime',
                  if (longest != null) 'en uzun: $longest',
                  if (session.bestChain > 1)
                    'en iyi zincir: x${session.bestChain}',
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
              const SizedBox(height: 18),
              FilledButton(
                key: const ValueKey('play-again'),
                onPressed: onRestart,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  child: Text('Tekrar oyna', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Başka mekanik dene'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
