import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The signs of the game. Each is drawn here, on a square of 24 units, in
/// one colour: thick round strokes and a few filled shapes, to go with the
/// letter discs and the round type.
enum Glyph {
  back,
  arrowRight,
  arrowDown,
  chevronLeft,
  chevronRight,
  doubleDown,
  allWays,
  close,
  check,
  help,
  alert,
  restart,
  star,
  starOutline,
  lock,
  trophy,
  medal,
  gift,
  bolt,
  play,
  map,
  endless,
  soundOn,
  soundOff,
  vibration,
  stats,
  shield,
  ad,
  box,
  hint,
  eraser,
  sparkle,
  shuffle,
  people,
  words,
  ruler,
  blocks,
  flag,
  fire,
  neutral,
  dot,
}

/// One [Glyph] in a square of [size] points.
class GameIcon extends StatelessWidget {
  const GameIcon(this.glyph, {super.key, this.size = 24, this.color});

  final Glyph glyph;
  final double size;

  /// The colour of the text around it when null.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ??
        DefaultTextStyle.of(context).style.color ??
        const Color(0xFF22264A);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GlyphPainter(glyph, color)),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.shortestSide / 24);
    _Pen(canvas, color).draw(glyph);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

class _Pen {
  _Pen(this.canvas, Color color)
    : line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
      fill = Paint()..color = color,
      // A filled shape with its corners rounded off by a stroke.
      solid = Paint()
        ..style = PaintingStyle.fill
        ..color = color,
      soft = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = color;

  final Canvas canvas;
  final Paint line;
  final Paint fill;
  final Paint solid;
  final Paint soft;

  /// A line through [points], given as x, y, x, y…
  void path(List<double> points, {bool close = false, Paint? paint}) {
    final path = Path()..moveTo(points[0], points[1]);
    for (var i = 2; i < points.length; i += 2) {
      path.lineTo(points[i], points[i + 1]);
    }
    if (close) path.close();
    canvas.drawPath(path, paint ?? line);
  }

  /// A filled shape through [points] with rounded corners.
  void shape(List<double> points) {
    path(points, close: true, paint: solid);
    path(points, close: true, paint: soft);
  }

  void dot(double x, double y, double radius) =>
      canvas.drawCircle(Offset(x, y), radius, fill);

  void ring(double x, double y, double radius) =>
      canvas.drawCircle(Offset(x, y), radius, line);

  void box(
    double left,
    double top,
    double right,
    double bottom,
    double radius, {
    bool filled = false,
  }) => canvas.drawRRect(
    RRect.fromLTRBR(left, top, right, bottom, Radius.circular(radius)),
    filled ? fill : line,
  );

  /// Part of a circle, in degrees clockwise from three o'clock.
  void arc(double x, double y, double radius, double from, double sweep) =>
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, y), radius: radius),
        from * math.pi / 180,
        sweep * math.pi / 180,
        false,
        line,
      );

  void star(double x, double y, double outer, double inner, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final point = Offset(
        x + radius * math.cos(angle),
        y + radius * math.sin(angle),
      );
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  /// A star of four points with hollow sides.
  void twinkle(double x, double y, double radius) {
    final path = Path()
      ..moveTo(x, y - radius)
      ..quadraticBezierTo(x, y, x + radius, y)
      ..quadraticBezierTo(x, y, x, y + radius)
      ..quadraticBezierTo(x, y, x - radius, y)
      ..quadraticBezierTo(x, y, x, y - radius)
      ..close();
    canvas
      ..drawPath(path, solid)
      ..drawPath(path, soft);
  }

  void draw(Glyph glyph) {
    switch (glyph) {
      case Glyph.back:
        path([19, 12, 5, 12]);
        path([11, 6, 5, 12, 11, 18]);
      case Glyph.arrowRight:
        path([5, 12, 19, 12]);
        path([13, 6, 19, 12, 13, 18]);
      case Glyph.arrowDown:
        path([12, 5, 12, 19]);
        path([6, 13, 12, 19, 18, 13]);
      case Glyph.chevronLeft:
        path([15, 6, 9, 12, 15, 18]);
      case Glyph.chevronRight:
        path([9, 6, 15, 12, 9, 18]);
      case Glyph.doubleDown:
        path([6, 5.5, 12, 11.5, 18, 5.5]);
        path([6, 12.5, 12, 18.5, 18, 12.5]);
      case Glyph.allWays:
        path([12, 3.5, 12, 20.5]);
        path([3.5, 12, 20.5, 12]);
        path([9.5, 6, 12, 3.5, 14.5, 6]);
        path([9.5, 18, 12, 20.5, 14.5, 18]);
        path([6, 9.5, 3.5, 12, 6, 14.5]);
        path([18, 9.5, 20.5, 12, 18, 14.5]);
      case Glyph.close:
        path([6.5, 6.5, 17.5, 17.5]);
        path([17.5, 6.5, 6.5, 17.5]);
      case Glyph.check:
        ring(12, 12, 9);
        path([7.8, 12.3, 10.8, 15.3, 16.3, 9.2]);
      case Glyph.help:
        ring(12, 12, 9);
        canvas.drawPath(
          Path()
            ..moveTo(9.4, 9.7)
            ..cubicTo(9.4, 8, 10.6, 7.1, 12, 7.1)
            ..cubicTo(13.5, 7.1, 14.6, 8.1, 14.6, 9.4)
            ..cubicTo(14.6, 11.3, 12, 11.4, 12, 13.5),
          line,
        );
        dot(12, 16.7, 1.3);
      case Glyph.alert:
        path([12, 4.5, 12, 14]);
        dot(12, 18.8, 1.5);
      case Glyph.restart:
        arc(12, 12.5, 7.5, -25, 295);
        path([12, 5, 15.5, 5]);
        path([12.6, 2, 15.6, 5, 12.6, 8]);
      case Glyph.star:
        star(12, 12.8, 9.4, 4.5, solid);
        star(12, 12.8, 9.4, 4.5, soft);
      case Glyph.starOutline:
        star(12, 12.8, 9, 4.4, soft..strokeWidth = 1.9);
      case Glyph.lock:
        box(5.5, 10.5, 18.5, 20.5, 2.6, filled: true);
        canvas.drawPath(
          Path()
            ..moveTo(8.5, 10.5)
            ..lineTo(8.5, 7.5)
            ..arcToPoint(
              const Offset(15.5, 7.5),
              radius: const Radius.circular(3.5),
            )
            ..lineTo(15.5, 10.5),
          line,
        );
      case Glyph.trophy:
        final cup = Path()
          ..moveTo(7.5, 4)
          ..lineTo(16.5, 4)
          ..lineTo(16.5, 10)
          ..arcToPoint(
            const Offset(7.5, 10),
            radius: const Radius.circular(4.5),
          )
          ..close();
        canvas
          ..drawPath(cup, solid)
          ..drawPath(cup, soft);
        arc(7.5, 7.5, 3.4, 90, 180);
        arc(16.5, 7.5, 3.4, -90, 180);
        path([12, 14.5, 12, 18.5]);
        path([8.5, 19.8, 15.5, 19.8], paint: line..strokeWidth = 2.6);
      case Glyph.medal:
        shape([8.4, 15.6, 7.4, 21.4, 12, 19, 16.6, 21.4, 15.6, 15.6]);
        ring(12, 8.8, 5.5);
        dot(12, 8.8, 2.1);
      case Glyph.gift:
        box(3.5, 7.6, 11.1, 10.8, 1, filled: true);
        box(12.9, 7.6, 20.5, 10.8, 1, filled: true);
        box(5, 12.4, 11.1, 20.5, 1.2, filled: true);
        box(12.9, 12.4, 19, 20.5, 1.2, filled: true);
        canvas.drawPath(
          Path()
            ..moveTo(12, 7)
            ..cubicTo(10.5, 2.5, 6, 3.2, 7.4, 5.8)
            ..cubicTo(8.3, 7.2, 12, 7, 12, 7)
            ..cubicTo(12, 7, 15.7, 7.2, 16.6, 5.8)
            ..cubicTo(18, 3.2, 13.5, 2.5, 12, 7),
          line..strokeWidth = 1.9,
        );
      case Glyph.bolt:
        shape([
          13.6,
          2.8,
          5.8,
          13.4,
          11,
          13.4,
          10.2,
          21.2,
          18.2,
          10.2,
          12.8,
          10.2,
        ]);
      case Glyph.play:
        path([8.5, 6, 18.5, 12, 8.5, 18], close: true, paint: solid);
        path(
          [8.5, 6, 18.5, 12, 8.5, 18],
          close: true,
          paint: soft..strokeWidth = 2.6,
        );
      case Glyph.map:
        path([
          4,
          6.5,
          9.5,
          4.5,
          14.5,
          6.5,
          20,
          4.5,
          20,
          17.5,
          14.5,
          19.5,
          9.5,
          17.5,
          4,
          19.5,
        ], close: true);
        path([9.5, 4.5, 9.5, 17.5]);
        path([14.5, 6.5, 14.5, 19.5]);
      case Glyph.endless:
        canvas.drawPath(
          Path()
            ..moveTo(12, 12)
            ..cubicTo(9.5, 7.5, 3.5, 7.5, 3.5, 12)
            ..cubicTo(3.5, 16.5, 9.5, 16.5, 12, 12)
            ..cubicTo(14.5, 7.5, 20.5, 7.5, 20.5, 12)
            ..cubicTo(20.5, 16.5, 14.5, 16.5, 12, 12),
          line,
        );
      case Glyph.soundOn:
        shape([3.5, 9.5, 7.5, 9.5, 12, 5.5, 12, 18.5, 7.5, 14.5, 3.5, 14.5]);
        arc(12, 12, 4.2, -45, 90);
        arc(12, 12, 8.2, -45, 90);
      case Glyph.soundOff:
        shape([3.5, 9.5, 7.5, 9.5, 12, 5.5, 12, 18.5, 7.5, 14.5, 3.5, 14.5]);
        path([16, 9.5, 21, 14.5]);
        path([21, 9.5, 16, 14.5]);
      case Glyph.vibration:
        box(8.5, 4.5, 15.5, 19.5, 2);
        path([5.2, 9, 5.2, 15]);
        path([2.4, 10.6, 2.4, 13.4]);
        path([18.8, 9, 18.8, 15]);
        path([21.6, 10.6, 21.6, 13.4]);
      case Glyph.stats:
        final bar = line..strokeWidth = 3.6;
        path([6, 19, 6, 13.5], paint: bar);
        path([12, 19, 12, 5.5], paint: bar);
        path([18, 19, 18, 10], paint: bar);
      case Glyph.shield:
        canvas.drawPath(
          Path()
            ..moveTo(12, 3)
            ..lineTo(19, 5.6)
            ..lineTo(19, 11.5)
            ..cubicTo(19, 16, 16, 19.5, 12, 21)
            ..cubicTo(8, 19.5, 5, 16, 5, 11.5)
            ..lineTo(5, 5.6)
            ..close(),
          line,
        );
        path([8.8, 12, 11.2, 14.4, 15.3, 9.8]);
      case Glyph.ad:
        box(3.5, 5.5, 20.5, 18.5, 3.2);
        shape([10.2, 9.2, 15, 12, 10.2, 14.8]);
      case Glyph.box:
        box(3.5, 4.8, 20.5, 9, 1.4);
        box(5, 9, 19, 19.6, 1.6);
        path([10, 13.2, 14, 13.2]);
      case Glyph.hint:
        dot(12, 9.3, 6.3);
        box(9.4, 12, 14.6, 16.6, 0.6, filled: true);
        path([9.8, 19, 14.2, 19], paint: line..strokeWidth = 2);
        path([11, 21.6, 13, 21.6], paint: line..strokeWidth = 2);
      case Glyph.eraser:
        path([9, 5.5, 19.5, 5.5, 19.5, 18.5, 9, 18.5, 3.5, 12], close: true);
        path([11.6, 9.4, 16.8, 14.6]);
        path([16.8, 9.4, 11.6, 14.6]);
      case Glyph.sparkle:
        twinkle(10, 13.5, 8);
        twinkle(18.6, 6, 4);
      case Glyph.shuffle:
        canvas
          ..drawPath(
            Path()
              ..moveTo(3.5, 7)
              ..lineTo(6.5, 7)
              ..cubicTo(11, 7, 12.5, 17, 17, 17)
              ..lineTo(20.5, 17),
            line,
          )
          ..drawPath(
            Path()
              ..moveTo(3.5, 17)
              ..lineTo(6.5, 17)
              ..cubicTo(11, 17, 12.5, 7, 17, 7)
              ..lineTo(20.5, 7),
            line,
          );
        path([18, 4.5, 20.5, 7, 18, 9.5]);
        path([18, 14.5, 20.5, 17, 18, 19.5]);
      case Glyph.people:
        dot(8.2, 12, 6);
        ring(16, 12, 5);
      case Glyph.words:
        path([5.5, 19.5, 12, 4.5, 18.5, 19.5]);
        path([8.2, 14, 15.8, 14]);
      case Glyph.ruler:
        box(2.5, 8, 21.5, 16, 2.2);
        path([7, 8, 7, 11.2]);
        path([12, 8, 12, 12.4]);
        path([17, 8, 17, 11.2]);
      case Glyph.blocks:
        box(3.8, 3.8, 10.8, 10.8, 2.2, filled: true);
        box(13.2, 3.8, 20.2, 10.8, 2.2, filled: true);
        box(3.8, 13.2, 10.8, 20.2, 2.2, filled: true);
        box(13.2, 13.2, 20.2, 20.2, 2.2, filled: true);
      case Glyph.flag:
        path([6, 3.5, 6, 20.5]);
        shape([6.6, 4.8, 18.5, 4.8, 15.5, 9, 18.5, 13.2, 6.6, 13.2]);
      case Glyph.fire:
        final flame = Path()
          ..moveTo(12.4, 2.6)
          ..cubicTo(12.4, 6.5, 18, 9, 18, 14.4)
          ..cubicTo(18, 18.4, 15.3, 21.4, 12, 21.4)
          ..cubicTo(8.7, 21.4, 6, 18.4, 6, 14.4)
          ..cubicTo(6, 11.8, 7.4, 10.2, 8.6, 8.6)
          ..cubicTo(9.1, 10.6, 10, 11.3, 10.8, 11.4)
          ..cubicTo(10.2, 8.2, 10.9, 5, 12.4, 2.6)
          ..close();
        canvas
          ..drawPath(flame, solid)
          ..drawPath(flame, soft);
      case Glyph.neutral:
        ring(12, 12, 9);
        dot(8.8, 10, 1.4);
        dot(15.2, 10, 1.4);
        path([8.5, 15.2, 15.5, 15.2]);
      case Glyph.dot:
        dot(12, 12, 10);
    }
  }
}
