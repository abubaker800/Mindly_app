import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../providers/custom_tasks_provider.dart';
import '../../providers/monitoring_provider.dart';
import '../../models/reels.dart';
import '../../providers/progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/unlock_task_provider.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/usage_access_card.dart';
import '../../widgets/common/name_field.dart';
import '../app_management/limits_screen.dart';
import '../app_management/manage_apps_screen.dart';
import '../restriction/limit_guard_screen.dart';
import '../rewards/rewards_screen.dart';
import 'reels_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmReset(BuildContext context) async {
    final SettingsProvider provider = context.read<SettingsProvider>();
    final MonitoringProvider monitoring = context.read<MonitoringProvider>();
    final ProgressProvider progress = context.read<ProgressProvider>();
    final UnlockTaskProvider tasks = context.read<UnlockTaskProvider>();
    final CustomTasksProvider customTasks =
        context.read<CustomTasksProvider>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset all data?'),
        content: const Text(
          'This clears your name, limits, your own tasks, coins, streaks and '
          'history, and returns Mindly to its first-launch setup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await tasks.cancel();
      await progress.reset();
      await customTasks.reset();
      await monitoring.clearAll();
      await provider.resetAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final settings = context.watch<SettingsProvider>().settings;
    final SettingsProvider provider = context.read<SettingsProvider>();

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text(
            'Settings',
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                const NameField(),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              children: [
                _SettingRow(
                  label: 'Unlock duration',
                  value: formatMinutes(settings.unlockDurationMinutes),
                ),
                _SettingRow(
                  label: 'Daily reels goal',
                  value: '${settings.reelsDailyGoal}',
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.tune_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Manage limits'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LimitsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.apps_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Monitored apps'),
                  subtitle: Text(
                    '${context.watch<MonitoringProvider>().apps.length} selected',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ManageAppsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.notifications_active_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Limit reminders'),
                  subtitle: Text(
                    settings.limitGuardEnabled
                        ? 'On · warnings and "time is over" screen'
                        : 'Off',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LimitGuardScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.slow_motion_video_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Reels counter'),
                  subtitle: Text(settings.reelsMode.label),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ReelsSettingsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.emoji_events_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Rewards and badges'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RewardsScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const UsageAccessCard(),
          const SizedBox(height: 16),
          SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.replay_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Replay onboarding'),
                  subtitle: const Text('Your settings are kept'),
                  onTap: provider.replayOnboarding,
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                  ),
                  title: const Text('Reset all data'),
                  onTap: () => _confirmReset(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                Text(
                  AppConstants.appName,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.deepPurple,
                  ),
                ),
                Text(
                  AppConstants.tagline,
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppConstants.versionLabel,
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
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

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: text.bodyMedium)),
          Text(
            value,
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
