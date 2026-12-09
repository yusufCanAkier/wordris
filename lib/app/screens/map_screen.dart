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
    MaterialPageRoute<void>(
      builder: (_) =>
          MapScreen(services: services, language: language, index: index),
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

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _tapLevel(int id) async {
    if (!_progress.isLevelOpen(id)) {
      _say('Önce Bölüm ${_progress.nextLevel} bitmeli.');
      return;
    }
    final play = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: WordrisColors.panel,
      isScrollControlled: true,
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
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: WordrisColors.textPrimary,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.star_rounded,
                        size: 22,
                        color: WordrisColors.gold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_progress.totalStars}',
                        key: const ValueKey('total-stars'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: WordrisColors.textPrimary,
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
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = lit ? WordrisColors.slotHighlight : WordrisColors.panel;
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

Color _kindColor(LevelKind kind) => switch (kind) {
  LevelKind.hard => WordrisColors.hard,
  LevelKind.boss => WordrisColors.boss,
  _ => WordrisColors.accent,
};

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
    final color = _kindColor(kind);
    final size = kind == LevelKind.boss ? 60.0 : 52.0;
    final record = this.record;
    final special = kind == LevelKind.hard || kind == LevelKind.boss;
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
              Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: !open
                      ? WordrisColors.panel
                      : current
                      ? color
                      : WordrisColors.slot,
                  border: Border.all(
                    color: open ? color : WordrisColors.slot,
                    width: current ? 4 : 3,
                  ),
                  boxShadow: current
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.45),
                            blurRadius: 14,
                          ),
                        ]
                      : null,
                ),
                child: open
                    ? Text(
                        '$id',
                        style: TextStyle(
                          fontSize: id >= 100 ? 17 : 20,
                          fontWeight: FontWeight.w700,
                          color: current
                              ? WordrisColors.tileText
                              : WordrisColors.textPrimary,
                        ),
                      )
                    : Icon(
                        special ? Icons.lock_rounded : Icons.lock_outline,
                        size: 20,
                        color: special ? color : WordrisColors.textMuted,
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
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: special || current ? color : WordrisColors.textMuted,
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
        : WordrisColors.textMuted;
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
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: open && record == null
                      ? WordrisColors.gold
                      : WordrisColors.panel,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: open ? color : WordrisColors.slot,
                    width: 3,
                  ),
                ),
                child: Icon(
                  record != null
                      ? Icons.workspace_premium_rounded
                      : Icons.card_giftcard_rounded,
                  size: 24,
                  color: open && record == null
                      ? WordrisColors.tileText
                      : color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                record != null ? tierName(record.tier) : 'Bonus',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: color,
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: FutureBuilder<LevelSpec>(
          future: services.levels.level(id),
          builder: (context, snapshot) {
            final level = snapshot.data;
            if (level == null) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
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
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: WordrisColors.textPrimary,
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
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          kindLabel(level.kind),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: WordrisColors.tileText,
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
                    icon: Icons.grid_view_rounded,
                    text: [
                      for (final group in level.obstacles)
                        '${group.count} ${_obstacleName(group.type)}',
                    ].join(', '),
                  ),
                if (level.minWordLength > 3)
                  _SheetLine(
                    icon: Icons.priority_high_rounded,
                    text: 'Kelimeler en az ${level.minWordLength} harfli',
                  ),
                if (thresholds != null)
                  _SheetLine(
                    icon: Icons.star_rounded,
                    text:
                        '3 yıldız: ${thresholds.three} hamle · '
                        '2 yıldız: ${thresholds.two} hamle'
                        '${record == null || record.bestMoves == 0 ? '' : ' · en iyin: ${record.bestMoves}'}',
                  ),
                const SizedBox(height: 4),
                JokerShelf(services: services, language: language),
                const SizedBox(height: 12),
                FilledButton(
                  key: const ValueKey('start-level'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(
                    id < services.progress.nextLevel ? 'Tekrar oyna' : 'Oyna',
                    style: const TextStyle(fontSize: 17),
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

class _SheetLine extends StatelessWidget {
  const _SheetLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: WordrisColors.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              height: 1.3,
              color: WordrisColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}
