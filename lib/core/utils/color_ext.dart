import 'package:flutter/painting.dart';

/// `withOpacity` was deprecated in newer Flutter versions. This helper works
/// on every Flutter version so the project compiles cleanly everywhere.
extension ColorOpacity on Color {
  Color opacityOf(double opacity) {
    final double clamped = opacity < 0 ? 0 : (opacity > 1 ? 1 : opacity);
    return withAlpha((clamped * 255).round());
  }
}
