import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/activity_log.dart';
import '../../models/rewards.dart';
import '../../models/today_progress.dart';
import '../../providers/progress_provider.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/stat_tile.dart';
import '../../widgets/charts/bar_chart.dart';

/// Phase 6: coins, streak, daily goal, this week's tasks and badges.
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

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
    final ProgressProvider progress = context.watch<ProgressProvider>();
    final TodayProgress today = progress.today;
    final ActivityLog log = progress.log;
    final List<Achievement> badges = Achievement.all(log);
    final int earned = badges.where((b) => b.earned).length;

    final DateTime now = DateTime.now();
    final List<DateTime> week = <DateTime>[
      for (int i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
    ];
    final int weekTasks = week.fold(0, (s, d) => s + log.dayOf(d).tasks.length);
    final int weekGoals = week.where((d) => log.dayOf(d).goalReached).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Rewards'),
        backgroundColor: AppColors.background,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          SectionCard(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.deepPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            child: Row(
              children: [
                const Icon(Icons.toll_rounded, color: Colors.white, size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${today.coins} coins',
                        style: text.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '+${today.coinsToday} today · '
                        '${today.streakDays}-day streak',
                        style: text.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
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
                  'Daily goal',
                  style:
                      text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Complete ${Rewards.dailyGoalTasks} tasks today for '
                  '+${Rewards.dailyGoalBonus} bonus coins.',
                  style:
                      text.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                _GoalBar(
                    done: today.tasksCompleted, goal: Rewards.dailyGoalTasks),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This week',
                  style:
                      text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                MiniBarChart(
                  height: 120,
                  selected: 6,
                  data: <BarDatum>[
                    for (final DateTime d in week)
                      BarDatum(
                        label: _weekday[d.weekday - 1],
                        value: log.dayOf(d).tasks.length,
                        caption: '${log.dayOf(d).tasks.length} tasks',
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: StatTile(label: 'Tasks', value: '$weekTasks')),
                    Expanded(
                      child:
                          StatTile(label: 'Goals reached', value: '$weekGoals'),
                    ),
                    Expanded(
                      child: StatTile(
                        label: 'Best streak',
                        value: '${Rewards.bestStreak(log)}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Badges · $earned of ${badges.length}',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          // Two columns whose tiles grow with their text (large fonts too).
          LayoutBuilder(
            builder: (context, box) {
              final double w = (box.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final Achievement b in badges)
                    SizedBox(width: w, child: _BadgeTile(badge: b)),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Verified tasks (steps and timers) earn more coins than '
            'self-reported ones, which earn coins up to '
            '${Rewards.selfReportedCoinCap} times a day.',
            style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _GoalBar extends StatelessWidget {
  const _GoalBar({required this.done, required this.goal});

  final int done;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final bool reached = done >= goal;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (done / goal).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: AppColors.lavender,
              color: reached ? AppColors.success : AppColors.primary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          reached ? 'Done!' : '${done.clamp(0, goal)} / $goal',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: reached ? AppColors.success : AppColors.deepPurple,
              ),
        ),
      ],
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});

  final Achievement badge;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Semantics(
        label: '${badge.title}, ${badge.earned ? 'earned' : 'not earned yet'}. '
            '${badge.description}',
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: badge.progress,
                      strokeWidth: 4,
                      backgroundColor: AppColors.lavender,
                      color:
                          badge.earned ? AppColors.success : AppColors.primary,
                    ),
                    Icon(
                      badge.icon,
                      color: badge.earned
                          ? AppColors.deepPurple
                          : AppColors.textSecondary.withValues(alpha: 0.6),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                badge.title,
                textAlign: TextAlign.center,
                style: text.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: badge.earned
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                badge.description,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
