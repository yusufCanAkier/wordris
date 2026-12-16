import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart'
    show MaterialPageRoute, Theme, Tooltip;
import 'package:flutter/widgets.dart';

import '../l10n/texts.dart';
import '../theme.dart';
import 'glyphs.dart';

export 'glyphs.dart';

/// The game's own buttons, cards and sheets. Every screen is built from
/// these, so they all share the look of the board: round shapes that sit
/// on a darker rim and go down when pressed.

/// Opens a screen of the game.
Route<T> gameRoute<T>(WidgetBuilder builder) =>
    MaterialPageRoute<T>(builder: builder);

/// Something that can be pressed. [builder] is told while a finger is on
/// it. With no [onTap] it rests: it is drawn faded and takes no taps.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.builder,
    this.label,
    this.fade = true,
  });

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool pressed) builder;

  /// What it is, for the tooltip and for screen readers.
  final String? label;

  /// Whether it is drawn faded while it rests.
  final bool fade;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.onTap != null;
    Widget child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: live ? (_) => _set(true) : null,
      onTapUp: live ? (_) => _set(false) : null,
      onTapCancel: live ? () => _set(false) : null,
      onTap: widget.onTap,
      child: Opacity(
        opacity: live || !widget.fade ? 1 : 0.45,
        child: widget.builder(context, _down && live),
      ),
    );
    child = Semantics(button: true, enabled: live, child: child);
    final label = widget.label;
    if (label != null) child = Tooltip(message: label, child: child);
    return child;
  }
}

/// How a [Pill] is coloured.
enum PillTone {
  /// The main thing to do: the colour of the letter discs.
  primary,

  /// Another thing to do: a white card.
  plain,

  /// The second colour of the game.
  coral,

  /// Something that is right: a word that counts.
  good,

  /// Something that cannot be undone.
  danger;

  /// The face, the rim under it and what is written on it.
  (Color, Color, Color) get colors => switch (this) {
    primary => (
      WordrisColors.disc,
      WordrisColors.discEdge,
      WordrisColors.onDisc,
    ),
    plain => (WordrisColors.card, WordrisColors.cardEdge, WordrisColors.ink),
    coral => (
      WordrisColors.coral,
      WordrisColors.coralEdge,
      WordrisColors.onDisc,
    ),
    good => (
      WordrisColors.matched,
      WordrisColors.matchedEdge,
      WordrisColors.onDisc,
    ),
    danger => (
      WordrisColors.danger,
      const Color(0xFF9E2327),
      WordrisColors.onDisc,
    ),
  };
}

/// The shape of the game's buttons: a round-ended face on a darker rim,
/// which it sinks onto while pressed. Text on it takes the tone's colour.
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.onPressed,
    required this.child,
    this.tone = PillTone.primary,
    this.height = 48,
    this.minWidth = 0,
    this.expand = false,
    this.padding = 18,
    this.rim = 4,
    this.label,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final PillTone tone;

  /// The height with the rim.
  final double height;
  final double minWidth;

  /// Whether it takes all the width it is given.
  final bool expand;

  /// The room left and right of [child].
  final double padding;

  /// What it is, for the tooltip and for screen readers.
  final String? label;

  /// How much of the rim shows under the face.
  final double rim;

  @override
  Widget build(BuildContext context) {
    final (face, edge, ink) = tone.colors;
    return Pressable(
      onTap: onPressed,
      label: label,
      builder: (context, pressed) => ConstrainedBox(
        constraints: BoxConstraints(minWidth: minWidth),
        child: SizedBox(
          height: height,
          width: expand ? double.infinity : null,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: edge,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                top: pressed ? rim - 1 : 0,
                bottom: pressed ? 1 : rim,
              ),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: face,
                  shape: StadiumBorder(
                    side: tone == PillTone.plain
                        ? BorderSide(color: edge, width: 1.5)
                        : BorderSide.none,
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                    textAlign: TextAlign.center,
                    child: Center(widthFactor: 1, child: child),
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

/// A button of the game with a word on it, and perhaps a sign before the
/// word and a smaller line under it. At least 48 points high with its rim.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.detail,
    this.glyph,
    this.tone = PillTone.primary,
    this.height = 48,
    this.minWidth = 96,
    this.fontSize = 16,
    this.expand = false,
  });

  final String label;

  /// A second, smaller line: what the button costs or gives.
  final String? detail;
  final Glyph? glyph;
  final VoidCallback? onPressed;
  final PillTone tone;
  final double height;
  final double minWidth;
  final double fontSize;
  final bool expand;

  @override
  Widget build(BuildContext context) => Pill(
    onPressed: onPressed,
    tone: tone,
    height: height,
    minWidth: minWidth,
    expand: expand,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (glyph != null) ...[
          GameIcon(glyph!, size: fontSize + 4, color: tone.colors.$3),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(fontSize: fontSize),
                ),
              ),
              if (detail != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    detail!,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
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

/// A button that is only words, and perhaps a sign before them. At least
/// 48 points high.
class LinkButton extends StatelessWidget {
  const LinkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.glyph,
    this.color = WordrisColors.disc,
    this.minWidth = 0,
  });

  final String label;
  final Glyph? glyph;
  final VoidCallback? onPressed;
  final Color color;
  final double minWidth;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onPressed,
    builder: (context, pressed) => ConstrainedBox(
      constraints: BoxConstraints(minHeight: 48, minWidth: minWidth),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Opacity(
          opacity: pressed ? 0.55 : 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (glyph != null) ...[
                GameIcon(glyph!, size: 20, color: color),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A round button with a sign on it, for the top of a screen: 48 points
/// to touch, a white disc of 38 to see.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
  });

  final Glyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onPressed,
    label: tooltip,
    builder: (context, pressed) => SizedBox.square(
      dimension: 48,
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: pressed ? WordrisColors.well : WordrisColors.card,
            shape: BoxShape.circle,
            border: Border.all(color: WordrisColors.cardEdge, width: 1.5),
          ),
          child: GameIcon(glyph, size: 21, color: WordrisColors.ink),
        ),
      ),
    ),
  );
}

/// A white card with the edge of the game.
BoxDecoration cardDecoration({
  double radius = 22,
  Color color = WordrisColors.card,
  Color edge = WordrisColors.cardEdge,
  double edgeWidth = 1.5,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: edge, width: edgeWidth),
);

/// One of a few things to pick, side by side in a well; the picked one is
/// a disc-coloured pill.
class ChoicePills<T> extends StatelessWidget {
  const ChoicePills({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  /// What can be picked, with what each is called.
  final Map<T, String> choices;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    padding: const EdgeInsets.all(4),
    decoration: const ShapeDecoration(
      color: WordrisColors.well,
      shape: StadiumBorder(
        side: BorderSide(color: WordrisColors.cardEdge, width: 1.5),
      ),
    ),
    child: Row(
      children: [
        for (final MapEntry(key: value, value: name) in choices.entries)
          Expanded(
            child: Pressable(
              onTap: () => onSelected(value),
              builder: (context, pressed) => Semantics(
                selected: value == selected,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: value == selected
                        ? WordrisColors.disc
                        : const Color(0x00FFFFFF),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    name,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: value == selected
                          ? WordrisColors.onDisc
                          : WordrisColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Shown while something loads: two discs of the game circling each other.
class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = 28, this.color});

  final double size;

  /// Both discs in this colour; the game's two colours when null.
  final Color? color;

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: CustomPaint(painter: _SpinnerPainter(_turn, widget.color)),
  );
}

class _SpinnerPainter extends CustomPainter {
  _SpinnerPainter(this.turn, this.color) : super(repaint: turn);

  final Animation<double> turn;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = size.shortestSide * 0.28;
    final radius = size.shortestSide * 0.2;
    final angle = turn.value * 2 * math.pi;
    final arm = Offset(math.cos(angle), math.sin(angle)) * reach;
    canvas
      ..drawCircle(
        center + arm,
        radius,
        Paint()..color = color ?? WordrisColors.disc,
      )
      ..drawCircle(
        center - arm,
        radius,
        Paint()..color = color ?? WordrisColors.coral,
      );
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) => old.color != color;
}

TextStyle _baseText(BuildContext context) =>
    Theme.of(context).textTheme.bodyMedium!
        .copyWith(color: WordrisColors.ink, decoration: TextDecoration.none);

/// Shows a card in the middle of the screen, over a darkened game. When
/// it is not [dismissible] only its own buttons close it.
Future<T?> showGameCard<T>(
  BuildContext context, {
  bool dismissible = true,
  required WidgetBuilder builder,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: dismissible,
  barrierLabel: texts.close,
  barrierColor: WordrisColors.scrim,
  transitionDuration: const Duration(milliseconds: 180),
  transitionBuilder: (context, animation, _, child) => FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: Tween(
        begin: 0.94,
        end: 1.0,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  ),
  pageBuilder: (context, _, _) => PopScope(
    canPop: dismissible,
    child: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: DefaultTextStyle(
              style: _baseText(context),
              child: builder(context),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The card of [showGameCard]: a [title], what it means, and the buttons
/// that answer it.
class DialogCard extends StatelessWidget {
  const DialogCard({
    super.key,
    required this.title,
    this.body,
    this.content,
    this.actions = const [],
    this.centered = false,
  });

  final String title;
  final String? body;

  /// What stands under the words.
  final Widget? content;
  final List<Widget> actions;

  /// Whether the words and the buttons stand in the middle.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final align = centered ? TextAlign.center : TextAlign.start;
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: cardDecoration(radius: 26),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: align,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                height: 1.2,
              ),
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                textAlign: align,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.35,
                  color: WordrisColors.inkMuted,
                ),
              ),
            ],
            if (content != null) ...[const SizedBox(height: 16), content!],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                alignment: centered ? WrapAlignment.center : WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows a card that asks for an answer: a [title], what it means, and
/// the buttons that answer it.
Future<T?> showGameDialog<T>(
  BuildContext context, {
  Key? key,
  required String title,
  required String body,
  required List<Widget> Function(BuildContext context) actions,
}) => showGameCard<T>(
  context,
  builder: (context) =>
      DialogCard(key: key, title: title, body: body, actions: actions(context)),
);

/// Shows a card that comes up from the bottom of the screen and goes away
/// when the screen behind it is touched.
Future<T?> showGameSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: texts.close,
  barrierColor: WordrisColors.scrim,
  transitionDuration: const Duration(milliseconds: 220),
  transitionBuilder: (context, animation, _, child) => SlideTransition(
    position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
      CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    ),
    child: child,
  ),
  pageBuilder: (context, _, _) => Align(
    alignment: Alignment.bottomCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 520,
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: WordrisColors.card,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(color: WordrisColors.cardEdge, width: 1.5),
          ),
        ),
        child: DefaultTextStyle(
          style: _baseText(context),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(top: 8),
                  decoration: const ShapeDecoration(
                    color: WordrisColors.cardEdge,
                    shape: StadiumBorder(),
                  ),
                ),
                Flexible(child: builder(context)),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

_NoticeState? _notice;

/// A line at the bottom of the screen that goes away by itself. A new one
/// takes the place of the one on screen.
void showNotice(
  BuildContext context,
  String text, {
  Duration duration = const Duration(seconds: 4),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _notice?.dismiss();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Notice(text: text, entry: entry, duration: duration),
  );
  overlay.insert(entry);
}

class _Notice extends StatefulWidget {
  const _Notice({
    required this.text,
    required this.entry,
    required this.duration,
  });

  final String text;
  final OverlayEntry entry;
  final Duration duration;

  @override
  State<_Notice> createState() => _NoticeState();
}

class _NoticeState extends State<_Notice> with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  Timer? _timer;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _notice = this;
    _show.forward();
    _timer = Timer(widget.duration, _leave);
  }

  Future<void> _leave() async {
    if (_gone) return;
    await _show.reverse();
    dismiss();
  }

  /// Takes the line off the screen at once.
  void dismiss() {
    if (_gone) return;
    _gone = true;
    _timer?.cancel();
    if (_notice == this) _notice = null;
    if (mounted) widget.entry.remove();
  }

  @override
  void dispose() {
    _gone = true;
    _timer?.cancel();
    if (_notice == this) _notice = null;
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewPaddingOf(context);
    return Positioned(
      left: 16,
      right: 16,
      bottom: insets.bottom + 16,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _show,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                key: const ValueKey('notice'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: WordrisColors.ink,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    widget.text,
                    textAlign: TextAlign.center,
                    style: _baseText(context).copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: WordrisColors.onDisc,
                    ),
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

/// How far something has come: a round-ended track filled from the left.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.height = 8,
    this.color = WordrisColors.matched,
    this.track = WordrisColors.well,
  });

  /// From 0 to 1.
  final double value;
  final double height;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const ShapeBorderClipper(shape: StadiumBorder()),
    child: SizedBox(
      height: height,
      child: ColoredBox(
        color: track,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: value.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: color,
              shape: const StadiumBorder(),
            ),
          ),
        ),
      ),
    ),
  );
}
