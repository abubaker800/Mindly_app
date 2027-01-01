import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/activity_log.dart';
import '../../providers/progress_provider.dart';
import '../../widgets/cards/section_card.dart';

/// Finished tasks by day, newest first. Entries can get a note or be deleted.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  static const int _maxNoteLength = 200;

  Future<void> _editNote(BuildContext context, TaskRecord record) async {
    final ProgressProvider progress = context.read<ProgressProvider>();
    final String? note = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(record: record),
    );
    if (note != null) await progress.setNote(record, note);
  }

  Future<void> _delete(BuildContext context, TaskRecord record) async {
    final ProgressProvider progress = context.read<ProgressProvider>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text(
          '"${record.displayTitle}" and its note will be removed from your '
          'history. Your coins and streak stay the same.',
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
    if (confirmed == true) await progress.deleteRecord(record);
  }

  @override
  Widget build(BuildContext context) {
    final ActivityLog log = context.watch<ProgressProvider>().log;
    final List<(String, List<TaskRecord>)> days = <(String, List<TaskRecord>)>[
      for (final String day
          in log.days.keys.toList()..sort((a, b) => b.compareTo(a)))
        if (log.days[day]!.tasks.where((t) => !t.hidden).toList()
            case final List<TaskRecord> visible when visible.isNotEmpty)
          (day, visible.reversed.toList()),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Task history'),
        backgroundColor: AppColors.background,
      ),
      body: days.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Nothing here yet. Tasks you finish will show up here.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: days.length,
              itemBuilder: (context, i) => _day(context, days[i].$1, days[i].$2),
            ),
    );
  }

  Widget _day(BuildContext context, String day, List<TaskRecord> records) {
    final TextTheme text = Theme.of(context).textTheme;
    final MaterialLocalizations l10n = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.formatFullDate(DateTime.parse(day)),
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          SectionCard(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Column(
              children: [
                for (final TaskRecord r in records)
                  ListTile(
                    key: ValueKey<String>('history-${r.id}'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      r.category?.icon ?? Icons.task_alt_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(r.displayTitle),
                    subtitle: Text(
                      '${l10n.formatTimeOfDay(TimeOfDay.fromDateTime(r.at))}'
                      ' · +${r.coins} coins'
                      '${r.note == null ? '' : '\n${r.note}'}',
                    ),
                    onTap: () => _editNote(context, r),
                    trailing: PopupMenuButton<bool>(
                      tooltip: 'Options',
                      onSelected: (edit) => edit
                          ? _editNote(context, r)
                          : _delete(context, r),
                      itemBuilder: (_) => <PopupMenuEntry<bool>>[
                        PopupMenuItem<bool>(
                          value: true,
                          child:
                              Text(r.note == null ? 'Add note' : 'Edit note'),
                        ),
                        const PopupMenuItem<bool>(
                          value: false,
                          child: Text('Delete'),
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

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.record});

  final TaskRecord record;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final TextEditingController _note =
      TextEditingController(text: widget.record.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.record.displayTitle),
      content: TextField(
        key: const ValueKey<String>('note-field'),
        controller: _note,
        autofocus: true,
        maxLength: HistoryScreen._maxNoteLength,
        minLines: 1,
        maxLines: 4,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Note',
          hintText: 'How did it go?',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_note.text),
          child: const Text('Save note'),
        ),
      ],
    );
  }
}
