import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/app_settings.dart';
import '../../models/brain_mood.dart';
import '../../models/task_category.dart';
import '../../models/monitored_app.dart';
import '../../models/reels.dart';
import '../../models/rewards.dart';
import '../../models/today_progress.dart';
import '../../models/guard_status.dart';
import '../../providers/guard_provider.dart';
import '../../providers/monitoring_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/unlock_task_provider.dart';
import '../../widgets/brain_mascot/brain_mascot.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/stat_tile.dart';
import '../../widgets/cards/usage_access_card.dart';
import '../../widgets/common/app_icon.dart';
import '../app_management/app_selection_screen.dart';
import '../app_management/limits_screen.dart';
import '../app_management/manage_apps_screen.dart';
import '../restriction/limit_guard_screen.dart';
import '../restriction/unlock_task_screen.dart';
import '../rewards/rewards_screen.dart';
import '../settings/reels_settings_screen.dart';
import '../settings/scroll_counter_consent.dart';
import '../../core/constants/features.dart';

/// Home tab. Every number comes from real app state. Where nothing is tracked
/// yet the card says so instead of showing made-up values.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onNavigate});

  /// Switches the bottom-navigation tab (1 Tasks, 2 Stats, 3 Settings).
  final ValueChanged<int> onNavigate;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  /// Mood chosen by tapping the brain. `null` means "use the real mood".
  BrainMood? _preview;

  void _cyclePreview(BrainMood actual) {
    final BrainMood current = _preview ?? actual;
    final int next = (current.index + 1) % BrainMood.values.length;
    setState(() => _preview = BrainMood.values[next]);
  }

  @override
  Widget build(BuildContext context) {
    final AppSettings settings = context.watch<SettingsProvider>().settings;
    final TodayProgress today = context.watch<ProgressProvider>().today;

    final BrainMood actualMood = today.mood;
    final BrainMood mood = _preview ?? actualMood;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          _Header(
            name: settings.userName.trim(),
            onSettings: () => widget.onNavigate(3),
          ),
          const _RunningTaskBanner(),
          const SizedBox(height: 20),
          _BrainCard(
            mood: mood,
            energy: today.energy,
            previewing: _preview != null,
            onTapBrain: () => _cyclePreview(actualMood),
            onReset: () => setState(() => _preview = null),
          ),
          const _BubblePrompt(),
          const SizedBox(height: 16),
          _ScreenTimeCard(settings: settings),
          const SizedBox(height: 16),
          _ReelsCard(settings: settings, today: today),
          const SizedBox(height: 16),
          const _AppsCard(),
          const _LimitGuardPrompt(),
          const SizedBox(height: 16),
          _ProductivityCard(settings: settings, today: today),
          const SizedBox(height: 16),
          _QuickActions(onNavigate: widget.onNavigate),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.onSettings});

  final String name;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String greeting = greetingForHour(DateTime.now().hour);

    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.deepPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(Icons.psychology_rounded, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppConstants.appName,
                style: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.deepPurple,
                ),
              ),
              Text(
                name.isEmpty ? greeting : '$greeting, $name',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Settings',
          onPressed: onSettings,
          style: IconButton.styleFrom(backgroundColor: AppColors.lavender),
          icon: const Icon(
            Icons.settings_outlined,
            color: AppColors.deepPurple,
          ),
        ),
      ],
    );
  }
}

class _BrainCard extends StatelessWidget {
  const _BrainCard({
    required this.mood,
    required this.energy,
    required this.previewing,
    required this.onTapBrain,
    required this.onReset,
  });

  final BrainMood mood;
  final int energy;
  final bool previewing;
  final VoidCallback onTapBrain;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return SectionCard(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.lavender, Colors.white],
      ),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            GestureDetector(
              onTap: onTapBrain,
              child: BrainMascot(mood: mood, size: 220),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                '${mood.label} brain',
                style: text.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.deepPurple,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _EnergyBar(energy: energy),
            const SizedBox(height: 10),
            Text(
              mood.message,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(height: 1.4),
            ),
            const SizedBox(height: 8),
            if (previewing)
              TextButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Previewing a mood. Reset'),
              )
            else
              Text(
                'Tap the brain to preview its moods',
                style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScreenTimeCard extends StatelessWidget {
  const _ScreenTimeCard({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final int limit = monitoring.totalLimitMinutes;
    final int? used = monitoring.totalUsedMinutes;
    final int? remaining =
        used == null ? null : (limit - used < 0 ? 0 : limit - used);
    final double fraction =
        used == null || limit == 0 ? 0 : clamp01(used / limit);
    final bool over = used != null && limit > 0 && used >= limit;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Entertainment time today',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 10,
              backgroundColor: AppColors.lavender,
              valueColor: AlwaysStoppedAnimation<Color>(
                over ? AppColors.danger : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Used',
                  value: used == null ? '--' : formatMinutes(used),
                ),
              ),
              Expanded(
                child: StatTile(label: 'Limit', value: formatMinutes(limit)),
              ),
              Expanded(
                child: StatTile(
                  label: 'Remaining',
                  value: remaining == null ? '--' : formatMinutes(remaining),
                ),
              ),
            ],
          ),
          if (monitoring.status == UsageAccessStatus.denied ||
              monitoring.status == UsageAccessStatus.unsupported) ...[
            const SizedBox(height: 16),
            const UsageAccessCard(),
          ] else if (monitoring.status == UsageAccessStatus.granted &&
              !monitoring.hasApps) ...[
            const SizedBox(height: 16),
            const InfoNote(
              text:
                  'Choose the apps you want to monitor to see their usage here.',
            ),
          ] else if (monitoring.error != null) ...[
            const SizedBox(height: 16),
            InfoNote(
              text: monitoring.error!,
              icon: Icons.error_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

class _EnergyBar extends StatelessWidget {
  const _EnergyBar({required this.energy});

  final int energy;

  @override
  Widget build(BuildContext context) {
    final Color color = energy >= 60
        ? AppColors.success
        : energy >= 30
            ? AppColors.warning
            : AppColors.danger;
    return Semantics(
      label: 'Brain energy $energy percent',
      child: ExcludeSemantics(
        child: Row(
          children: [
            Icon(Icons.bolt_rounded, size: 18, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: energy / 100),
                  duration: const Duration(milliseconds: 600),
                  builder: (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 8,
                    backgroundColor: Colors.white,
                    color: color,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Energy $energy%',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Phase 5: reels counter. Always says whether the number is an estimate.
class _ReelsCard extends StatelessWidget {
  const _ReelsCard({required this.settings, required this.today});

  final AppSettings settings;
  final TodayProgress today;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final int goal = settings.reelsDailyGoal;
    final double fraction = goal == 0 ? 0 : clamp01(today.reelsCount / goal);
    final bool over = today.reelsCount > goal;
    final bool manual = settings.reelsMode == ReelsMode.manual;
    final bool scrolls = settings.reelsMode == ReelsMode.scrolls;

    void openSettings() => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const ReelsSettingsScreen()),
        );

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  scrolls ? 'Scrolls today' : 'Reels today',
                  style:
                      text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              ActionChip(
                key: const ValueKey<String>('reels-mode-chip'),
                avatar: Icon(
                  switch (settings.reelsMode) {
                    ReelsMode.manual => Icons.touch_app_rounded,
                    ReelsMode.scrolls => Icons.swipe_vertical_rounded,
                    ReelsMode.estimated => Icons.auto_graph_rounded,
                  },
                  size: 16,
                  color: AppColors.deepPurple,
                ),
                label: Text(settings.reelsMode.badge),
                backgroundColor: AppColors.lavender,
                side: BorderSide.none,
                onPressed: openSettings,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!today.reelsAvailable && scrolls) ...[
            Text(
              'The scroll counter is off. Turn it on to count your scrolls '
              'and see the brain on top of your apps.',
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => turnOnScrollCounter(context),
              icon: const Icon(Icons.swipe_vertical_rounded),
              label: const Text('Turn on scroll counter'),
            ),
          ] else if (!today.reelsAvailable)
            Text(
              'Turn on usage access to estimate your reels, or switch to '
              'counting them yourself.',
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: today.reelsCount.toDouble()),
                  duration: const Duration(milliseconds: 500),
                  builder: (context, v, _) => Text(
                    '${today.reelsIsEstimate ? '≈' : ''}${v.round()}',
                    key: const ValueKey<String>('reels-count'),
                    style: text.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: over ? AppColors.danger : AppColors.deepPurple,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      over ? 'over your goal of $goal' : 'of $goal goal',
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (manual) ...[
                  IconButton.outlined(
                    tooltip: 'Remove a reel',
                    onPressed: today.reelsCount > 0
                        ? () =>
                            context.read<ProgressProvider>().addManualReels(-1)
                        : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    key: const ValueKey<String>('reels-add'),
                    tooltip: 'Add a reel',
                    onPressed: () =>
                        context.read<ProgressProvider>().addManualReels(1),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 8,
                backgroundColor: AppColors.lavender,
                valueColor: AlwaysStoppedAnimation<Color>(
                  over ? AppColors.danger : AppColors.primary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            switch (settings.reelsMode) {
              ReelsMode.estimated => 'Estimated from time in short-video apps '
                  '(${settings.secondsPerReel} s per reel). Tap the chip '
                  'to change how reels are counted.',
              ReelsMode.manual =>
                'Counted by you. Tap + for each reel you watch.',
              ReelsMode.scrolls =>
                'Each swipe in your chosen apps counts as one scroll '
                    '(feeds too). Updates every 30 s while Mindly is open.',
            },
            style: text.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _AppsCard extends StatelessWidget {
  const _AppsCard();

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final GuardStatus guardStatus = context.watch<GuardProvider>().status;
    final List<MonitoredApp> apps = monitoring.apps;
    final DateTime now = DateTime.now();

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Monitored apps',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (apps.isNotEmpty)
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ManageAppsScreen(),
                    ),
                  ),
                  child: const Text('Manage'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (apps.isEmpty) ...[
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.lavender,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.apps_rounded,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No apps selected yet',
                        style: text.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pick the apps you want Mindly to keep an eye on.',
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AppSelectionScreen(),
                  ),
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Choose apps'),
              ),
            ),
          ] else
            for (final MonitoredApp app in apps)
              _AppUsageRow(
                app: app,
                used: monitoring.usedMinutesFor(app.packageName),
                icon: monitoring.iconFor(app.packageName),
                unlockedUntil: guardStatus.grantUntil(app.packageName, now),
              ),
        ],
      ),
    );
  }
}

class _AppUsageRow extends StatelessWidget {
  const _AppUsageRow({
    required this.app,
    required this.used,
    required this.icon,
    this.unlockedUntil,
  });

  final MonitoredApp app;
  final int? used;
  final Uint8List? icon;

  /// Temporary access (Phase 3 emergency access, Phase 4 task unlocks).
  final DateTime? unlockedUntil;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final int limit = app.dailyLimitMinutes;
    final int? u = used;
    final bool reached = u != null && u >= limit;
    final double fraction = u == null ? 0 : clamp01(u / limit);
    final DateTime? until = unlockedUntil;
    final String status = u == null
        ? '--'
        : !reached
            ? '${formatMinutes(limit - u)} left'
            : until != null
                ? 'Unlocked until ${formatClock(until)}'
                : 'Limit reached';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          AppIcon(name: app.name, bytes: icon, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        app.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      status,
                      style: text.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: reached
                            ? AppColors.danger
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  u == null
                      ? 'Limit ${formatMinutes(limit)}'
                      : '${formatMinutes(u)} of ${formatMinutes(limit)}',
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: AppColors.lavender,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      reached ? AppColors.danger : AppColors.primary,
                    ),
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

class _ProductivityCard extends StatelessWidget {
  const _ProductivityCard({required this.settings, required this.today});

  final AppSettings settings;
  final TodayProgress today;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final List<TaskCategory> chosen = [
      for (final String id in settings.selectedCategoryIds)
        if (TaskCatalog.byId(id) != null) TaskCatalog.byId(id)!,
    ];
    final int done = today.tasksCompleted;
    const int goal = Rewards.dailyGoalTasks;

    return SectionCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const RewardsScreen()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your productivity',
                  style:
                      text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                'Rewards',
                style: text.labelLarge?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
            ],
          ),
          const SizedBox(height: 12),
          if (chosen.isEmpty)
            Text(
              'No task categories selected.',
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final TaskCategory c in chosen)
                  Chip(
                    avatar: Icon(c.icon, size: 16, color: AppColors.primary),
                    label: Text(c.title),
                    backgroundColor: AppColors.lavender,
                    side: BorderSide.none,
                  ),
              ],
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                today.goalReached
                    ? Icons.emoji_events_rounded
                    : Icons.flag_outlined,
                size: 18,
                color:
                    today.goalReached ? AppColors.success : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  today.goalReached
                      ? 'Daily goal reached! +${Rewards.dailyGoalBonus} bonus coins'
                      : 'Daily goal: ${done.clamp(0, goal)} of $goal tasks',
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (done / goal).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: AppColors.lavender,
              color: today.goalReached ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatTile(label: 'Tasks today', value: '$done'),
              ),
              Expanded(
                child: StatTile(
                  label: 'Day streak',
                  value: '${today.streakDays}',
                ),
              ),
              Expanded(
                child: StatTile(label: 'Coins', value: '${today.coins}'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick actions',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ActionTile(
                icon: Icons.tune_rounded,
                label: 'Manage limits',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const LimitsScreen()),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionTile(
                icon: Icons.checklist_rounded,
                label: 'Edit tasks',
                onTap: () => onNavigate(1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ActionTile(
                icon: Icons.bar_chart_rounded,
                label: 'Statistics',
                onTap: () => onNavigate(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionTile(
                icon: Icons.settings_rounded,
                label: 'Open settings',
                onTap: () => onNavigate(3),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.lavender,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Phase 3: invites the user to turn on limit reminders, or points out
/// what is missing. Hidden when there is nothing to say.
class _LimitGuardPrompt extends StatelessWidget {
  const _LimitGuardPrompt();

  @override
  Widget build(BuildContext context) {
    final bool hasApps = context.select<MonitoringProvider, bool>(
      (m) => m.hasApps,
    );
    final GuardProvider guard = context.watch<GuardProvider>();
    final bool enabled = context.select<SettingsProvider, bool>(
      (s) => s.settings.limitGuardEnabled,
    );
    final GuardStatus status = guard.status;
    if (!hasApps || !status.supported || !guard.loaded) {
      return const SizedBox.shrink();
    }

    final String? message;
    final IconData icon;
    if (!enabled) {
      message =
          'Turn on limit reminders to get warnings before your time runs out '
          'and a reminder screen when it does.';
      icon = Icons.notifications_active_outlined;
    } else if (!status.notificationsAllowed) {
      message = 'Limit reminders are on, but notifications are off, so '
          'warnings can\'t be shown.';
      icon = Icons.notifications_off_outlined;
    } else if (!status.overlayAllowed) {
      message = 'Allow "Display over other apps" so the "time is over" '
          'screen can appear. Until then you get notifications only.';
      icon = Icons.layers_outlined;
    } else {
      message = null;
      icon = Icons.check_rounded;
    }
    if (message == null) return const SizedBox.shrink();

    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SectionCard(
        padding: const EdgeInsets.all(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const LimitGuardScreen()),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.lavender,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: text.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Phase 4: a way back to an unlock task that is still running.
class _RunningTaskBanner extends StatelessWidget {
  const _RunningTaskBanner();

  @override
  Widget build(BuildContext context) {
    final UnlockTaskProvider tasks = context.watch<UnlockTaskProvider>();
    final TaskItem? task = tasks.task;
    if (task == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SectionCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.flag_rounded, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tasks.isReady
                    ? '${task.title}: done! Tap to unlock '
                        '${tasks.session!.appName}.'
                    : 'In progress: ${task.title} to unlock '
                        '${tasks.session!.appName}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const UnlockTaskScreen(),
                ),
              ),
              child: const Text('Open'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Invites the user to show the floating brain on their monitored apps,
/// until the scroll counter is on.
class _BubblePrompt extends StatelessWidget {
  const _BubblePrompt();

  @override
  Widget build(BuildContext context) {
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final bool on = context.select<ProgressProvider, bool>(
      (p) => p.scrollCounterEnabled,
    );
    if (!Features.scrollCounter || on || !monitoring.hasApps) {
      return const SizedBox.shrink();
    }
    final List<String> names = <String>[
      for (final MonitoredApp a in monitoring.apps.take(2)) a.name,
    ];
    final String where = names.length == 1
        ? names.first
        : '${names.first} and ${names[1]}'
            '${monitoring.apps.length > 2 ? ' and more' : ''}';
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SectionCard(
        key: const ValueKey<String>('bubble-prompt'),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.deepPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        onTap: () => turnOnScrollCounter(context),
        child: Row(
          children: [
            const BrainMascot(mood: BrainMood.fresh, size: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Show the brain on your apps',
                    style: text.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'It floats on top of $where, counts your scrolls and '
                    'gets tired as you scroll more.',
                    style: text.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}
