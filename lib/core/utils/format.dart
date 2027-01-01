/// Formats minutes as `45m`, `1h` or `1h 30m`.
String formatMinutes(int minutes) {
  if (minutes < 60) return '${minutes}m';
  final int h = minutes ~/ 60;
  final int m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// Greeting for a local hour of day (0-23).
String greetingForHour(int hour) {
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

/// Clamps a double into the 0..1 range.
double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);
