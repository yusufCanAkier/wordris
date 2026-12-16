import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show FontWeight, TextStyle;
import 'package:wordris_core/wordris_core.dart';

import '../theme.dart';

import 'tile_component.dart';

/// Draws the grid and owns the tile components.
///
/// All tiles of a game are children of the board and use board coordinates,
/// including the ones that are not in a cell yet (tray letters below the
/// grid, announced rain above it).
class BoardComponent extends PositionComponent {
  BoardComponent({
    required this.columns,
    required this.rows,
    required this.language,
  });

  final int columns;
  final int rows;
  final Language language;

  double cell = 0;

  /// Column to emphasise, e.g. where the held letter would drop.
  int? highlightColumn;

  /// Cell to outline, e.g. where the falling letter would land.
  Cell? ghostCell;

  /// True when the stack is close to the top.
  bool danger = false;

  /// True while the eraser waits for a letter to be tapped.
  bool picking = false;

  /// Where the tutorial wants the next letter: the column glows and an
  /// arrow bobs above this cell, where the letter will land.
  Cell? beckonCell;
  double _clock = 0;

  /// Cells where the selected letter would complete a word, with the word:
  /// the guidance of the first levels. Drawn softly; it is a hint, not an
  /// instruction.
  Map<Cell, String> hintCells = const {};
  TextPaint? _hintPaint;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  final Map<int, TileComponent> _tiles = {};

  Iterable<TileComponent> get tiles => _tiles.values;

  void layout(Vector2 origin, double cellSize) {
    cell = cellSize;
    position.setFrom(origin);
    size.setValues(columns * cell, rows * cell);
    for (final tile in _tiles.values) {
      tile.resize(cell);
    }
    _hintPaint = TextPaint(
      style: TextStyle(
        fontFamily: wordrisFont,
        fontWeight: FontWeight.w900,
        fontSize: cell * 0.2,
        height: 1,
        letterSpacing: cell * 0.01,
        color: WordrisColors.matchedEdge,
      ),
    );
  }

  /// Centre of [cell] in board coordinates. Rows above 0 and below the last
  /// row are allowed.
  Vector2 centerOf(Cell cell) =>
      centerAt(cell.col.toDouble(), cell.row.toDouble());

  Vector2 centerAt(double col, double row) =>
      Vector2((col + 0.5) * cell, (row + 0.5) * cell);

  /// The column under board-local [x], or null outside the grid.
  int? columnAt(double x) {
    if (x < 0 || x >= size.x) return null;
    return (x / cell).floor().clamp(0, columns - 1);
  }

  /// The cell under board-local [point], or null outside the grid.
  ///
  /// With [reach] below 1 only the middle of each cell counts, which keeps a
  /// finger sliding diagonally from clipping the cells beside its path.
  Cell? cellAt(Vector2 point, {double reach = 1}) {
    final col = columnAt(point.x);
    if (col == null || point.y < 0 || point.y >= size.y) return null;
    final row = (point.y / cell).floor().clamp(0, rows - 1);
    final found = Cell(col, row);
    if (reach < 1 && centerOf(found).distanceTo(point) > cell * reach / 2) {
      return null;
    }
    return found;
  }

  TileComponent? tileFor(Tile tile) => _tiles[tile.id];

  /// Adds a component for [tile] centred at [center].
  TileComponent addTile(Tile tile, Vector2 center) {
    final component = TileComponent(
      tile,
      letterScore: language.scoreOf(tile.letter),
      cell: cell,
    )..position.setFrom(center);
    _tiles[tile.id] = component;
    add(component);
    return component;
  }

  /// Returns the component for [tile], creating it at [center] if needed.
  TileComponent ensureTile(Tile tile, Vector2 center) =>
      tileFor(tile) ?? addTile(tile, center);

  /// Stops tracking [tile]; the component removes itself when its pop
  /// animation ends.
  TileComponent? release(Tile tile) => _tiles.remove(tile.id);

  void removeTile(Tile tile) => release(tile)?.removeFromParent();

  @override
  void render(Canvas canvas) {
    final pad = cell * 0.12;
    final panel = RRect.fromRectAndRadius(
      Rect.fromLTWH(-pad, -pad, size.x + 2 * pad, size.y + 2 * pad),
      Radius.circular(cell * 0.5),
    );
    canvas
      ..drawRRect(panel, Paint()..color = WordrisColors.card)
      ..drawRRect(
        panel,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = WordrisColors.cardEdge,
      );
    if (picking) {
      canvas.drawRRect(
        panel,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.08
          ..color = WordrisColors.wildEdge.withValues(
            alpha: 0.6 + 0.4 * math.sin(_clock * 6),
          ),
      );
    } else if (danger) {
      canvas.drawRRect(
        panel,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.06
          ..color = WordrisColors.danger,
      );
    }

    // An empty cell is a round well that a disc covers.
    final well = Paint()..color = WordrisColors.well;
    final lit = Paint()..color = WordrisColors.wellLit;
    final radius = cell * 0.4;
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < columns; col++) {
        canvas.drawCircle(
          Offset((col + 0.5) * cell, (row + 0.5) * cell),
          radius,
          col == highlightColumn ? lit : well,
        );
      }
    }

    if (hintCells.isNotEmpty) {
      final wave = 0.5 + 0.5 * math.sin(_clock * 4);
      final glow = Paint()
        ..color = WordrisColors.matched.withValues(alpha: 0.2 + 0.16 * wave);
      for (final MapEntry(key: hint, value: word) in hintCells.entries) {
        final center = Offset((hint.col + 0.5) * cell, (hint.row + 0.5) * cell);
        canvas.drawCircle(center, radius, glow);
        _hintPaint?.render(
          canvas,
          word,
          Vector2(center.dx, center.dy),
          anchor: Anchor.center,
        );
      }
    }

    final beckon = beckonCell;
    if (beckon != null) {
      final wave = 0.5 + 0.5 * math.sin(_clock * 7);
      final inset = cell * 0.05;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            beckon.col * cell + inset,
            inset,
            cell - 2 * inset,
            size.y - 2 * inset,
          ),
          Radius.circular(cell / 2),
        ),
        Paint()
          ..color = WordrisColors.coral.withValues(alpha: 0.14 + 0.2 * wave),
      );
      final tip = Offset(
        (beckon.col + 0.5) * cell,
        beckon.row * cell + cell * (0.3 - 0.14 * wave),
      );
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(tip.dx - cell * 0.22, tip.dy - cell * 0.3)
          ..lineTo(tip.dx + cell * 0.22, tip.dy - cell * 0.3)
          ..close(),
        Paint()..color = WordrisColors.coral,
      );
    }

    final ghost = ghostCell;
    if (ghost != null) {
      canvas.drawCircle(
        Offset((ghost.col + 0.5) * cell, (ghost.row + 0.5) * cell),
        cell * 0.37,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.05
          ..color = WordrisColors.falling,
      );
    }
  }
}

/// The light ground the board and the tray lie on. The screens around the
/// canvas are still dark, so it is drawn as a sheet with round corners.
class TableComponent extends PositionComponent {
  TableComponent() : super(priority: -1);

  @override
  void render(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.x, size.y),
        const Radius.circular(24),
      ),
      Paint()..color = WordrisColors.ground,
    );
  }
}

/// The line through the selected tiles in tap-select mode. It runs beneath
/// the discs and shows between them, so the letters stay clear.
class SelectionPath extends PositionComponent {
  SelectionPath() : super(priority: -1);

  List<Vector2> points = const [];
  Color color = WordrisColors.coralEdge;
  double thickness = 8;

  @override
  void render(Canvas canvas) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (final point in points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }
}
