import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/reel_schedule.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/section_card.dart';

/// Schedules: time windows with their own reel limit (bedtime, study hours,
/// weekends). The strictest active limit wins.
class SchedulesScreen extends StatelessWidget {
  const SchedulesScreen({super.key});

  static const List<ReelSchedule> presets = <ReelSchedule>[
    ReelSchedule(
      id: 'preset-bedtime',
      name: 'Bedtime',
      days: ReelSchedule.everyDay,
      startMinute: 22 * 60,
      endMinute: 7 * 60,
      reelLimit: 0,
    ),
    ReelSchedule(
      id: 'preset-study',
      name: 'Study hours',
      days: ReelSchedule.weekdays,
      startMinute: 16 * 60,
      endMinute: 18 * 60,
      reelLimit: 0,
    ),
    ReelSchedule(
      id: 'preset-weekend',
      name: 'Weekend',
      days: ReelSchedule.weekend,
      startMinute: 0,
      endMinute: 0,
      reelLimit: 100,
    ),
  ];

  Future<void> _edit(BuildContext context, ReelSchedule schedule) async {
    final SettingsProvider provider = context.read<SettingsProvider>();
    final ReelSchedule? result = await showModalBottomSheet<ReelSchedule>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.background,
      builder: (_) => _ScheduleEditor(initial: schedule),
    );
    if (result == null) return;
    if (!provider.saveSchedule(result) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You can have up to ${AppConstants.maxSchedules} schedules.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final SettingsProvider provider = context.watch<SettingsProvider>();
    final List<ReelSchedule> schedules = provider.settings.schedules;
    final DateTime now = DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Schedules'),
        backgroundColor: AppColors.background,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('add-schedule'),
        onPressed: () => _edit(
          context,
          ReelSchedule(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: '',
            days: ReelSchedule.everyDay,
            startMinute: 22 * 60,
            endMinute: 7 * 60,
            reelLimit: 0,
          ),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New schedule'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          const InfoNote(
            text: 'During a schedule, the full-screen message appears when you '
                'pass its reel limit, or straight away if the limit is 0. If '
                'several apply, the strictest one wins. Schedules work with '
                'the scroll counter.',
            icon: Icons.schedule_rounded,
          ),
          const SizedBox(height: 16),
          if (schedules.isEmpty) ...[
            Text(
              'Quick start',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ReelSchedule p in presets)
                  ActionChip(
                    label: Text(p.name),
                    avatar: const Icon(Icons.add_rounded, size: 18),
                    onPressed: () => _edit(
                      context,
                      ReelSchedule(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        name: p.name,
                        days: p.days,
                        startMinute: p.startMinute,
                        endMinute: p.endMinute,
                        reelLimit: p.reelLimit,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          for (final ReelSchedule s in schedules) ...[
            const SizedBox(height: 12),
            SectionCard(
              onTap: () => _edit(context, s),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                s.name,
                                style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (s.isActiveAt(now)) ...[
                              const SizedBox(width: 8),
                              // A small label instead of a Chip: a Chip has a
                              // fixed minimum width and pushed long names off
                              // the edge on narrow phones.
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lavender,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Active now',
                                  style: text.labelSmall?.copyWith(
                                    color: AppColors.deepPurple,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          '${s.daysLabel} · ${s.startMinute == s.endMinute ? 'All day' : s.window}',
                          style: text.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          s.blocksScrolling
                              ? 'No scrolling'
                              : 'Up to ${s.reelLimit} reels',
                          style: text.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: s.enabled,
                    onChanged: (on) =>
                        provider.saveSchedule(s.copyWith(enabled: on)),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => provider.removeSchedule(s.id),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScheduleEditor extends StatefulWidget {
  const _ScheduleEditor({required this.initial});

  final ReelSchedule initial;

  @override
  State<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<_ScheduleEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial.name,
  );
  late final Set<int> _days = Set<int>.of(widget.initial.days);
  late int _start = widget.initial.startMinute;
  late int _end = widget.initial.endMinute;
  late int _limit = widget.initial.reelLimit;

  static const List<String> _dayNames = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const List<int> _limits = <int>[0, 20, 30, 50, 100];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final int current = start ? _start : _end;
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (t == null) return;
    setState(() {
      final int minutes = t.hour * 60 + t.minute;
      if (start) {
        _start = minutes;
      } else {
        _end = minutes;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool valid = _name.text.trim().isNotEmpty && _days.isNotEmpty;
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
              'Schedule',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('schedule-name'),
              controller: _name,
              maxLength: 24,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Bedtime, Study hours…',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (int d = 1; d <= 7; d++)
                  FilterChip(
                    label: Text(_dayNames[d - 1]),
                    selected: _days.contains(d),
                    onSelected: (on) => setState(() {
                      on ? _days.add(d) : _days.remove(d);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(true),
                    child: Text('From ${ReelSchedule.clock(_start)}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(false),
                    child: Text('To ${ReelSchedule.clock(_end)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _start == _end
                  ? 'Same start and end means all day.'
                  : _start > _end
                      ? 'Ends the next morning.'
                      : ' ',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              'Reels allowed',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final int l in _limits)
                  ChoiceChip(
                    label: Text(l == 0 ? 'None' : '$l'),
                    selected: _limit == l,
                    onSelected: (_) => setState(() => _limit = l),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey<String>('save-schedule'),
                onPressed: valid
                    ? () => Navigator.of(context).pop(
                          widget.initial.copyWith(
                            name: _name.text.trim(),
                            days: _days,
                            startMinute: _start,
                            endMinute: _end,
                            reelLimit: _limit,
                          ),
                        )
                    : null,
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
