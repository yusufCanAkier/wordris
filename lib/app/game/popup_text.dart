import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show FontWeight, Shadow, TextStyle;

import '../theme.dart';

/// Short-lived text that rises and fades: the cleared word, its score, the
/// chain counter.
class PopupText extends PositionComponent {
  PopupText(
    this.text, {
    required Vector2 center,
    required double fontSize,
    Color color = WordrisColors.textPrimary,
    this.lifetime = 1.0,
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
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final opacity = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
    final bounds = Rect.fromCenter(
      center: Offset.zero,
      width: 600,
      height: 200,
    );
    canvas.saveLayer(
      bounds,
      Paint()..color = Color.fromRGBO(255, 255, 255, opacity),
    );
    _paint.render(canvas, text, Vector2.zero(), anchor: Anchor.center);
    canvas.restore();
  }
}
