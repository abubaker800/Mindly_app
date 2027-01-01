import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/monitored_app.dart';
import '../../providers/monitoring_provider.dart';
import '../buttons/primary_button.dart';
import 'app_icon.dart';
import 'value_picker.dart';

/// Bottom sheet for editing one app's daily limit.
Future<void> showAppLimitSheet(BuildContext context, String packageName) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _AppLimitSheet(packageName: packageName),
  );
}

class _AppLimitSheet extends StatelessWidget {
  const _AppLimitSheet({required this.packageName});

  final String packageName;

  @override
  Widget build(BuildContext context) {
    final MonitoringProvider provider = context.watch<MonitoringProvider>();
    final MonitoredApp? app = provider.appFor(packageName);
    if (app == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(name: app.name, bytes: provider.iconFor(app.packageName)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  app.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ValuePicker(
            title: 'Daily limit',
            subtitle: 'Time per day for ${app.name}.',
            value: app.dailyLimitMinutes,
            presets: AppConstants.appLimitPresets,
            unit: 'minutes',
            min: AppConstants.minAppLimitMinutes,
            max: AppConstants.maxAppLimitMinutes,
            formatter: formatMinutes,
            onChanged: (v) => provider.setAppLimit(packageName, v),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Done',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
