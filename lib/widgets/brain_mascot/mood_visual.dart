import 'package:flutter/material.dart';

import '../../models/brain_mood.dart';

/// Everything the painter needs to draw one mood. All fields can be blended,
/// which gives smooth transitions between moods.
@immutable
class MoodVisual {
  const MoodVisual({
    required this.light,
    required this.dark,
    required this.eyeOpen,
    required this.mouthCurve,
    required this.cheek,
    required this.sparkle,
    required this.sleepy,
    required this.sweat,
  });

  final Color light;
  final Color dark;

  /// 0 = eyes shut, 1 = wide open.
  final double eyeOpen;

  /// -1 = frown, 0 = neutral, 1 = big smile.
  final double mouthCurve;
  final double cheek;
  final double sparkle;
  final double sleepy;
  final double sweat;

  static MoodVisual forMood(BrainMood mood) {
    return switch (mood) {
      BrainMood.fresh => const MoodVisual(
          light: Color(0xFFFFA9D9),
          dark: Color(0xFFB07CF2),
          eyeOpen: 1,
          mouthCurve: 1,
          cheek: 0.55,
          sparkle: 1,
          sleepy: 0,
          sweat: 0,
        ),
      BrainMood.normal => const MoodVisual(
          light: Color(0xFFF2B8D4),
          dark: Color(0xFFC39BD9),
          eyeOpen: 0.85,
          mouthCurve: 0.3,
          cheek: 0.3,
          sparkle: 0,
          sleepy: 0,
          sweat: 0,
        ),
      BrainMood.tired => const MoodVisual(
          light: Color(0xFFDDB9CB),
          dark: Color(0xFFA990BA),
          eyeOpen: 0.45,
          mouthCurve: 0,
          cheek: 0.15,
          sparkle: 0,
          sleepy: 1,
          sweat: 0,
        ),
      BrainMood.exhausted => const MoodVisual(
          light: Color(0xFFC3B7C0),
          dark: Color(0xFF8E8499),
          eyeOpen: 0.28,
          mouthCurve: -0.7,
          cheek: 0,
          sparkle: 0,
          sleepy: 0,
          sweat: 1,
        ),
    };
  }

  static double _mix(double a, double b, double t) => a + (b - a) * t;

  static MoodVisual lerp(MoodVisual a, MoodVisual b, double t) {
    return MoodVisual(
      light: Color.lerp(a.light, b.light, t)!,
      dark: Color.lerp(a.dark, b.dark, t)!,
      eyeOpen: _mix(a.eyeOpen, b.eyeOpen, t),
      mouthCurve: _mix(a.mouthCurve, b.mouthCurve, t),
      cheek: _mix(a.cheek, b.cheek, t),
      sparkle: _mix(a.sparkle, b.sparkle, t),
      sleepy: _mix(a.sleepy, b.sleepy, t),
      sweat: _mix(a.sweat, b.sweat, t),
    );
  }
}

/// Tween that blends two [MoodVisual]s.
class MoodVisualTween extends Tween<MoodVisual> {
  MoodVisualTween({super.begin, super.end});

  @override
  MoodVisual lerp(double t) => MoodVisual.lerp(begin!, end!, t);
}
