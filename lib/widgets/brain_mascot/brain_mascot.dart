import 'package:flutter/material.dart';

import '../../models/brain_mood.dart';
import 'brain_painter.dart';
import 'mood_visual.dart';

/// The Mindly brain mascot: idle float, blinking and smooth mood changes.
///
/// This is a vector placeholder drawn in code. A final 3D asset (PNG/Lottie)
/// can replace the painter later without touching any screen, because every
/// screen only uses `BrainMascot(mood: ...)`.
class BrainMascot extends StatefulWidget {
  const BrainMascot({super.key, required this.mood, this.size = 200});

  final BrainMood mood;

  /// Width in logical pixels. Height is 90% of this.
  final double size;

  @override
  State<BrainMascot> createState() => _BrainMascotState();
}

class _BrainMascotState extends State<BrainMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "reduce motion" setting.
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Mindly brain mascot, feeling ${widget.mood.label.toLowerCase()}',
      image: true,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: TweenAnimationBuilder<MoodVisual>(
            tween: MoodVisualTween(end: MoodVisual.forMood(widget.mood)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeInOut,
            builder: (context, visual, _) {
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    size: Size(widget.size, widget.size * 0.9),
                    painter: BrainPainter(visual: visual, t: _controller.value),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
