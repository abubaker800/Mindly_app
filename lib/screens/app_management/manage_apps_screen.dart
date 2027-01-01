import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/monitored_app.dart';
import '../../providers/monitoring_provider.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/usage_access_card.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_limit_sheet.dart';
import 'app_selection_screen.dart';

/// Monitored apps with today's usage and an individual limit for each.
class ManageAppsScreen extends StatelessWidget {
  const ManageAppsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final TextTheme text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Monitored apps')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AppSelectionScreen()),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add apps'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          const UsageAccessCard(),
          const SizedBox(height: 16),
          if (monitoring.apps.isEmpty)
            SectionCard(
              child: Column(
                children: [
                  const Icon(
                    Icons.apps_rounded,
                    size: 40,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No apps selected yet',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap "Add apps" to choose the apps you want to keep an eye on.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final MonitoredApp app in monitoring.apps)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _AppTile(app: app),
              ),
        ],
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({required this.app});

  final MonitoredApp app;

  @override
  Widget build(BuildContext context) {
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final TextTheme text = Theme.of(context).textTheme;
    final int? used = monitoring.usedMinutesFor(app.packageName);
    final int limit = app.dailyLimitMinutes;
    final double fraction = used == null ? 0 : clamp01(used / limit);
    final bool reached = used != null && used >= limit;

    return SectionCard(
      padding: const EdgeInsets.all(16),
      onTap: () => showAppLimitSheet(context, app.packageName),
      child: Row(
        children: [
          AppIcon(name: app.name, bytes: monitoring.iconFor(app.packageName)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  used == null
                      ? 'Limit ${formatMinutes(limit)} · usage unavailable'
                      : '${formatMinutes(used)} of ${formatMinutes(limit)} today',
                  style: text.bodySmall?.copyWith(
                    color: reached ? AppColors.danger : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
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
          IconButton(
            tooltip: 'Stop monitoring ${app.name}',
            onPressed: () => monitoring.removeApp(app.packageName),
            icon: const Icon(
              Icons.close_rounded,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
