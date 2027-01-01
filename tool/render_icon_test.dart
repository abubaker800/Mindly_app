// Renders Mindly's launcher icon and the floating-bubble moods from the
// real mascot painter.
//
// Run:  flutter test tool/render_icon_test.dart
// Then: sh tool/make_icons.sh
//
// Not part of the normal test suite (it lives in tool/).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/brain_mood.dart';
import 'package:mindly/widgets/brain_mascot/brain_painter.dart';
import 'package:mindly/widgets/brain_mascot/mood_visual.dart';

Future<void> _render(
  String path, {
  required bool background,
  required double brainScale,
  BrainMood mood = BrainMood.fresh,
}) async {
  const double size = 1024;
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas canvas = Canvas(rec);
  if (background) {
    const Rect r = Rect.fromLTWH(0, 0, size, size);
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF0EDFF), Color(0xFFD9D1FF)],
        ).createShader(r),
    );
  }
  final double w = size * brainScale;
  final double h = w * 0.9;
  canvas.save();
  canvas.translate((size - w) / 2, (size - h) / 2 + size * 0.02);
  BrainPainter(visual: MoodVisual.forMood(mood), t: 0.25)
      .paint(canvas, Size(w, h));
  canvas.restore();
  final ui.Image img = await rec.endRecording().toImage(size.toInt(), size.toInt());
  final ByteData? png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  testWidgets('render launcher icons', (tester) async {
    await tester.runAsync(() async {
      // Full icon (legacy launchers and the Play Store listing).
      await _render('build/icon/icon_full.png', background: true, brainScale: 0.78);
      // Adaptive-icon foreground: the brain inside the 66/108 safe zone.
      await _render('build/icon/icon_foreground.png', background: false, brainScale: 0.56);
      // The floating brain bubble (drawn natively over other apps).
      for (final BrainMood m in BrainMood.values) {
        await _render('build/icon/brain_${m.name}.png', background: false, brainScale: 0.96, mood: m);
      }
    });
  });
}
