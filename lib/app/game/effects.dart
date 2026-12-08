import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show FontWeight, Shadow, TextStyle;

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
    final paint = Paint()..color = color.withValues(alpha: _fadeOut(t, from: 0.3));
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
    final grow = cell * 0.12 * (1 - Curves.easeOut.transform((t * 3).clamp(0, 1)));
    final rect = Rect.fromLTWH(0, 0, size.x, size.y).inflate(grow);
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.26));
    final opacity = _fadeOut(t, from: 0.7);
    canvas
      ..drawRRect(
        shape,
        Paint()..color = WordrisColors.matched.withValues(alpha: 0.22 * opacity),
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

/// The found word written large across the board, with what it earned and,
/// for chains and streaks, a headline.
class WordBanner extends PositionComponent {
  WordBanner({
    required this.word,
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

    // Shrink long words (or two words at once) to fit the board.
    var wordSize = cell * 0.62;
    _wordPaint = paint(wordSize, WordrisColors.textPrimary, spacing: 2);
    final natural = _wordPaint.getLineMetrics(word).width;
    final available = maxWidth - cell * 0.8;
    if (natural > available) {
      wordSize *= available / natural;
      _wordPaint = paint(wordSize, WordrisColors.textPrimary, spacing: 2);
    }
    _pointsPaint = paint(cell * 0.4, WordrisColors.matched);
    _headlinePaint = paint(cell * 0.3, WordrisColors.accent, spacing: 1.5);

    _lines = [
      if (headline != null) (headline!, _headlinePaint, cell * 0.3),
      (word, _wordPaint, wordSize),
      ('+$points', _pointsPaint, cell * 0.4),
    ];
    final gap = cell * 0.14;
    var width = 0.0;
    var height = -gap;
    for (final (text, linePaint, lineHeight) in _lines) {
      width = math.max(width, linePaint.getLineMetrics(text).width);
      height += lineHeight + gap;
    }
    _gap = gap;
    size = Vector2(width + cell * 0.8, height + cell * 0.5);
  }

  final String word;
  final int points;
  final String? headline;
  final double lifetime;

  late TextPaint _wordPaint;
  late final TextPaint _pointsPaint;
  late final TextPaint _headlinePaint;
  late final List<(String, TextPaint, double)> _lines;
  late final double _gap;
  double _age = 0;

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
    final pill = RRect.fromRectAndRadius(bounds, Radius.circular(size.y * 0.24));
    canvas
      ..drawRRect(pill, Paint()..color = const Color(0xF0101226))
      ..drawRRect(
        pill,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = WordrisColors.matched,
      );
    var y = (size.y - (_lines.fold(0.0, (sum, l) => sum + l.$3 + _gap) - _gap)) / 2;
    for (final (text, linePaint, lineHeight) in _lines) {
      linePaint.render(
        canvas,
        text,
        Vector2(size.x / 2, y + lineHeight / 2),
        anchor: Anchor.center,
      );
      y += lineHeight + _gap;
    }
    canvas.restore();
  }
}
