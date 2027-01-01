import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/monitored_app.dart';
import '../../providers/monitoring_provider.dart';
import 'info_note.dart';

/// Shows the Usage Access status and, when needed, a button that explains the
/// permission first and only then opens Android Settings.
class UsageAccessCard extends StatelessWidget {
  const UsageAccessCard({super.key});

  Future<void> _grant(BuildContext context) async {
    final MonitoringProvider provider = context.read<MonitoringProvider>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow usage access'),
        content: const Text(
          'Android keeps app usage private. To count how long you use the '
          'apps you choose, Mindly needs "Usage access".\n\n'
          'Android Settings will open next. Find Mindly in the list and turn '
          'on "Allow usage access", then come back.\n\n'
          'Mindly only reads time spent in the apps you select, and the data '
          'stays on your phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (proceed != true) return;

    final bool opened = await provider.openAccessSettings();
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open Settings. Search for "Usage access" in Android '
            'Settings and turn it on for Mindly.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final UsageAccessStatus status =
        context.select<MonitoringProvider, UsageAccessStatus>((p) => p.status);
    final TextTheme text = Theme.of(context).textTheme;

    switch (status) {
      case UsageAccessStatus.unknown:
        return const SizedBox.shrink();
      case UsageAccessStatus.unsupported:
        return const InfoNote(
          text: 'Usage tracking is only available on Android devices.',
        );
      case UsageAccessStatus.granted:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.successSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: AppColors.success,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Usage access is on',
                  style: text.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
        );
      case UsageAccessStatus.denied:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 20,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Usage access is off',
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Without it Mindly cannot count your app time, so no usage '
                'numbers are shown.',
                style: text.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => _grant(context),
                child: const Text('Grant usage access'),
              ),
            ],
          ),
        );
    }
  }
}
