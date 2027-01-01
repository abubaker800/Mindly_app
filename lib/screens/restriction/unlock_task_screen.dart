import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/brain_mood.dart';
import '../../models/task_category.dart';
import '../../models/rewards.dart';
import '../../models/task_session.dart';
import '../../providers/guard_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/unlock_task_provider.dart';
import '../../widgets/brain_mascot/brain_mascot.dart';
import '../../widgets/buttons/primary_button.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/section_card.dart';

/// Phase 4: the running unlock task — live steps, a countdown, or a
/// confirmation for self-reported tasks. When it is done, the app opens for
/// the user's unlock duration.
class UnlockTaskScreen extends StatefulWidget {
  const UnlockTaskScreen({super.key});

  @override
  State<UnlockTaskScreen> createState() => _UnlockTaskScreenState();
}

class _UnlockTaskScreenState extends State<UnlockTaskScreen> {
  bool _busy = false;

  Future<void> _finish() async {
    final UnlockTaskProvider tasks = context.read<UnlockTaskProvider>();
    final GuardProvider guard = context.read<GuardProvider>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final TaskSession? session = tasks.session;
    if (session == null) return;

    if (tasks.task?.verification == TaskVerification.selfReported) {
      final bool? honest = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Did you do it?'),
          content: Text(
            'Mindly can\'t check "${tasks.task!.title}". Only confirm if you '
            'really did it.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Not yet'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Yes, I did it'),
            ),
          ],
        ),
      );
      if (honest != true) return;
    }

    setState(() => _busy = true);
    final String? error = await tasks.complete();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      if (tasks.session == null) navigator.pop();
      return;
    }
    final TaskReward? reward = tasks.lastReward;
    final String coins = reward == null || reward.total == 0
        ? ''
        : ' +${reward.total} coins'
            '${reward.bonus > 0 ? ' (daily goal bonus included)' : ''}.';
    final bool unlocks = session.packageName.isNotEmpty;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          unlocks
              ? 'Well done! ${session.appName} is open for '
                  '${tasks.unlockMinutes} minutes.$coins'
              : 'Well done!$coins',
        ),
      ),
    );
    navigator.popUntil((route) => route.isFirst);
    if (unlocks) await guard.openApp(session.packageName);
  }

  Future<void> _cancel() async {
    final UnlockTaskProvider tasks = context.read<UnlockTaskProvider>();
    final NavigatorState navigator = Navigator.of(context);
    final bool? stop = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stop this task?'),
        content: const Text('Your progress on it will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Stop task'),
          ),
        ],
      ),
    );
    if (stop != true) return;
    await tasks.cancel();
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final UnlockTaskProvider tasks = context.watch<UnlockTaskProvider>();
    final TaskSession? session = tasks.session;
    final TaskItem? task = tasks.task;
    final TaskCategory? category = tasks.category;

    if (session == null || task == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('No task is running.')),
      );
    }

    final bool ready = tasks.isReady;
    final bool unlocks = tasks.unlocksApp;
    final int coins = Rewards.coinsFor(task);
    final bool selfReported =
        task.verification == TaskVerification.selfReported;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(unlocks ? 'Unlock ${session.appName}' : 'Task'),
        backgroundColor: AppColors.background,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Center(
              child: BrainMascot(
                mood: ready ? BrainMood.fresh : BrainMood.normal,
                size: 120,
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        category?.icon ?? Icons.task_alt_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          task.title,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${task.verification.label} · +$coins coins',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Text(
                      _bigLabel(tasks, task),
                      key: const ValueKey<String>('task-progress-label'),
                      style: text.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: ready ? AppColors.success : AppColors.deepPurple,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: Text(
                      _smallLabel(tasks, task),
                      style: text.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: tasks.progress,
                      minHeight: 10,
                      backgroundColor: AppColors.lavender,
                      color: ready ? AppColors.success : AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            InfoNote(
                text: _howItWorks(task, session), icon: Icons.info_outline),
            const SizedBox(height: 20),
            PrimaryButton(
              label: _busy
                  ? 'Saving…'
                  : !ready
                      ? (selfReported ? 'Do the task first…' : 'Keep going…')
                      : unlocks
                          ? (selfReported
                              ? 'I did it · unlock'
                              : 'Unlock ${session.appName} for '
                                  '${tasks.unlockMinutes} min')
                          : (selfReported ? 'I did it' : 'Finish task'),
              icon: unlocks ? Icons.lock_open_rounded : Icons.check_rounded,
              onPressed: ready && !_busy ? _finish : null,
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _busy ? null : _cancel,
              child: const Text('Stop task'),
            ),
          ],
        ),
      ),
    );
  }

  static String _bigLabel(UnlockTaskProvider tasks, TaskItem task) {
    switch (task.verification) {
      case TaskVerification.sensor:
        final int done = tasks.stepsDone.clamp(0, task.target);
        return '$done / ${task.target}';
      case TaskVerification.timer:
      case TaskVerification.selfReported:
        return _clock(tasks.timeLeft);
    }
  }

  static String _smallLabel(UnlockTaskProvider tasks, TaskItem task) {
    if (tasks.isReady) return 'Done!';
    return switch (task.verification) {
      TaskVerification.sensor => tasks.session?.stepBaseline == null
          ? 'Waiting for the step counter… start walking'
          : 'steps',
      TaskVerification.timer => 'left',
      TaskVerification.selfReported => 'until you can confirm',
    };
  }

  static String _howItWorks(TaskItem task, TaskSession session) {
    return switch (task.verification) {
      TaskVerification.sensor =>
        'Your phone\'s step counter checks this. Only steps since you '
            'started count. You can lock the screen and put the phone in '
            'your pocket; the count updates when you come back to Mindly.',
      TaskVerification.timer =>
        'The timer keeps running if you leave Mindly or lock the screen. '
            'Using your monitored apps while it runs cancels the task.',
      TaskVerification.selfReported =>
        'Mindly can\'t check this task, so it relies on your honesty. '
            'You can confirm after a short wait.',
    };
  }

  static String _clock(Duration d) {
    final int m = d.inMinutes;
    final int s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
