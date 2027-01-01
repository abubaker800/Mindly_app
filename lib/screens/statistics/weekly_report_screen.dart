import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../providers/progress_provider.dart';
import '../../providers/stats_provider.dart';
import '../../widgets/buttons/primary_button.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/section_card.dart';

/// Your week at a glance: this week against the one before, with a card you
/// can copy and send to a friend.
class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final StatsProvider stats = context.read<StatsProvider>();
      if (!stats.loaded) stats.load();
    });
  }

  static const List<String> _weekday = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final StatsProvider stats = context.watch<StatsProvider>();
    context.watch<ProgressProvider>();
    final WeeklyReport report = stats.weeklyReport();
    final DayStats? calm = report.calmestDay;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Weekly report'),
        backgroundColor: AppColors.background,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Container(
            key: const ValueKey<String>('weekly-card'),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[AppColors.primary, AppColors.deepPurple],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My Mindly week',
                  style: text.titleMedium?.copyWith(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  report.minutesSaved > 0
                      ? '${formatMinutes(report.minutesSaved)} saved'
                      : formatMinutes(report.screenMinutes),
                  style: text.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  report.minutesSaved > 0
                      ? 'less screen time than last week'
                      : 'screen time in your chosen apps',
                  style: text.bodyMedium?.copyWith(color: Colors.white70),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    _CardStat(label: 'Reels', value: '${report.reels}'),
                    _CardStat(label: 'Tasks', value: '${report.tasks}'),
                    _CardStat(
                      label: 'Under goal',
                      value: '${report.cleanDays}/7',
                    ),
                    _CardStat(
                      label: 'Streak',
                      value: '${stats.cleanStreak}d',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Compared with last week',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _CompareRow(
                  label: 'Screen time',
                  now: formatMinutes(report.screenMinutes),
                  change: report.canCompareScreenTime
                      ? _change(
                          report.screenMinutes, report.previousScreenMinutes)
                      : null,
                  lowerIsBetter: true,
                  delta: report.screenMinutes - report.previousScreenMinutes,
                ),
                _CompareRow(
                  label: 'Reels / scrolls',
                  now: '${report.reels}',
                  change: report.canCompareReels
                      ? _change(report.reels, report.previousReels)
                      : null,
                  lowerIsBetter: true,
                  delta: report.reels - report.previousReels,
                ),
                if (calm != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Calmest day: ${_weekday[calm.day.weekday - 1]} '
                      '(${calm.reels} reels)',
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Copy my week',
            icon: Icons.copy_rounded,
            onPressed: () async {
              final ScaffoldMessengerState messenger = ScaffoldMessenger.of(
                context,
              );
              await Clipboard.setData(ClipboardData(text: report.summary()));
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Copied. Paste it in any chat to share.'),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          const InfoNote(
            text:
                'A day is "under goal" when your reels or scrolls stay within '
                'your daily reels goal. The streak counts those days in a row, '
                'starting from the first day Mindly has data. Nothing leaves '
                'your phone unless you paste it somewhere yourself.',
            icon: Icons.lock_outline_rounded,
          ),
        ],
      ),
    );
  }

  static String _change(int now, int before) {
    if (before == 0) return '';
    final int p = ((now - before) * 100 / before).round();
    return p > 0 ? '+$p%' : '$p%';
  }
}

class _CardStat extends StatelessWidget {
  const _CardStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: text.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: text.bodySmall?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.label,
    required this.now,
    required this.change,
    required this.lowerIsBetter,
    required this.delta,
  });

  final String label;
  final String now;
  final String? change;
  final bool lowerIsBetter;
  final int delta;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool good = lowerIsBetter ? delta <= 0 : delta >= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: text.bodyLarge)),
          Text(now,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Text(
              change == null || change!.isEmpty ? 'no data' : change!,
              textAlign: TextAlign.end,
              style: text.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: change == null || change!.isEmpty
                    ? AppColors.textSecondary
                    : (good ? AppColors.success : AppColors.danger),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
