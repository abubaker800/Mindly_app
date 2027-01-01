import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/task_category.dart';

/// Selectable task category. With [showTasks] it also lists the tasks inside
/// and how each one will be checked.
class TaskCategoryTile extends StatelessWidget {
  const TaskCategoryTile({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
    this.showTasks = false,
  });

  final TaskCategory category;
  final bool selected;
  final VoidCallback onTap;
  final bool showTasks;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final BorderRadius radius = BorderRadius.circular(20);

    return Semantics(
      selected: selected,
      button: true,
      label: '${category.title}, ${selected ? 'selected' : 'not selected'}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: selected ? AppColors.lavender : Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color:
                              selected ? AppColors.primary : AppColors.lavender,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          category.icon,
                          color: selected ? Colors.white : AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.title,
                              style: text.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              category.subtitle,
                              style: text.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              selected ? AppColors.primary : Colors.transparent,
                          border: Border.all(
                            color:
                                selected ? AppColors.primary : AppColors.border,
                            width: 1.6,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ],
                  ),
                  if (showTasks) ...[
                    const SizedBox(height: 12),
                    for (final TaskItem task in category.tasks)
                      _TaskRow(task: task),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});

  final TaskItem task;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool verified = task.verification.isVerified;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 6, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(task.title, style: text.bodyMedium)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: verified ? AppColors.successSoft : AppColors.warningSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              task.verification.label,
              style: text.labelSmall?.copyWith(
                color: verified ? AppColors.success : AppColors.warning,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
