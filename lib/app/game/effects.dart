import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show FontWeight, Shadow, TextStyle;

import 'package:wordris_core/wordris_core.dart' show WordAxis;

import '../theme.dart';

/// Opacity of an effect of age [t] (0..1) that fades over its last part.
double _fadeOut(double t, {double from = 0.6}) =>
    t < from ? 1.0 : (1 - (t - from) / (1 - from)).clamp(0.0, 1.0);

/// Short-lived text that rises and fades, e.g. the points a word earned.
class PopupText extends PositionComponent {
  PopupText(
    this.text, {
    required Vector2 center,
    required double fontSize,
    Color color = WordrisColors.textPrimary,
    this.lifetime = 0.9,
    this.rise = 40,
  }) : _paint = TextPaint(
         style: TextStyle(
           fontFamily: wordrisFont,
           fontWeight: FontWeight.w700,
           fontSize: fontSize,
           color: color,
           shadows: const [
             Shadow(
               color: Color(0xCC000000),
               blurRadius: 6,
               offset: Offset(0, 2),
             ),
           ],
         ),
       ),
       _start = center.clone(),
       super(position: center, anchor: Anchor.center, priority: 20);

  final String text;
  final double lifetime;
  final double rise;
  final TextPaint _paint;
  final Vector2 _start;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    final t = (_age / lifetime).clamp(0.0, 1.0);
    position.setValues(_start.x, _start.y - rise * Curves.easeOut.transform(t));
    if (t >= 1) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final opacity = _fadeOut((_age / lifetime).clamp(0.0, 1.0));
    canvas.saveLayer(
      Rect.fromCenter(center: Offset.zero, width: 600, height: 200),
      Paint()..color = Color.fromRGBO(255, 255, 255, opacity),
    );
    _paint.render(canvas, text, Vector2.zero(), anchor: Anchor.center);
    canvas.restore();
  }
}

/// A spray of small squares flying out from a point: a tile bursting, or
/// dust when a letter lands.
class Burst extends PositionComponent {
  Burst({
    required Vector2 center,
    required this.color,
    required double reach,
    int count = 8,
    this.lifetime = 0.45,
    this.particleSize = 6,
    bool upwardOnly = false,
  }) : super(position: center, priority: 15) {
    for (var i = 0; i < count; i++) {
      final angle = upwardOnly
          ? math.pi + _random.nextDouble() * math.pi
          : _random.nextDouble() * 2 * math.pi;
      final speed = reach / lifetime * (0.5 + _random.nextDouble());
      _particles.add(
        _Particle(
          Vector2(math.cos(angle), math.sin(angle)) * speed,
          0.6 + _random.nextDouble() * 0.8,
          _random.nextDouble() * math.pi,
        ),
      );
    }
    _gravity = reach / lifetime * 2.2;
  }

  // Cosmetic only, so not tied to the game's seed.
  static final _random = math.Random();

  final Color color;
  final double lifetime;
  final double particleSize;
  final List<_Particle> _particles = [];
  late final double _gravity;
  double _age = 0;

  int get particleCount => _particles.length;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    for (final particle in _particles) {
      particle.velocity.y += _gravity * dt;
      particle.offset.addScaled(particle.velocity, dt);
    }
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = color.withValues(alpha: _fadeOut(t, from: 0.3));
    for (final particle in _particles) {
      final side = particleSize * particle.scale * (1 - 0.5 * t);
      canvas
        ..save()
        ..translate(particle.offset.x, particle.offset.y)
        ..rotate(particle.spin + _age * 6)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: side, height: side),
            Radius.circular(side * 0.25),
          ),
          paint,
        )
        ..restore();
    }
  }
}

class _Particle {
  _Particle(this.velocity, this.scale, this.spin);

  final Vector2 velocity;
  final double scale;
  final double spin;
  final Vector2 offset = Vector2.zero();
}

/// The outline drawn around the cells of a word at the moment it counts.
class WordFrame extends PositionComponent {
  WordFrame({required Rect bounds, required this.cell, this.lifetime = 0.45})
    : super(
        position: Vector2(bounds.left, bounds.top),
        size: Vector2(bounds.width, bounds.height),
        priority: 12,
      );

  final double cell;
  final double lifetime;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    // Snaps on slightly oversized and settles onto the word.
    final grow =
        cell * 0.12 * (1 - Curves.easeOut.transform((t * 3).clamp(0, 1)));
    final rect = Rect.fromLTWH(0, 0, size.x, size.y).inflate(grow);
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.26));
    final opacity = _fadeOut(t, from: 0.7);
    canvas
      ..drawRRect(
        shape,
        Paint()
          ..color = WordrisColors.matched.withValues(alpha: 0.22 * opacity),
      )
      ..drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.09
          ..color = WordrisColors.textPrimary.withValues(alpha: opacity),
      );
  }
}

/// The found word written large across the board, with an arrow for the
/// direction it was read in, what it earned and, for chains and streaks, a
/// headline.
class WordBanner extends PositionComponent {
  WordBanner({
    required this.words,
    required this.points,
    required Vector2 center,
    required double cell,
    required double maxWidth,
    this.headline,
    this.lifetime = 1.1,
  }) : super(position: center, anchor: Anchor.center, priority: 30) {
    TextPaint paint(double fontSize, Color color, {double spacing = 0}) =>
        TextPaint(
          style: TextStyle(
            fontFamily: wordrisFont,
            fontWeight: FontWeight.w700,
            fontSize: fontSize,
            height: 1,
            letterSpacing: spacing,
            color: color,
          ),
        );

    // Shrink long words to fit the board.
    final available = maxWidth - cell * 1.6;
    var wordSize = cell * 0.62;
    var wordPaint = paint(wordSize, WordrisColors.textPrimary, spacing: 2);
    var widest = 0.0;
    for (final (word, _) in words) {
      widest = math.max(widest, wordPaint.getLineMetrics(word).width);
    }
    if (widest > available) {
      wordSize *= available / widest;
      widest = available;
      wordPaint = paint(wordSize, WordrisColors.textPrimary, spacing: 2);
    }
    _wordPaint = wordPaint;
    _wordSize = wordSize;
    _arrowSize = wordSize * 0.62;
    _pointsPaint = paint(cell * 0.4, WordrisColors.matched);
    _headlinePaint = paint(cell * 0.3, WordrisColors.accent, spacing: 1.5);
    _gap = cell * 0.14;

    final hasArrow = words.any((entry) => entry.$2 != WordAxis.path);
    var width = widest + (hasArrow ? _arrowSize * 1.5 : 0);
    var height = words.length * (wordSize + _gap) + cell * 0.4;
    width = math.max(width, _pointsPaint.getLineMetrics(_pointsText).width);
    if (headline != null) {
      width = math.max(width, _headlinePaint.getLineMetrics(headline!).width);
      height += cell * 0.3 + _gap;
    }
    _headlineSize = cell * 0.3;
    _pointsSize = cell * 0.4;
    size = Vector2(width + cell * 0.8, height + cell * 0.5);
  }

  /// The words that cleared together and the direction each was read in.
  final List<(String, WordAxis)> words;

  /// What the words earned, as shown to the player.
  final int points;
  final String? headline;
  final double lifetime;

  late final TextPaint _wordPaint;
  late final TextPaint _pointsPaint;
  late final TextPaint _headlinePaint;
  late final double _wordSize;
  late final double _arrowSize;
  late final double _headlineSize;
  late final double _pointsSize;
  late final double _gap;
  double _age = 0;

  String get _pointsText => '+$points';

  /// Makes room for a newer banner.
  void dismiss() {
    if (_age < lifetime - 0.12) _age = lifetime - 0.12;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    final t = (_age / 0.16).clamp(0.0, 1.0);
    scale.setAll(0.6 + 0.4 * Curves.easeOutBack.transform(t));
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final opacity = _fadeOut(t, from: 0.75);
    final bounds = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.saveLayer(
      bounds.inflate(4),
      Paint()..color = Color.fromRGBO(255, 255, 255, opacity),
    );
    final pill = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(math.min(size.y * 0.24, 26)),
    );
    canvas
      ..drawRRect(pill, Paint()..color = const Color(0xF0101226))
      ..drawRRect(
        pill,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = WordrisColors.matched,
      );

    final contentHeight =
        (headline == null ? 0 : _headlineSize + _gap) +
        words.length * (_wordSize + _gap) +
        _pointsSize;
    var y = (size.y - contentHeight) / 2;
    final middle = size.x / 2;
    if (headline != null) {
      _headlinePaint.render(
        canvas,
        headline!,
        Vector2(middle, y + _headlineSize / 2),
        anchor: Anchor.center,
      );
      y += _headlineSize + _gap;
    }
    for (final (word, axis) in words) {
      final lineY = y + _wordSize / 2;
      if (axis == WordAxis.path) {
        _wordPaint.render(
          canvas,
          word,
          Vector2(middle, lineY),
          anchor: Anchor.center,
        );
      } else {
        final wordWidth = _wordPaint.getLineMetrics(word).width;
        final left = middle - (wordWidth + _arrowSize * 1.5) / 2;
        _drawArrow(
          canvas,
          Offset(left + _arrowSize / 2, lineY),
          down: axis == WordAxis.vertical,
        );
        _wordPaint.render(
          canvas,
          word,
          Vector2(left + _arrowSize * 1.5, lineY),
          anchor: Anchor.centerLeft,
        );
      }
      y += _wordSize + _gap;
    }
    _pointsPaint.render(
      canvas,
      _pointsText,
      Vector2(middle, y + _pointsSize / 2),
      anchor: Anchor.center,
    );
    canvas.restore();
  }

  /// An arrow centred on [center], pointing right or [down].
  void _drawArrow(Canvas canvas, Offset center, {required bool down}) {
    final half = _arrowSize / 2;
    final paint = Paint()
      ..color = WordrisColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = _arrowSize * 0.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..translate(center.dx, center.dy);
    if (down) canvas.rotate(math.pi / 2);
    canvas
      ..drawLine(Offset(-half, 0), Offset(half, 0), paint)
      ..drawPath(
        Path()
          ..moveTo(half * 0.2, -half * 0.7)
          ..lineTo(half, 0)
          ..lineTo(half * 0.2, half * 0.7),
        paint,
      )
      ..restore();
  }
}
