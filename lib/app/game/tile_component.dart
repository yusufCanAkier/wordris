import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curve, Curves;
import 'package:flutter/painting.dart' show FontWeight, TextStyle;
import 'package:wordris_core/wordris_core.dart';

import '../theme.dart';

enum TileLook {
  /// Resting on the board.
  normal,

  /// Part of the player's current selection or the chosen tray letter.
  selected,

  /// Part of a word that is about to clear.
  matched,

  /// Still in the air: the falling letter, or rain that has been announced.
  falling,
}

/// One letter tile, drawn as a round disc with a rim beneath it. Positioned
/// by its centre so it can scale in place.
class TileComponent extends PositionComponent {
  TileComponent(this.tile, {required this.letterScore, required double cell})
    : kind = tile.kind,
      super(anchor: Anchor.center) {
    resize(cell);
  }

  final Tile tile;
  final int letterScore;

  /// What the tile is right now: ice thins and turns into a plain letter
  /// while the component stays the same.
  TileKind kind;

  TileLook look = TileLook.normal;

  /// The letter a wild letter stands for in the word it is clearing with;
  /// drawn in place of its star.
  String? standsFor;

  /// Resting size relative to a cell; animations scale around it.
  double baseScale = 1;

  /// Draws attention to the tile: it breathes and wears a bright ring. Used
  /// by the tutorial to say "this one".
  bool beckon = false;
  double _clock = 0;

  double _cell = 0;
  late TextPaint _letterPaint;
  late TextPaint _darkLetterPaint;
  late TextPaint _scorePaint;
  late TextPaint _longScorePaint;

  Vector2? _moveFrom;
  Vector2? _moveTo;
  double _moveTime = 0;
  double _moveDuration = 0;
  Curve _moveCurve = Curves.linear;

  double _popTime = -1;
  double _popDuration = 0;
  double _appearTime = -1;
  double _shakeTime = -1;
  double _bumpTime = -1;
  double? _pulseTime;

  double _whirlTime = -1;
  double _whirlDuration = 0;

  bool get isMoving => _moveTo != null;

  /// Lifts off, turns once round and settles, over [duration] seconds: a
  /// letter changing places in a mix.
  void whirl(double duration) {
    _whirlTime = 0;
    _whirlDuration = duration;
    priority = 3;
  }

  void resize(double cell) {
    _cell = cell;
    size = Vector2.all(cell);
    TextPaint paint(double fontSize, Color color) => TextPaint(
      style: TextStyle(
        fontFamily: wordrisFont,
        fontWeight: FontWeight.w900,
        fontSize: fontSize,
        height: 1,
        color: color,
      ),
    );
    _letterPaint = paint(cell * 0.5, WordrisColors.onDisc);
    _darkLetterPaint = paint(cell * 0.5, WordrisColors.ink);
    _scorePaint = paint(cell * 0.2, WordrisColors.ink);
    _longScorePaint = paint(cell * 0.15, WordrisColors.ink);
  }

  /// Glides to [target]; a move already under way is replaced.
  void moveTo(
    Vector2 target, {
    required double duration,
    Curve curve = Curves.easeIn,
  }) {
    if (duration <= 0) {
      snapTo(target);
      return;
    }
    _moveFrom = position.clone();
    _moveTo = target.clone();
    _moveTime = 0;
    _moveDuration = duration;
    _moveCurve = curve;
  }

  void snapTo(Vector2 target) {
    _moveFrom = null;
    _moveTo = null;
    position.setFrom(target);
  }

  /// Small squash when the tile lands.
  void bump() => _bumpTime = 0;

  /// A quick swell, [delay] seconds from now: the letters of a word light
  /// up one after the other.
  void pulse({double delay = 0}) => _pulseTime = -delay;

  /// Grows in from nothing, for a tile that just came into being.
  void appear() {
    _appearTime = 0;
    scale.setAll(0);
  }

  bool get isPopping => _popTime >= 0;

  void shake() => _shakeTime = 0;

  /// Bursts and removes itself.
  void pop(double duration) {
    _popTime = 0;
    _popDuration = duration;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    final target = _moveTo;
    if (target != null) {
      _moveTime += dt;
      final t = (_moveTime / _moveDuration).clamp(0.0, 1.0);
      position
        ..setFrom(_moveFrom!)
        ..lerp(target, _moveCurve.transform(t));
      if (t >= 1) {
        _moveFrom = null;
        _moveTo = null;
      }
    }

    var scaleX = baseScale;
    var scaleY = baseScale;
    if (_popTime >= 0) {
      _popTime += dt;
      final t = (_popTime / _popDuration).clamp(0.0, 1.0);
      // Swell briefly, then shrink away.
      final swell = t < 0.3
          ? 1 + 0.25 * (t / 0.3)
          : 1.25 * (1 - (t - 0.3) / 0.7);
      scaleX = scaleY = baseScale * swell;
      if (t >= 1) removeFromParent();
    } else if (_appearTime >= 0) {
      _appearTime += dt;
      final t = (_appearTime / 0.18).clamp(0.0, 1.0);
      scaleX = scaleY = baseScale * Curves.easeOutBack.transform(t);
      if (t >= 1) _appearTime = -1;
    } else if (_bumpTime >= 0) {
      _bumpTime += dt;
      final t = (_bumpTime / 0.16).clamp(0.0, 1.0);
      final squash = math.sin(t * math.pi) * 0.12;
      scaleX = baseScale * (1 + squash);
      scaleY = baseScale * (1 - squash);
      if (t >= 1) _bumpTime = -1;
    } else if (beckon) {
      scaleX = scaleY = baseScale * (1 + 0.07 * math.sin(_clock * 7));
    }
    if (_whirlTime >= 0) {
      _whirlTime += dt;
      final t = (_whirlTime / _whirlDuration).clamp(0.0, 1.0);
      final lift = 1 + 0.18 * math.sin(t * math.pi);
      scaleX *= lift;
      scaleY *= lift;
      angle = 2 * math.pi * Curves.easeInOut.transform(t);
      if (t >= 1) {
        _whirlTime = -1;
        angle = 0;
        priority = 0;
      }
    }
    var pulseTime = _pulseTime;
    if (pulseTime != null) {
      pulseTime += dt;
      _pulseTime = pulseTime;
      if (pulseTime >= 0) {
        final t = (pulseTime / 0.2).clamp(0.0, 1.0);
        final swell = 1 + 0.2 * math.sin(t * math.pi);
        scaleX *= swell;
        scaleY *= swell;
        if (t >= 1) _pulseTime = null;
      }
    }
    scale.setValues(scaleX, scaleY);

    if (_shakeTime >= 0) {
      _shakeTime += dt;
      if (_shakeTime >= 0.3) _shakeTime = -1;
    }
  }

  @override
  void render(Canvas canvas) {
    final shakeOffset = _shakeTime >= 0
        ? math.sin(_shakeTime * 60) * _cell * 0.06 * (1 - _shakeTime / 0.3)
        : 0.0;
    final lip = _cell * 0.07;
    final radius = _cell * 0.42;
    final center = Offset(_cell / 2 + shakeOffset, _cell / 2 - lip / 2);

    if (kind == TileKind.stone) {
      _renderStone(canvas, center, radius, lip);
      return;
    }

    final (face, edge) = switch (look) {
      TileLook.normal => switch (kind) {
        TileKind.ice ||
        TileKind.ice2 => (WordrisColors.ice, WordrisColors.iceEdge),
        TileKind.lock => (WordrisColors.lock, WordrisColors.lockEdge),
        TileKind.wild => (WordrisColors.wild, WordrisColors.wildEdge),
        _ => (WordrisColors.disc, WordrisColors.discEdge),
      },
      TileLook.selected => (WordrisColors.coral, WordrisColors.coralEdge),
      TileLook.matched => (WordrisColors.matched, WordrisColors.matchedEdge),
      TileLook.falling => (WordrisColors.falling, WordrisColors.fallingEdge),
    };
    // The pale discs of the obstacles and the wild letter carry dark ink.
    final pale = look == TileLook.normal && kind != TileKind.letter;

    if (beckon) {
      canvas.drawCircle(
        center.translate(0, lip / 2),
        radius + lip / 2 + _cell * 0.07,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _cell * 0.07
          ..color = WordrisColors.coral.withValues(
            alpha: 0.55 + 0.45 * math.sin(_clock * 7),
          ),
      );
    }
    canvas
      ..drawCircle(center.translate(0, lip), radius, Paint()..color = edge)
      ..drawCircle(center, radius, Paint()..color = face);

    if (kind == TileKind.wild && standsFor == null) {
      _renderStar(canvas, center);
    } else {
      (pale ? _darkLetterPaint : _letterPaint).render(
        canvas,
        standsFor ?? tile.letter,
        // The capitals sit high in their line; this centres them.
        Vector2(center.dx, center.dy + _cell * 0.035),
        anchor: Anchor.center,
      );
    }

    switch (kind) {
      case TileKind.ice:
        _renderFrost(canvas, center, radius, layers: 1);
      case TileKind.ice2:
        _renderFrost(canvas, center, radius, layers: 2);
      case TileKind.lock:
        _renderPadlock(canvas, center);
      case TileKind.letter || TileKind.stone || TileKind.wild:
        break;
    }
    _renderScore(canvas, center, edge);
  }

  /// What the letter is worth, in a small dot on the rim of the disc.
  void _renderScore(Canvas canvas, Offset center, Color colour) {
    final dot = center.translate(_cell * 0.29, _cell * 0.31);
    canvas
      ..drawCircle(dot, _cell * 0.145, Paint()..color = colour)
      ..drawCircle(dot, _cell * 0.118, Paint()..color = WordrisColors.onDisc);
    (letterScore > 9 ? _longScorePaint : _scorePaint).render(
      canvas,
      '$letterScore',
      Vector2(dot.dx, dot.dy + _cell * 0.012),
      anchor: Anchor.center,
    );
  }

  /// The face of a wild letter: a star where the letter would be.
  void _renderStar(Canvas canvas, Offset center) {
    final outer = _cell * 0.25;
    final inner = outer * 0.45;
    final path = Path();
    for (var point = 0; point < 10; point++) {
      final reach = point.isEven ? outer : inner;
      final turn = -math.pi / 2 + point * math.pi / 5;
      final x = center.dx + reach * math.cos(turn);
      final y = center.dy + reach * math.sin(turn);
      if (point == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path..close(), Paint()..color = WordrisColors.ink);
  }

  void _renderStone(Canvas canvas, Offset center, double radius, double lip) {
    canvas
      ..drawCircle(
        center.translate(0, lip),
        radius,
        Paint()..color = WordrisColors.stoneEdge,
      )
      ..drawCircle(center, radius, Paint()..color = WordrisColors.stone);
    // A crack, so a stone never reads as an empty or unlit disc.
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _cell * 0.04
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = WordrisColors.stoneEdge;
    final left = center.dx - radius;
    final top = center.dy - radius;
    final side = radius * 2;
    canvas.drawPath(
      Path()
        ..moveTo(left + side * 0.34, top + side * 0.18)
        ..lineTo(left + side * 0.48, top + side * 0.44)
        ..lineTo(left + side * 0.4, top + side * 0.62)
        ..lineTo(left + side * 0.58, top + side * 0.84)
        ..moveTo(left + side * 0.48, top + side * 0.44)
        ..lineTo(left + side * 0.74, top + side * 0.38),
      crack,
    );
  }

  /// A sheet of ice over the letter: the letter stays readable, the ring
  /// says it cannot be used yet. Double ice wears a second ring.
  void _renderFrost(
    Canvas canvas,
    Offset center,
    double radius, {
    required int layers,
  }) {
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = WordrisColors.frost.withValues(alpha: 0.2),
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _cell * 0.05
      ..color = WordrisColors.frost;
    for (var layer = 0; layer < layers; layer++) {
      canvas.drawCircle(center, radius - _cell * (0.025 + 0.085 * layer), ring);
    }
    final glint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _cell * 0.04
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xE6FFFFFF);
    // Close to the rim, clear of the widest letters.
    final corner = center.translate(-_cell * 0.31, -_cell * 0.13);
    canvas
      ..drawLine(corner, corner + Offset(_cell * 0.09, -_cell * 0.09), glint)
      ..drawLine(
        corner + Offset(_cell * 0.04, _cell * 0.06),
        corner + Offset(_cell * 0.07, _cell * 0.03),
        glint,
      );
  }

  /// A small padlock in a dot on the rim, across from the score: the letter
  /// can be used, it just has to go in a word.
  void _renderPadlock(Canvas canvas, Offset center) {
    final dot = center.translate(-_cell * 0.29, -_cell * 0.27);
    canvas.drawCircle(
      dot,
      _cell * 0.14,
      Paint()..color = WordrisColors.lockEdge,
    );
    final width = _cell * 0.14;
    final height = _cell * 0.1;
    final left = dot.dx - width / 2;
    final bottom = dot.dy + _cell * 0.075;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, bottom - height, width, height),
          Radius.circular(_cell * 0.025),
        ),
        Paint()..color = WordrisColors.onDisc,
      )
      ..drawArc(
        Rect.fromLTWH(
          left + width * 0.2,
          bottom - height - width * 0.4,
          width * 0.6,
          width * 0.8,
        ),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _cell * 0.03
          ..color = WordrisColors.onDisc,
      );
  }
}
