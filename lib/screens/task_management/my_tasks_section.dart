import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/custom_task.dart';
import '../../models/task_category.dart';
import '../../providers/custom_tasks_provider.dart';
import '../../providers/unlock_task_provider.dart';
import '../../widgets/cards/section_card.dart';

/// The user's own tasks on the Tasks tab: add, edit and delete.
class MyTasksSection extends StatelessWidget {
  const MyTasksSection({super.key});

  void _say(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  /// A running task can't change: that would lose or shorten its progress.
  bool _isRunning(BuildContext context, CustomTask task) {
    if (context.read<UnlockTaskProvider>().session?.taskId != task.id) {
      return false;
    }
    _say(context, 'This task is running. Finish or stop it first.');
    return true;
  }

  Future<void> _edit(BuildContext context, [CustomTask? task]) async {
    final CustomTasksProvider provider = context.read<CustomTasksProvider>();
    if (task == null && provider.isFull) {
      _say(
        context,
        'You can have up to ${CustomTasksProvider.maxTasks} tasks of your own.',
      );
      return;
    }
    if (task != null && _isRunning(context, task)) return;
    final CustomTask? result = await showModalBottomSheet<CustomTask>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.background,
      builder: (_) => _TaskEditor(initial: task),
    );
    if (result != null) await provider.save(result);
  }

  Future<void> _delete(BuildContext context, CustomTask task) async {
    if (_isRunning(context, task)) return;
    final CustomTasksProvider provider = context.read<CustomTasksProvider>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this task?'),
        content: Text(
          '"${task.title}" will be removed from your tasks. Times you already '
          'did it stay in your history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await provider.delete(task.id);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final List<CustomTask> tasks = context.watch<CustomTasksProvider>().tasks;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'My tasks',
                  style:
                      text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                key: const ValueKey<String>('add-task'),
                onPressed: () => _edit(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add'),
              ),
            ],
          ),
          if (tasks.isEmpty)
            Text(
              'Add your own, like "Practise guitar" or "Tidy my room".',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          for (final CustomTask t in tasks)
            ListTile(
              key: ValueKey<String>('my-${t.id}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(t.category.icon, color: AppColors.primary),
              title: Text(t.title),
              subtitle: Text('${t.category.title} · ${t.toItem().goalLabel}'),
              onTap: () => _edit(context, t),
              trailing: IconButton(
                tooltip: 'Delete ${t.title}',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _delete(context, t),
              ),
            ),
        ],
      ),
    );
  }
}

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({this.initial});

  /// Null for a new task.
  final CustomTask? initial;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  late final TextEditingController _title =
      TextEditingController(text: widget.initial?.title);
  late final TextEditingController _minutes =
      TextEditingController(text: '${widget.initial?.minutes ?? 15}');
  late String _category =
      widget.initial?.category.id ?? TaskCatalog.categories.first.id;
  late bool _timer = widget.initial == null || widget.initial!.minutes != null;

  @override
  void dispose() {
    _title.dispose();
    _minutes.dispose();
    super.dispose();
  }

  bool get _minutesValid {
    final int? m = int.tryParse(_minutes.text.trim());
    return m != null && m >= CustomTask.minMinutes && m <= CustomTask.maxMinutes;
  }

  void _save() {
    final DateTime now = DateTime.now();
    Navigator.of(context).pop(
      CustomTask(
        id: widget.initial?.id ??
            '${CustomTask.idPrefix}${now.microsecondsSinceEpoch}',
        title: _title.text.trim(),
        categoryId: _category,
        minutes: _timer ? int.parse(_minutes.text.trim()) : null,
        createdAt: widget.initial?.createdAt ?? now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool valid =
        _title.text.trim().isNotEmpty && (!_timer || _minutesValid);
    final TextStyle? heading =
        text.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.initial == null ? 'New task' : 'Edit task',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('task-title'),
              controller: _title,
              maxLength: CustomTask.maxTitleLength,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Task',
                hintText: 'Practise guitar…',
              ),
            ),
            const SizedBox(height: 8),
            Text('Category', style: heading),
            Wrap(
              spacing: 8,
              children: [
                for (final TaskCategory c in TaskCatalog.categories)
                  ChoiceChip(
                    label: Text(c.title),
                    selected: _category == c.id,
                    onSelected: (_) => setState(() => _category = c.id),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('How it is checked', style: heading),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Timer'),
                  selected: _timer,
                  onSelected: (_) => setState(() => _timer = true),
                ),
                ChoiceChip(
                  label: const Text('I confirm it'),
                  selected: !_timer,
                  onSelected: (_) => setState(() => _timer = false),
                ),
              ],
            ),
            if (_timer) ...[
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey<String>('task-minutes'),
                controller: _minutes,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Minutes',
                  errorText: _minutesValid
                      ? null
                      : 'Enter ${CustomTask.minMinutes} to '
                          '${CustomTask.maxMinutes} minutes',
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey<String>('save-task'),
                onPressed: valid ? _save : null,
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
