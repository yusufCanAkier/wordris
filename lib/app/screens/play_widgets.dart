import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../feedback/game_feedback.dart';
import '../game/prototype_game.dart';
import '../kit/kit.dart';
import '../l10n/texts.dart';
import '../theme.dart';

export '../kit/kit.dart';

/// What the play screens share: the frame around the board, the numbers in
/// the header, the cards that lie over the board.

/// The page of one game: a header row, a strip of standing information, the
/// board with whatever lies over it, and the mode's buttons.
class PlayFrame extends StatelessWidget {
  const PlayFrame({
    super.key,
    required this.game,
    required this.feedback,
    required this.header,
    required this.strips,
    required this.overlays,
    this.controls,
    this.onKey,
    this.refresh,
  });

  final PrototypeGame game;
  final GameFeedback feedback;

  /// What else the screen shows that can change while the game stands
  /// still: whether an ad is ready.
  final Listenable? refresh;

  /// Built anew whenever the game reports a change.
  final WidgetBuilder header;
  final List<Widget> Function(BuildContext context) strips;
  final List<Widget> Function(BuildContext context) overlays;
  final WidgetBuilder? controls;
  final KeyEventResult Function(KeyEvent event)? onKey;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Listener(
        onPointerDown: (_) => feedback.userActed(),
        child: SafeArea(
          child: Focus(
            autofocus: true,
            onKeyEvent: (_, event) {
              if (event is KeyUpEvent) return KeyEventResult.ignored;
              feedback.userActed();
              return onKey?.call(event) ?? KeyEventResult.ignored;
            },
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListenableBuilder(
                  listenable: Listenable.merge([game.revision, ?refresh]),
                  builder: (context, _) => Column(
                    children: [
                      SizedBox(height: 48, child: header(context)),
                      ...strips(context),
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            BoardArea(game: game),
                            ...overlays(context),
                          ],
                        ),
                      ),
                      if (controls != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                          child: controls!(context),
                        ),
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
class BoardArea extends StatelessWidget {
  const BoardArea({super.key, required this.game});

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

class BackToPrevious extends StatelessWidget {
  const BackToPrevious({super.key, this.tooltip});

  /// Where it leads; "back" when not given.
  final String? tooltip;

  @override
  Widget build(BuildContext context) => RoundButton(
    key: const ValueKey('leave-game'),
    glyph: Glyph.back,
    tooltip: tooltip ?? texts.back,
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

/// One number of the header with its label above it.
class Stat extends StatelessWidget {
  const Stat({
    super.key,
    required this.label,
    required this.value,
    this.large = false,
    this.color,
  });

  final String label;
  final String value;
  final bool large;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
              height: 1.1,
              color: WordrisColors.inkMuted,
            ),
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
              fontWeight: FontWeight.w900,
              height: 1.15,
              color: color ?? (large ? WordrisColors.disc : WordrisColors.ink),
            ),
          ),
        ),
      ],
    );
  }
}

const stripStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  height: 1.1,
  color: WordrisColors.inkMuted,
);

/// Always on screen: which way words read and how short they may be.
class RulesStrip extends StatelessWidget {
  const RulesStrip({
    super.key,
    required this.minWordLength,
    this.freeDirection = false,
    this.trailing,
  });

  final int minWordLength;

  /// The bonus rounds: letters join in any direction.
  final bool freeDirection;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    Widget direction(Glyph icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GameIcon(icon, size: 15, color: WordrisColors.coral),
        const SizedBox(width: 3),
        Text(text, style: stripStyle),
      ],
    );
    const gap = SizedBox(width: 12);
    final minimum = Text(
      texts.minLetters(minWordLength),
      style: minWordLength > 3
          ? stripStyle.copyWith(color: WordrisColors.coral)
          : stripStyle,
    );
    return SizedBox(
      key: const ValueKey('rules-strip'),
      height: 22,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (freeDirection)
                direction(Glyph.allWays, texts.anyDirection)
              else ...[
                direction(Glyph.arrowRight, texts.leftToRight),
                gap,
                direction(Glyph.arrowDown, texts.topToBottom),
              ],
              gap,
              minimum,
              if (trailing != null) ...[gap, trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A card at the top of the board that says something and may ask for a
/// tap: a lesson, a step of a walk-through.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.text,
    this.progress,
    this.actions = const [],
  });

  final String text;

  /// "1 / 3", for cards that come in a row.
  final String? progress;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // A lone button sits beside the words, which keeps the card off the
    // board; a row of buttons goes under them.
    final beside = progress == null && actions.length == 1;
    final words = Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Text(
        text,
        key: const ValueKey('note-text'),
        style: const TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          height: 1.3,
          color: WordrisColors.ink,
        ),
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        padding: EdgeInsets.fromLTRB(
          14,
          10,
          6,
          actions.isEmpty || beside ? 10 : 6,
        ),
        decoration: cardDecoration(
          radius: 20,
          edge: WordrisColors.coral,
          edgeWidth: 2,
        ),
        child: beside
            ? Row(
                children: [
                  Expanded(child: words),
                  ...actions,
                  const SizedBox(width: 6),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  words,
                  if (actions.isNotEmpty)
                    Row(
                      children: [
                        if (progress != null)
                          Text(
                            progress!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: WordrisColors.inkMuted,
                            ),
                          ),
                        const Spacer(),
                        ...actions,
                        const SizedBox(width: 6),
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
class FirstMoveHint extends StatelessWidget {
  const FirstMoveHint({
    super.key,
    required this.text,
    required this.visible,
    this.height = -0.35,
  });

  final String text;
  final bool visible;

  /// Where on the board it sits: -1 is the top, 1 the bottom.
  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: Align(
          alignment: Alignment(0, height),
          child: Container(
            key: const ValueKey('first-move-hint'),
            margin: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xE622264A),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.3,
                color: WordrisColors.onDisc,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The card that lies over a finished game. Scrolls when the board area is
/// too short for it.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: WordrisColors.scrim,
      child: Center(
        child: SingleChildScrollView(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            decoration: cardDecoration(radius: 28),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }
}

class ResultTitle extends StatelessWidget {
  const ResultTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w900,
      color: WordrisColors.ink,
    ),
  );
}

class ResultNote extends StatelessWidget {
  const ResultNote(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 14,
        height: 1.3,
        color: color ?? WordrisColors.inkMuted,
      ),
    ),
  );
}

/// A line on a result card that announces something newly opened.
class UnlockNote extends StatelessWidget {
  const UnlockNote({super.key, required this.icon, required this.text});

  final Glyph icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: WordrisColors.well,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GameIcon(icon, size: 20, color: WordrisColors.coral),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: WordrisColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The main button of a card: at least 48 points high.
class CardButton extends StatelessWidget {
  const CardButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.detail,
    this.primary = true,
  });

  final String label;

  /// A second, smaller line: what the button costs or gives.
  final String? detail;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: PillButton(
      label: label,
      detail: detail,
      onPressed: onPressed,
      tone: primary ? PillTone.primary : PillTone.plain,
      height: 52,
      minWidth: 200,
    ),
  );
}

class CardLink extends StatelessWidget {
  const CardLink({super.key, required this.label, required this.onPressed});

  /// Null while the link rests.

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) =>
      LinkButton(label: label, onPressed: onPressed);
}

void showAdFailed(BuildContext context) => showNotice(context, texts.adFailed);

/// The rules in full, behind the "?" button.
Future<void> showRulesSheet(
  BuildContext context, {
  required PrototypeGame game,
  required String title,
  required List<String> lines,
}) async {
  game.pauseEngine();
  await showGameSheet<void>(
    context,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          key: const ValueKey('rules-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: WordrisColors.ink,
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
                      child: GameIcon(
                        Glyph.dot,
                        size: 6,
                        color: WordrisColors.coral,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.35,
                          color: WordrisColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: PillButton(
                key: const ValueKey('close-rules'),
                label: texts.ok,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  game.resumeEngine();
}

/// Three stars, [filled] of them lit.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.filled, this.size = 16});

  final int filled;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var star = 1; star <= 3; star++)
        GameIcon(
          star <= filled ? Glyph.star : Glyph.starOutline,
          size: size,
          color: star <= filled ? WordrisColors.gold : WordrisColors.stone,
        ),
    ],
  );
}
