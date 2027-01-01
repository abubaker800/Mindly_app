import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// One bar in a [MiniBarChart].
class BarDatum {
  const BarDatum({required this.label, required this.value, this.caption});

  /// Short label under the bar, e.g. "Mon".
  final String label;
  final num value;

  /// Read by screen readers and shown for the selected bar, e.g. "1h 20m".
  final String? caption;
}

/// A small, dependency-free bar chart with rounded bars, an optional
/// reference line (a limit or goal) and tap-to-select.
class MiniBarChart extends StatelessWidget {
  const MiniBarChart({
    super.key,
    required this.data,
    this.height = 150,
    this.selected,
    this.onSelect,
    this.reference,
    this.referenceLabel,
    this.overColor = AppColors.danger,
  });

  final List<BarDatum> data;
  final double height;

  /// Index of the highlighted bar.
  final int? selected;
  final ValueChanged<int>? onSelect;

  /// Draws a dashed line at this value; bars above it use [overColor].
  final num? reference;
  final String? referenceLabel;
  final Color overColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    num maxValue = reference ?? 0;
    for (final BarDatum d in data) {
      if (d.value > maxValue) maxValue = d.value;
    }
    if (maxValue <= 0) maxValue = 1;
    final double chartHeight = height - 22;

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          if (reference != null && reference! > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 22 + chartHeight * (reference! / maxValue) - 1,
              child: Row(
                children: [
                  Expanded(child: CustomPaint(painter: _DashPainter())),
                  if (referenceLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        referenceLabel!,
                        style: text.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < data.length; i++)
                Expanded(
                  child: Semantics(
                    button: onSelect != null,
                    selected: selected == i,
                    label: '${data[i].label}: '
                        '${data[i].caption ?? data[i].value}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onSelect == null ? null : () => onSelect!(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: 0,
                              end: chartHeight * (data[i].value / maxValue),
                            ),
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeOutCubic,
                            builder: (context, h, _) => Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: h < 3 ? 3 : h,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: _colors(i),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            data[i].label,
                            style: text.labelSmall?.copyWith(
                              color: selected == i
                                  ? AppColors.deepPurple
                                  : AppColors.textSecondary,
                              fontWeight: selected == i
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Color> _colors(int i) {
    final bool over =
        reference != null && reference! > 0 && data[i].value > reference!;
    if (over) return <Color>[overColor.withValues(alpha: 0.75), overColor];
    if (selected == null || selected == i) {
      return const <Color>[AppColors.primary, AppColors.deepPurple];
    }
    return const <Color>[Color(0xFFD3CBF7), Color(0xFFBDB2F2)];
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), p);
      x += 8;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
