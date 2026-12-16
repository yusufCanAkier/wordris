import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../services/app_services.dart';
import '../services/level_repository.dart';
import '../theme.dart';
import 'bonus_screen.dart';
import 'joker_bar.dart';
import 'level_screen.dart';
import 'play_widgets.dart';

/// Loads what the map needs and opens it.
Future<void> openMap(
  BuildContext context,
  AppServices services,
  Language language,
) async {
  final index = await services.levels.index();
  if (!context.mounted) return;
  await Navigator.of(context).push(
    gameRoute<void>(
      (_) => MapScreen(services: services, language: language, index: index),
    ),
  );
}

sealed class _Node {
  const _Node();
}

class _LevelNode extends _Node {
  const _LevelNode(this.id);

  final int id;
}

class _BonusNode extends _Node {
  const _BonusNode(this.number);

  final int number;
}

/// The path through the levels, bottom to top, with a bonus round after
/// every fifth level. A level opens when the one before it is done.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.services,
    required this.language,
    required this.index,
  });

  final AppServices services;
  final Language language;
  final LevelIndex index;

  /// Height of one stop on the path.
  static const rowHeight = 88.0;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  // Where a stop sits across the screen, as a share of the width; the path
  // swings from side to side.
  static const _swing = [0.5, 0.7, 0.8, 0.7, 0.5, 0.3, 0.2, 0.3];

  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: math.max(
      0,
      (_indexOfLevel(_progress.nextLevel) - 2) * MapScreen.rowHeight,
    ),
  );
  bool _opening = false;

  ProgressStore get _progress => widget.services.progress;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Levels drawn: the open ones and a stretch of what lies ahead.
  int get _shownLevels {
    final ahead = ((_progress.nextLevel + 5) / 10).ceil() * 10;
    return math.max(20, ahead);
  }

  List<_Node> get _nodes => [
    for (var id = 1; id <= _shownLevels; id++) ...[
      _LevelNode(id),
      if (bonusAfterLevel(id) case final number?) _BonusNode(number),
    ],
  ];

  /// Position in the path of level [id]: the levels and the bonus rounds
  /// before it.
  static int _indexOfLevel(int id) =>
      id - 1 + (id - 1) ~/ GameConfig.bonusEvery;

  void _say(String message) => showNotice(context, message);

  Future<void> _tapLevel(int id) async {
    if (!_progress.isLevelOpen(id)) {
      _say('Önce Bölüm ${_progress.nextLevel} bitmeli.');
      return;
    }
    final play = await showGameSheet<bool>(
      context,
      builder: (_) => _LevelSheet(
        services: widget.services,
        language: widget.language,
        id: id,
      ),
    );
    if (play != true || !mounted || _opening) return;
    _opening = true;
    await openLevel(context, widget.services, widget.language, id);
    _opening = false;
    if (mounted) setState(() {});
  }

  Future<void> _tapBonus(int number) async {
    final played = _progress.bonus(number);
    if (played != null) {
      _say('Bu bonus oynandı: ${tierName(played.tier)}.');
      return;
    }
    if (!_progress.isBonusOpen(number)) {
      _say('Bölüm ${levelBeforeBonus(number)} bitince açılır.');
      return;
    }
    if (_opening) return;
    _opening = true;
    await openBonus(context, widget.services, widget.language, number);
    _opening = false;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final nodes = _nodes;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const BackToPrevious(tooltip: 'Ana ekrana dön'),
                      const Expanded(
                        child: Text(
                          'Harita',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: WordrisColors.ink,
                          ),
                        ),
                      ),
                      const GameIcon(
                        Glyph.star,
                        size: 22,
                        color: WordrisColors.gold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_progress.totalStars}',
                        key: const ValueKey('total-stars'),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: WordrisColors.ink,
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      JokerStockRow(jokers: widget.services.jokers),
                      const SizedBox(height: 2),
                      JokerCounters(jokers: widget.services.jokers),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    key: const ValueKey('map-path'),
                    controller: _scroll,
                    reverse: true,
                    itemExtent: MapScreen.rowHeight,
                    itemCount: nodes.length,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    itemBuilder: (context, index) {
                      double at(int i) => _swing[i % _swing.length];
                      final node = nodes[index];
                      return _PathRow(
                        position: at(index),
                        // The list runs upwards: the next stop is above.
                        above: index + 1 < nodes.length ? at(index + 1) : null,
                        below: index > 0 ? at(index - 1) : null,
                        reached: switch (node) {
                          _LevelNode(:final id) => _progress.isLevelOpen(id),
                          _BonusNode(:final number) => _progress.isBonusOpen(
                            number,
                          ),
                        },
                        child: switch (node) {
                          _LevelNode(:final id) => _LevelStop(
                            id: id,
                            kind: widget.index.kindOf(id),
                            record: _progress.level(id),
                            open: _progress.isLevelOpen(id),
                            current: id == _progress.nextLevel,
                            onTap: () => _tapLevel(id),
                          ),
                          _BonusNode(:final number) => _BonusStop(
                            number: number,
                            open: _progress.isBonusOpen(number),
                            record: _progress.bonus(number),
                            onTap: () => _tapBonus(number),
                          ),
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One stop with the stretch of path that leads to and from it.
class _PathRow extends StatelessWidget {
  const _PathRow({
    required this.position,
    required this.above,
    required this.below,
    required this.reached,
    required this.child,
  });

  final double position;
  final double? above;
  final double? below;

  /// True when the player has got this far; the path is lit up to here.
  final bool reached;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PathPainter(
        position: position,
        above: above,
        below: below,
        reached: reached,
      ),
      child: Align(alignment: Alignment(position * 2 - 1, 0), child: child),
    );
  }
}

class _PathPainter extends CustomPainter {
  const _PathPainter({
    required this.position,
    required this.above,
    required this.below,
    required this.reached,
  });

  final double position;
  final double? above;
  final double? below;
  final bool reached;

  // Stops are 72 wide and sit inside the row, so their centres stay this
  // far from its edges.
  static const _inset = 36.0;

  double _x(double share, double width) =>
      _inset + share * (width - 2 * _inset);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(_x(position, size.width), size.height / 2);
    Paint line(bool lit) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = lit ? _litPath : WordrisColors.cardEdge;
    // Each row draws its half of the way to its neighbours.
    if (above != null) {
      final edge = Offset((center.dx + _x(above!, size.width)) / 2, 0);
      canvas.drawLine(center, edge, line(false));
    }
    if (below != null) {
      final edge = Offset(
        (center.dx + _x(below!, size.width)) / 2,
        size.height,
      );
      canvas.drawLine(center, edge, line(reached));
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.position != position ||
      old.above != above ||
      old.below != below ||
      old.reached != reached;
}

/// The path as far as the player has come.
const _litPath = Color(0xFF9AA5DC);

Color _kindColor(LevelKind kind) => switch (kind) {
  LevelKind.hard => WordrisColors.hard,
  LevelKind.boss => WordrisColors.boss,
  _ => WordrisColors.disc,
};

/// A stop of the path drawn like a letter disc of the board: a round face
/// on a darker rim that shows below it.
class _StopDisc extends StatelessWidget {
  const _StopDisc({
    required this.size,
    required this.face,
    required this.rim,
    required this.child,
    this.radius,
    this.halo,
  });

  final double size;
  final Color face;
  final Color rim;
  final Widget child;

  /// The corners of a stop that is not round.
  final double? radius;

  /// The colour that glows around the stop to play next.
  final Color? halo;

  static const _lip = 4.0;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius ?? size);
    return Container(
      width: size,
      height: size + _lip,
      alignment: Alignment.topCenter,
      decoration: BoxDecoration(
        color: rim,
        borderRadius: corners,
        boxShadow: halo == null
            ? null
            : [
                BoxShadow(
                  color: halo!.withValues(alpha: 0.4),
                  blurRadius: 0,
                  spreadRadius: 5,
                ),
              ],
      ),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: face, borderRadius: corners),
        child: child,
      ),
    );
  }
}

Color _rimOf(Color face) => Color.lerp(face, const Color(0xFF000000), 0.26)!;

class _LevelStop extends StatelessWidget {
  const _LevelStop({
    required this.id,
    required this.kind,
    required this.record,
    required this.open,
    required this.current,
    required this.onTap,
  });

  final int id;
  final LevelKind kind;
  final LevelRecord? record;
  final bool open;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final special = kind == LevelKind.hard || kind == LevelKind.boss;
    // The level to play next wears the game's second colour.
    final color = current && !special ? WordrisColors.coral : _kindColor(kind);
    final size = kind == LevelKind.boss ? 58.0 : 50.0;
    final record = this.record;
    return Semantics(
      button: true,
      label: 'Bölüm $id${open ? '' : ', kilitli'}',
      child: GestureDetector(
        key: ValueKey('map-level-$id'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: MapScreen.rowHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StopDisc(
                size: size,
                face: open ? color : WordrisColors.well,
                rim: open ? _rimOf(color) : WordrisColors.cardEdge,
                halo: current ? color : null,
                child: open
                    ? Text(
                        '$id',
                        style: TextStyle(
                          fontSize: id >= 100 ? 17 : 21,
                          fontWeight: FontWeight.w900,
                          color: WordrisColors.onDisc,
                        ),
                      )
                    : GameIcon(
                        Glyph.lock,
                        size: 20,
                        color: special ? color : WordrisColors.stone,
                      ),
              ),
              const SizedBox(height: 2),
              if (record != null || (open && !current))
                StarRow(filled: record?.stars ?? 0, size: 14)
              else
                Text(
                  current
                      ? 'Oyna'
                      : special
                      ? '$id · ${kindLabel(kind)}'
                      : '$id',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: current ? FontWeight.w900 : FontWeight.w700,
                    height: 1.2,
                    color: special || current ? color : WordrisColors.inkMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BonusStop extends StatelessWidget {
  const _BonusStop({
    required this.number,
    required this.open,
    required this.record,
    required this.onTap,
  });

  final int number;
  final bool open;
  final BonusRecord? record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final record = this.record;
    final color = record != null
        ? tierColor(record.tier)
        : open
        ? WordrisColors.gold
        : WordrisColors.stone;
    final fresh = open && record == null;
    return Semantics(
      button: true,
      label: 'Bonus $number${open ? '' : ', kilitli'}',
      child: GestureDetector(
        key: ValueKey('map-bonus-$number'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: MapScreen.rowHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StopDisc(
                size: 44,
                radius: 15,
                face: fresh ? WordrisColors.gold : WordrisColors.card,
                rim: fresh
                    ? _rimOf(WordrisColors.gold)
                    : open
                    ? color
                    : WordrisColors.cardEdge,
                child: GameIcon(
                  record != null ? Glyph.medal : Glyph.gift,
                  size: 24,
                  color: fresh ? WordrisColors.onDisc : color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                record != null ? tierName(record.tier) : 'Bonus',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: open ? _rimOf(color) : WordrisColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a level asks for, shown before it is played. Pops `true` when the
/// player wants to play.
class _LevelSheet extends StatelessWidget {
  const _LevelSheet({
    required this.services,
    required this.language,
    required this.id,
  });

  final AppServices services;
  final Language language;
  final int id;

  static String _obstacleName(TileKind kind) => switch (kind) {
    TileKind.stone => 'taş',
    TileKind.ice => 'buzlu harf',
    TileKind.ice2 => 'çift katlı buz',
    TileKind.lock => 'kilitli harf',
    TileKind.letter || TileKind.wild => 'harf',
  };

  @override
  Widget build(BuildContext context) {
    final record = services.progress.level(id);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: FutureBuilder<LevelSpec>(
          future: services.levels.level(id),
          builder: (context, snapshot) {
            final level = snapshot.data;
            if (level == null) {
              return const SizedBox(
                height: 120,
                child: Center(child: Spinner()),
              );
            }
            final thresholds = level.starsFor(language.code);
            return Column(
              key: const ValueKey('level-sheet'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Bölüm $id',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: WordrisColors.ink,
                        ),
                      ),
                    ),
                    if (level.kind == LevelKind.hard ||
                        level.kind == LevelKind.boss)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _kindColor(level.kind),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          kindLabel(level.kind),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: WordrisColors.onDisc,
                          ),
                        ),
                      ),
                    if (record != null) ...[
                      const SizedBox(width: 10),
                      StarRow(filled: record.stars, size: 22),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                for (final goal in level.goals)
                  _SheetLine(
                    icon: goalIcon(goal),
                    text: goalSentence(goal, language),
                  ),
                if (level.obstacles.isNotEmpty)
                  _SheetLine(
                    icon: Glyph.blocks,
                    text: [
                      for (final group in level.obstacles)
                        '${group.count} ${_obstacleName(group.type)}',
                    ].join(', '),
                  ),
                if (level.minWordLength > 3)
                  _SheetLine(
                    icon: Glyph.alert,
                    text: 'Kelimeler en az ${level.minWordLength} harfli',
                  ),
                if (thresholds != null)
                  _SheetLine(
                    icon: Glyph.star,
                    text:
                        '3 yıldız: ${thresholds.three} hamle · '
                        '2 yıldız: ${thresholds.two} hamle'
                        '${record == null || record.bestMoves == 0 ? '' : ' · en iyin: ${record.bestMoves}'}',
                  ),
                const SizedBox(height: 4),
                JokerShelf(services: services, language: language),
                const SizedBox(height: 12),
                PillButton(
                  key: const ValueKey('start-level'),
                  label: id < services.progress.nextLevel
                      ? 'Tekrar oyna'
                      : 'Oyna',
                  glyph: Glyph.play,
                  height: 56,
                  fontSize: 18,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SheetLine extends StatelessWidget {
  const _SheetLine({required this.icon, required this.text});

  final Glyph icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GameIcon(icon, size: 20, color: WordrisColors.coral),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              height: 1.3,
              color: WordrisColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}
