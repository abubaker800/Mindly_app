import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/task_category.dart';
import '../../models/rewards.dart';
import '../../providers/custom_tasks_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/unlock_task_provider.dart';
import '../../widgets/cards/section_card.dart';
import '../history/history_screen.dart';
import '../restriction/unlock_task_screen.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/common/task_category_tile.dart';
import 'my_tasks_section.dart';

/// Tab where the user edits which task categories can unlock apps.
class TaskCategoriesScreen extends StatelessWidget {
  const TaskCategoriesScreen({super.key});

  void _toggle(BuildContext context, String id) {
    final bool ok = context.read<SettingsProvider>().toggleCategory(id);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keep at least one category selected.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final List<String> selected =
        context.watch<SettingsProvider>().settings.selectedCategoryIds;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Unlock tasks',
                  style:
                      text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('open-history'),
                tooltip: 'Task history',
                icon: const Icon(Icons.history_rounded),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const HistoryScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Choose the kinds of tasks that can earn you app time.',
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          const InfoNote(
            text: 'Step tasks are checked by your phone\'s step counter and '
                'timer tasks by a timer. Self-reported tasks rely on your '
                'honesty and earn fewer coins.',
          ),
          const SizedBox(height: 16),
          const _PracticeCard(),
          const SizedBox(height: 16),
          const MyTasksSection(),
          const SizedBox(height: 16),
          for (final TaskCategory c in TaskCatalog.categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TaskCategoryTile(
                category: c,
                selected: selected.contains(c.id),
                showTasks: true,
                onTap: () => _toggle(context, c.id),
              ),
            ),
        ],
      ),
    );
  }
}

/// Do a task any time to earn coins and recharge the brain, without an app
/// to unlock.
class _PracticeCard extends StatelessWidget {
  const _PracticeCard();

  Future<void> _pick(BuildContext context) async {
    final List<String> ids =
        context.read<SettingsProvider>().settings.selectedCategoryIds;
    final CustomTasksProvider custom = context.read<CustomTasksProvider>();
    final UnlockTaskProvider tasks = context.read<UnlockTaskProvider>();
    if (tasks.task != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const UnlockTaskScreen()),
      );
      return;
    }
    final TaskItem? chosen = await showModalBottomSheet<TaskItem>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final (TaskCategory c, TaskItem t) in custom.options(ids))
                ListTile(
                  key: ValueKey<String>('practice-${t.id}'),
                  leading: Icon(c.icon, color: AppColors.primary),
                  title: Text(t.title),
                  subtitle: Text('${t.verification.label} · ${t.goalLabel}'),
                  trailing: Text(
                    '+${Rewards.coinsFor(t)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.deepPurple,
                    ),
                  ),
                  onTap: () => Navigator.of(ctx).pop(t),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);
    final String? error = await tasks.start(chosen);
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
    final bool running = tasks.task != null;
    return SectionCard(
      gradient: const LinearGradient(
        colors: [AppColors.primary, AppColors.deepPurple],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      onTap: () => _pick(context),
      child: Row(
        children: [
          const Icon(Icons.bolt_rounded, color: Colors.white, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  running ? 'Task in progress' : 'Do a task now',
                  style: text.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  running
                      ? tasks.task!.title
                      : 'Earn coins and recharge your brain any time.',
                  style: text.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white),
        ],
      ),
    );
  }
}
