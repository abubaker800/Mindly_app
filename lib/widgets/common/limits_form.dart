import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/format.dart';
import '../../providers/settings_provider.dart';
import 'value_picker.dart';

/// The limit pickers (unlock duration and reels goal; app limits are per app). Used by onboarding and by the Manage limits
/// screen. Every change is saved immediately.
class LimitsForm extends StatelessWidget {
  const LimitsForm({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final provider = context.read<SettingsProvider>();

    return Column(
      children: [
        ValuePicker(
          title: 'Unlock duration',
          subtitle: 'How long an app opens up after you finish a task.',
          value: settings.unlockDurationMinutes,
          presets: AppConstants.unlockDurationPresets,
          unit: 'minutes',
          min: AppConstants.minUnlockMinutes,
          max: AppConstants.maxUnlockMinutes,
          formatter: formatMinutes,
          onChanged: provider.setUnlockDuration,
        ),
        const SizedBox(height: 16),
        ValuePicker(
          title: 'Daily reels goal',
          subtitle: 'The number of short videos you would like to stay under.',
          value: settings.reelsDailyGoal,
          presets: AppConstants.reelsGoalPresets,
          unit: 'reels',
          min: AppConstants.minReelsGoal,
          max: AppConstants.maxReelsGoal,
          onChanged: provider.setReelsGoal,
        ),
      ],
    );
  }
}
