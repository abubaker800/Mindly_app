import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/monitored_app.dart';
import '../../models/reels.dart';
import '../../providers/monitoring_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/stats_provider.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/stat_tile.dart';
import '../../widgets/charts/bar_chart.dart';
import '../../widgets/common/app_icon.dart';
import 'weekly_report_screen.dart';

/// Statistics tab (Phase 6): screen time, most-used apps, reels, tasks,
/// goals and streak over the last week, with real data only.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  /// Selected day in the charts (index into the 7 days, 6 = today).
  int _selected = 6;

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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<StatsProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final StatsProvider stats = context.watch<StatsProvider>();
    // Rebuild when tasks or reels change.
    context.watch<ProgressProvider>();
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();

    final List<DayStats> week = stats.lastDays(7);
    final List<DayStats> twoWeeks = stats.lastDays(14);
    final DayStats day = week[_selected];
    final List<DayStats> withData =
        week.where((d) => d.usageMs.isNotEmpty).toList();
    final int avgMinutes = withData.isEmpty
        ? 0
        : withData.fold(0, (s, d) => s + d.screenMinutes) ~/ withData.length;
    final int thisWeek = week.fold(0, (s, d) => s + d.screenMinutes);
    final int lastWeek =
        twoWeeks.take(7).fold(0, (s, d) => s + d.screenMinutes);
    final bool lastWeekKnown =
        twoWeeks.take(7).any((d) => d.usageMs.isNotEmpty);

    String label(DayStats d) => _weekday[d.day.weekday - 1];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: stats.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text(
              'Statistics',
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Your last 7 days. Tap a day to compare it.',
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            SectionCard(
              key: const ValueKey<String>('weekly-report-entry'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WeeklyReportScreen(),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.insights_rounded, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Weekly report',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${stats.cleanStreak}-day streak under your reel goal',
                          style: text.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!monitoring.hasApps)
              const InfoNote(
                text: 'Choose apps to monitor to see screen-time history.',
                icon: Icons.apps_rounded,
              )
            else if (stats.noAccess)
              const InfoNote(
                text: 'Usage access is off, so screen time and the reel '
                    'estimate can\'t be shown. Turn it on in Settings.',
                icon: Icons.lock_outline_rounded,
              )
            else if (stats.error != null)
              InfoNote(text: stats.error!, icon: Icons.error_outline_rounded),
            if (stats.loading && !stats.loaded)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              const SizedBox(height: 4),
              _ChartCard(
                title: 'Screen time',
                headline: formatMinutes(day.screenMinutes),
                sub: day.usageMs.isEmpty && _selected != 6
                    ? '${_dayName(day.day)} · no data from Android'
                    : '${_dayName(day.day)} · '
                        '${_compare(day.screenMinutes, avgMinutes)}',
                chart: MiniBarChart(
                  selected: _selected,
                  onSelect: (i) => setState(() => _selected = i),
                  reference: stats.dailyLimitMinutes,
                  referenceLabel: 'limit',
                  data: <BarDatum>[
                    for (final DayStats d in week)
                      BarDatum(
                        label: label(d),
                        value: d.screenMinutes,
                        caption: formatMinutes(d.screenMinutes),
                      ),
                  ],
                ),
                footer: Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'This week',
                        value: formatMinutes(thisWeek),
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        label: 'Daily average',
                        value: formatMinutes(avgMinutes),
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        label: 'vs last week',
                        value: lastWeekKnown && lastWeek > 0
                            ? _percent(thisWeek, lastWeek)
                            : '--',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _MostUsed(entries: stats.mostUsed(7), monitoring: monitoring),
              const SizedBox(height: 16),
              _ChartCard(
                title: stats.reelsMode == ReelsMode.scrolls
                    ? 'Scrolls'
                    : stats.reelsAreEstimated
                        ? 'Reels (estimated)'
                        : 'Reels',
                headline: '${day.reels}',
                sub: '${_dayName(day.day)} · goal ${stats.reelsGoal}',
                chart: MiniBarChart(
                  selected: _selected,
                  onSelect: (i) => setState(() => _selected = i),
                  reference: stats.reelsGoal,
                  referenceLabel: 'goal',
                  data: <BarDatum>[
                    for (final DayStats d in week)
                      BarDatum(label: label(d), value: d.reels),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _ChartCard(
                title: 'Completed tasks',
                headline: '${day.tasks}',
                sub: '${_dayName(day.day)} · '
                    '${day.goalReached ? 'daily goal reached' : 'daily goal not reached'}',
                chart: MiniBarChart(
                  selected: _selected,
                  onSelect: (i) => setState(() => _selected = i),
                  data: <BarDatum>[
                    for (final DayStats d in week)
                      BarDatum(label: label(d), value: d.tasks),
                  ],
                ),
                footer: Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Goals reached',
                        value: '${week.where((d) => d.goalReached).length}/7',
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        label: 'Streak',
                        value: '${stats.currentStreak}d',
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        label: 'Best streak',
                        value: '${stats.bestStreak}d',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const InfoNote(
                text: 'Screen time comes from Android\'s usage records, which '
                    'phones usually keep for about a week. Days without '
                    'records show 0.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _dayName(DateTime d) {
    final DateTime now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return 'Today';
    }
    return '${_weekday[d.weekday - 1]} ${d.day}/${d.month}';
  }

  static String _compare(int minutes, int avg) {
    if (avg == 0) return 'no average yet';
    final int diff = minutes - avg;
    if (diff.abs() < 2) return 'about your average';
    return diff > 0
        ? '${formatMinutes(diff)} above average'
        : '${formatMinutes(-diff)} below average';
  }

  static String _percent(int now, int before) {
    final int p = ((now - before) * 100 / before).round();
    return p > 0 ? '+$p%' : '$p%';
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.headline,
    required this.sub,
    required this.chart,
    this.footer,
  });

  final String title;
  final String headline;
  final String sub;
  final Widget chart;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            headline,
            style: text.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.deepPurple,
            ),
          ),
          Text(sub,
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          chart,
          if (footer != null) ...[const SizedBox(height: 14), footer!],
        ],
      ),
    );
  }
}

class _MostUsed extends StatelessWidget {
  const _MostUsed({required this.entries, required this.monitoring});

  final List<MapEntry<MonitoredApp, int>> entries;
  final MonitoringProvider monitoring;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final int top = entries.isEmpty ? 0 : entries.first.value;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Most-used apps · 7 days',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            Text(
              'No monitored apps yet.',
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            )
          else
            for (final MapEntry<MonitoredApp, int> e in entries.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    AppIcon(
                      name: e.key.name,
                      bytes: monitoring.iconFor(e.key.packageName),
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.key.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(formatMinutes(e.value),
                                  style: text.bodySmall),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: top == 0 ? 0 : e.value / top,
                              minHeight: 6,
                              backgroundColor: AppColors.lavender,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
