import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/app_settings.dart';
import '../../models/guard_status.dart';
import '../../models/monitored_app.dart';
import '../../providers/guard_provider.dart';
import '../../providers/monitoring_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/usage_access_card.dart';
import '../app_management/manage_apps_screen.dart';

/// Phase 3 setup: limit warnings, the "time is over" screen, and what each
/// permission is for. Nothing is requested without explaining it first.
class LimitGuardScreen extends StatelessWidget {
  const LimitGuardScreen({super.key});

  Future<void> _toggle(BuildContext context, bool value) async {
    final GuardProvider guard = context.read<GuardProvider>();
    final MonitoringProvider monitoring = context.read<MonitoringProvider>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    if (!value) {
      await guard.setEnabled(false);
      return;
    }
    if (!guard.status.supported) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Limit reminders need an Android phone.')),
      );
      return;
    }
    if (monitoring.status != UsageAccessStatus.granted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Turn on Usage access first (below).')),
      );
      return;
    }
    if (!monitoring.hasApps) {
      messenger.showSnackBar(
        const SnackBar(
            content: Text('Choose at least one app to monitor first.')),
      );
      return;
    }
    if (!guard.status.notificationsAllowed) {
      final bool ok = await _explainNotifications(context);
      if (!ok) return;
      final bool granted = await guard.requestNotifications();
      if (!granted) {
        messenger.showSnackBar(
          SnackBar(
            content: const Text(
              'Notifications are off, so you won\'t get warnings. You can '
              'turn them on in Android Settings.',
            ),
            action: SnackBarAction(
              label: 'Settings',
              onPressed: guard.openNotificationSettings,
            ),
          ),
        );
      }
    }
    await guard.setEnabled(true);
  }

  Future<bool> _explainNotifications(BuildContext context) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow notifications'),
        content: const Text(
          'Mindly uses notifications to warn you before an app\'s limit runs '
          'out and to tell you when it is reached.\n\nAndroid also shows a '
          'small permanent notification while Mindly checks your limits, so '
          'you always know it is running.',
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
    return ok == true;
  }

  Future<void> _explainOverlay(BuildContext context) async {
    final GuardProvider guard = context.read<GuardProvider>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Show the "time is over" screen'),
        content: const Text(
          'Android only lets an app open a screen over another app if you '
          'allow "Display over other apps".\n\nWith it, Mindly shows its '
          'reminder screen when you open an app that is past its limit. '
          'Without it, you get a notification instead.\n\nAndroid Settings '
          'opens next: find Mindly and turn the switch on.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!await guard.openOverlaySettings()) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open Settings. Search for "Display over other apps".',
          ),
        ),
      );
    }
  }

  Future<void> _openBattery(BuildContext context) async {
    final GuardProvider guard = context.read<GuardProvider>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keep reminders reliable'),
        content: const Text(
          'To save battery, Android (and especially some brands like Xiaomi, '
          'Oppo, Vivo, Huawei and Samsung) may pause apps in the background. '
          'That can delay or stop Mindly\'s warnings.\n\nIn the list that '
          'opens, choose "All apps", find Mindly and select "Don\'t optimize" '
          '(or "Unrestricted").',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!await guard.openBatterySettings()) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
              'Could not open Settings. Search for "Battery optimization".'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final GuardProvider guard = context.watch<GuardProvider>();
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final AppSettings settings = context.watch<SettingsProvider>().settings;
    final GuardStatus status = guard.status;
    final bool enabled = settings.limitGuardEnabled;
    final int exampleLimit = monitoring.apps.isNotEmpty
        ? monitoring.apps.first.dailyLimitMinutes
        : AppConstants.defaultAppLimitMinutes;

    return Scaffold(
      appBar: AppBar(title: const Text('Limit reminders')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SectionCard(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: enabled,
              onChanged: (v) => _toggle(context, v),
              title: Text(
                'Warnings and reminders',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                !enabled
                    ? 'Off'
                    : status.running
                        ? 'On · checking your apps'
                        : 'On · waiting for what\'s needed below',
              ),
            ),
          ),
          if (enabled &&
              !status.running &&
              monitoring.status == UsageAccessStatus.granted &&
              monitoring.hasApps &&
              guard.loaded) ...[
            const SizedBox(height: 12),
            const InfoNote(
              icon: Icons.sync_problem_rounded,
              text:
                  'The background check is not running yet. Leave this screen '
                  'and come back, or restart Mindly.',
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'What Mindly needs',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          const UsageAccessCard(),
          const SizedBox(height: 10),
          _NeedRow(
            icon: Icons.apps_rounded,
            title: 'Apps to watch',
            subtitle: monitoring.hasApps
                ? '${monitoring.apps.length} selected'
                : 'None selected yet',
            ok: monitoring.hasApps,
            actionLabel: monitoring.hasApps ? 'Manage' : 'Choose',
            showCheckWhenOk: false,
            onAction: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ManageAppsScreen()),
            ),
          ),
          _NeedRow(
            icon: Icons.notifications_active_outlined,
            title: 'Notifications',
            subtitle: 'For warnings before and at your limit',
            ok: status.notificationsAllowed,
            actionLabel: 'Allow',
            onAction: () async {
              final bool granted = await guard.requestNotifications();
              if (!granted) await guard.openNotificationSettings();
            },
          ),
          _NeedRow(
            icon: Icons.layers_outlined,
            title: 'Display over other apps',
            subtitle: 'Recommended · shows the "time is over" screen',
            ok: status.overlayAllowed,
            actionLabel: 'Allow',
            onAction: () => _explainOverlay(context),
          ),
          _NeedRow(
            icon: Icons.battery_saver_outlined,
            title: 'Battery optimization off',
            subtitle: 'Recommended · keeps checks running on time',
            ok: status.batteryUnrestricted,
            actionLabel: 'Fix',
            onAction: () => _openBattery(context),
          ),
          const SizedBox(height: 20),
          Text(
            'Warnings',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('First warning', style: text.bodyMedium),
                const SizedBox(height: 8),
                _MinuteChoice(
                  options: AppConstants.firstWarningOptions,
                  value: settings.firstWarningMinutes,
                  onChanged: guard.setFirstWarning,
                ),
                const SizedBox(height: 16),
                Text('Second warning', style: text.bodyMedium),
                const SizedBox(height: 8),
                _MinuteChoice(
                  options: AppConstants.secondWarningOptions,
                  value: settings.secondWarningMinutes,
                  onChanged: guard.setSecondWarning,
                ),
                const SizedBox(height: 14),
                Text(
                  warningExample(settings.warningMinutes, exampleLimit),
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const InfoNote(
            icon: Icons.emergency_outlined,
            text: 'Emergency access is always there: '
                '${AppConstants.emergencyAccessMinutes} minutes, up to '
                '${AppConstants.emergencyAccessPerDay} times a day. You can '
                'also turn reminders off here at any time.',
          ),
          const SizedBox(height: 10),
          const InfoNote(
            icon: Icons.shield_outlined,
            text: 'How it works: while your screen is on, Mindly checks every '
                'couple of seconds which app is open. Android does not let '
                'apps close or lock other apps, so Mindly shows a reminder '
                'screen and notifications. It never claims an app is fully '
                'blocked. Usage stays on your phone.',
          ),
        ],
      ),
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.ok,
    required this.actionLabel,
    required this.onAction,
    this.showCheckWhenOk = true,
  });

  /// When false the action button stays visible even if [ok] (e.g. "Manage").
  final bool showCheckWhenOk;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool ok;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style:
                        text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (ok && showCheckWhenOk)
              const Icon(Icons.check_circle_rounded, color: AppColors.success)
            else
              TextButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

class _MinuteChoice extends StatelessWidget {
  const _MinuteChoice({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<int> options;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final int option in options)
          ChoiceChip(
            label: Text(option == 0 ? 'Off' : '$option min before'),
            selected: option == value,
            onSelected: (_) => onChanged(option),
            showCheckmark: false,
            selectedColor: AppColors.lavender,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w600,
              color: option == value
                  ? AppColors.deepPurple
                  : AppColors.textPrimary,
            ),
          ),
      ],
    );
  }
}
