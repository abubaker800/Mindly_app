import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/brain_mood.dart';
import '../../models/guard_status.dart';
import '../../models/task_category.dart';
import '../../providers/custom_tasks_provider.dart';
import '../../providers/guard_provider.dart';
import '../../providers/monitoring_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/unlock_task_provider.dart';
import '../../widgets/brain_mascot/brain_mascot.dart';
import '../../widgets/buttons/primary_button.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/common/app_icon.dart';
import 'unlock_task_screen.dart';

/// "Your scrolling time is over!" — shown when you open an app that is past
/// its daily limit.
///
/// This is a reminder screen, not a lock: Mindly can't force-close other
/// apps. It reappears if you go back to the app, until the limit resets at
/// midnight or you have temporary access (a completed task or emergency
/// access).
class RestrictionScreen extends StatelessWidget {
  const RestrictionScreen({super.key, required this.request});

  final RestrictionRequest request;

  Future<void> _leave(BuildContext context) async {
    final GuardProvider guard = context.read<GuardProvider>();
    Navigator.of(context).pop();
    await guard.goHome();
  }

  Future<void> _emergency(BuildContext context) async {
    final GuardProvider guard = context.read<GuardProvider>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final GuardStatus status = guard.status;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Use emergency access?'),
        content: Text(
          'You get ${status.emergencyMinutes} minutes in ${request.name}. '
          'You have ${status.emergencyLeft} of ${status.emergencyPerDay} '
          'left today.\n\nThis is for real needs, like replying to an '
          'important message.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open for now'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final String? error = await guard.grantEmergencyAccess(request.packageName);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    navigator.pop();
    await guard.openApp(request.packageName);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final GuardProvider guard = context.watch<GuardProvider>();
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final List<String> categoryIds =
        context.select<SettingsProvider, List<String>>(
      (p) => p.settings.selectedCategoryIds,
    );

    // Prefer fresh numbers from Flutter; fall back to what Android reported.
    final int used =
        monitoring.usedMinutesFor(request.packageName) ?? request.usedMinutes;
    final int limit =
        monitoring.appFor(request.packageName)?.dailyLimitMinutes ??
            request.limitMinutes;
    final GuardStatus status = guard.status;
    final int emergencyLeft = status.emergencyLeft;

    return PopScope(
      // Back doesn't skip the reminder; use one of the buttons.
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          // Not a lazy ListView: every button exists even when off-screen.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: BrainMascot(mood: BrainMood.tired, size: 150),
                ),
                const SizedBox(height: 12),
                Text(
                  'Your scrolling time is over!',
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      AppIcon(
                        name: request.name,
                        bytes: monitoring.iconFor(request.packageName),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              request.name,
                              style: text.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              limit > 0
                                  ? '${formatMinutes(used)} used of your '
                                      '${formatMinutes(limit)} daily limit'
                                  : 'Daily limit reached',
                              style: text.bodySmall?.copyWith(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _TaskPicker(request: request, categoryIds: categoryIds),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: 'Leave ${request.name}',
                  icon: Icons.home_rounded,
                  onPressed: () => _leave(context),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed:
                        emergencyLeft > 0 ? () => _emergency(context) : null,
                    icon: const Icon(Icons.emergency_outlined),
                    label: Text(
                      emergencyLeft > 0
                          ? 'Emergency access · ${status.emergencyMinutes} min '
                              '($emergencyLeft left today)'
                          : 'No emergency access left today',
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      foregroundColor: AppColors.deepPurple,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Mindly can\'t close other apps. This screen comes back each '
                  'time you open ${request.name} today.',
                  textAlign: TextAlign.center,
                  style:
                      text.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Phase 4: tasks from the user's categories that unlock the app.
class _TaskPicker extends StatelessWidget {
  const _TaskPicker({required this.request, required this.categoryIds});

  final RestrictionRequest request;
  final List<String> categoryIds;

  Future<void> _start(BuildContext context, TaskItem task) async {
    final UnlockTaskProvider tasks = context.read<UnlockTaskProvider>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final TaskItem? running = tasks.task;
    if (running != null) {
      final bool? replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Start a different task?'),
          content: Text(
            'You are already doing "${running.title}" for '
            '${tasks.session!.appName}. Its progress will be lost.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Start new task'),
            ),
          ],
        ),
      );
      if (replace != true) return;
    }

    final String? error = await tasks.start(
      task,
      packageName: request.packageName,
      appName: request.name,
    );
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    await navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => const UnlockTaskScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final UnlockTaskProvider tasks = context.watch<UnlockTaskProvider>();
    final bool runningHere =
        tasks.task != null && tasks.session?.packageName == request.packageName;

    // Two built-in tasks per category keeps the screen short.
    final List<(TaskCategory, TaskItem)> options = context
        .watch<CustomTasksProvider>()
        .options(categoryIds, perCategory: 2);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Complete a task to unlock',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Finish one of these to open ${request.name} for '
            '${tasks.unlockMinutes} minutes.',
            style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          if (runningHere)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton.icon(
                key: const ValueKey<String>('continue-task'),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const UnlockTaskScreen(),
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Continue: ${tasks.task!.title}'),
              ),
            ),
          if (options.isEmpty)
            Text(
              'Choose task categories in the Tasks tab to see unlock tasks '
              'here.',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            )
          else
            for (final (TaskCategory category, TaskItem task) in options)
              ListTile(
                key: ValueKey<String>('task-${task.id}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(category.icon, color: AppColors.primary),
                title: Text(task.title, style: text.bodyMedium),
                subtitle: Text(
                  '${task.verification.label} · ${task.goalLabel}',
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _start(context, task),
              ),
        ],
      ),
    );
  }
}
