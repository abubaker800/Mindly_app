import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/utils/color_ext.dart';
import 'mood_visual.dart';

/// Draws the Mindly brain in a 200 x 180 design space.
///
/// [t] is the idle-animation phase (0..1, looping every 4 seconds).
class BrainPainter extends CustomPainter {
  BrainPainter({required this.visual, required this.t});

  final MoodVisual visual;
  final double t;

  static const double designWidth = 200;
  static const double designHeight = 180;

  static const Color _ink = Color(0xFF2A2342);

  /// Brain silhouette: union of overlapping lobes, built once.
  static final Path _shape = _buildShape();

  static Path _buildShape() {
    const List<List<double>> lobes = [
      [62, 70, 30],
      [100, 54, 32],
      [138, 70, 30],
      [50, 102, 27],
      [150, 102, 27],
      [76, 124, 30],
      [124, 124, 30],
      [100, 98, 44],
    ];
    Path path = Path();
    for (final List<double> l in lobes) {
      path = Path.combine(
        PathOperation.union,
        path,
        Path()
          ..addOval(Rect.fromCircle(center: Offset(l[0], l[1]), radius: l[2])),
      );
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / designWidth;
    canvas.save();
    canvas.scale(scale);

    final double phase = t * 2 * math.pi;
    final double float = math.sin(phase) * 5;
    final double breathe = 1 + 0.012 * math.sin(phase * 2);

    _drawShadow(canvas, float);

    canvas.save();
    canvas.translate(0, float);
    canvas.translate(100, 100);
    canvas.scale(breathe);
    canvas.translate(-100, -100);
    _drawBody(canvas);
    _drawFolds(canvas);
    _drawHighlight(canvas);
    _drawFace(canvas);
    canvas.restore();

    _drawExtras(canvas, phase);
    canvas.restore();
  }

  void _drawShadow(Canvas canvas, double float) {
    final double shrink = 1 + (float / 5) * 0.08;
    final Rect rect = Rect.fromCenter(
      center: const Offset(100, 166),
      width: 96 * shrink,
      height: 11 * shrink,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..color = visual.dark.opacityOf(0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  void _drawBody(Canvas canvas) {
    final Rect bounds = _shape.getBounds();

    canvas.drawPath(
      _shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [visual.light, visual.dark],
        ).createShader(bounds),
    );

    // Soft inner shading gives the shape its 3D feel.
    canvas.save();
    canvas.clipPath(_shape);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 1.05),
          radius: 0.95,
          colors: [visual.dark.opacityOf(0.45), visual.dark.opacityOf(0)],
        ).createShader(bounds),
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.45, -0.65),
          radius: 0.75,
          colors: [Colors.white.opacityOf(0.4), Colors.white.opacityOf(0)],
        ).createShader(bounds),
    );
    canvas.restore();

    canvas.drawPath(
      _shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = visual.dark.opacityOf(0.6),
    );
  }

  void _drawFolds(Canvas canvas) {
    final Path folds = Path()
      ..moveTo(100, 56)
      ..cubicTo(95, 64, 105, 72, 100, 82)
      ..moveTo(50, 70)
      ..quadraticBezierTo(62, 62, 70, 74)
      ..moveTo(130, 74)
      ..quadraticBezierTo(138, 62, 150, 70)
      ..moveTo(36, 104)
      ..quadraticBezierTo(46, 96, 54, 106)
      ..moveTo(146, 106)
      ..quadraticBezierTo(154, 96, 164, 104)
      ..moveTo(62, 138)
      ..quadraticBezierTo(72, 130, 82, 138)
      ..moveTo(118, 138)
      ..quadraticBezierTo(128, 130, 138, 138)
      ..moveTo(78, 44)
      ..quadraticBezierTo(88, 40, 92, 48)
      ..moveTo(108, 48)
      ..quadraticBezierTo(112, 40, 122, 44);

    canvas.drawPath(
      folds,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = visual.dark.opacityOf(0.45),
    );
  }

  void _drawHighlight(Canvas canvas) {
    canvas.save();
    canvas.translate(80, 48);
    canvas.rotate(-0.5);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 30, height: 12),
      Paint()..color = Colors.white.opacityOf(0.45),
    );
    canvas.restore();
    canvas.drawCircle(
      const Offset(62, 58),
      2.6,
      Paint()..color = Colors.white.opacityOf(0.5),
    );
  }

  double _blinkWindow(double start) {
    const double duration = 0.05;
    if (t < start || t > start + duration) return 0;
    return math.sin((t - start) / duration * math.pi);
  }

  void _drawFace(Canvas canvas) {
    final double blink = math.max(_blinkWindow(0.62), _blinkWindow(0.88));
    final double open = visual.eyeOpen * (1 - blink);
    final double eyeHeight = 3 + 14 * open;

    final Paint ink = Paint()..color = _ink;
    for (final double x in const [82.0, 118.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 98), width: 11, height: eyeHeight),
          const Radius.circular(5.5),
        ),
        ink,
      );
      if (eyeHeight > 9) {
        canvas.drawCircle(
          Offset(x - 2, 98 - eyeHeight / 2 + 4),
          2.2,
          Paint()..color = Colors.white.opacityOf(0.9),
        );
      }
    }

    final Paint cheek = Paint()
      ..color = const Color(0xFFFF7FA8).opacityOf(visual.cheek);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(68, 111), width: 14, height: 8),
      cheek,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(132, 111), width: 14, height: 8),
      cheek,
    );

    final Path mouth = Path()
      ..moveTo(92, 115)
      ..quadraticBezierTo(100, 115 + 9 * visual.mouthCurve, 108, 115);
    canvas.drawPath(
      mouth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = _ink,
    );
  }

  void _drawExtras(Canvas canvas, double phase) {
    if (visual.sparkle > 0.01) {
      const List<List<double>> stars = [
        [32, 44, 9],
        [170, 54, 7],
        [40, 132, 6],
      ];
      for (int i = 0; i < stars.length; i++) {
        final double twinkle = 0.65 + 0.35 * math.sin(phase * 2 + i * 1.7);
        _drawStar(
          canvas,
          Offset(stars[i][0], stars[i][1]),
          stars[i][2] * twinkle,
          Paint()
            ..color =
                const Color(0xFFFFC857).opacityOf(visual.sparkle * twinkle),
        );
      }
    }

    if (visual.sleepy > 0.01) {
      for (int i = 0; i < 3; i++) {
        final double p = ((t * 2) + i / 3) % 1;
        final double alpha = math.sin(p * math.pi) * visual.sleepy;
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: 'z',
            style: TextStyle(
              color: const Color(0xFF7866D8).opacityOf(alpha),
              fontSize: 10 + i * 3.0,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(158 + p * 8 + i * 4, 40 - p * 26));
      }
    }

    if (visual.sweat > 0.01) {
      final double p = (t * 2) % 1;
      final double y = 82 + p * 10;
      final Path drop = Path()
        ..moveTo(172, y - 9)
        ..quadraticBezierTo(179, y + 2, 172, y + 7)
        ..quadraticBezierTo(165, y + 2, 172, y - 9)
        ..close();
      canvas.drawPath(
        drop,
        Paint()
          ..color =
              const Color(0xFF7CC8F5).opacityOf(visual.sweat * (1 - p * 0.6)),
      );
    }
  }

  void _drawStar(Canvas canvas, Offset o, double r, Paint paint) {
    final Path path = Path()
      ..moveTo(o.dx, o.dy - r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant BrainPainter oldDelegate) => true;
}
