import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/features.dart';
import '../../core/theme/app_colors.dart';
import '../../models/app_settings.dart';
import '../../models/monitored_app.dart';
import '../../models/brain_mood.dart';
import '../../models/reels.dart';
import '../../providers/monitoring_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/common/app_icon.dart';
import 'schedules_screen.dart';
import 'scroll_counter_consent.dart';

/// Phase 5: how the reels counter works, and its settings.
class ReelsSettingsScreen extends StatefulWidget {
  const ReelsSettingsScreen({super.key});

  @override
  State<ReelsSettingsScreen> createState() => _ReelsSettingsScreenState();
}

class _ReelsSettingsScreenState extends State<ReelsSettingsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from Android settings: check whether the counter was turned on.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<ProgressProvider>().refreshScrolls();
    }
  }

  Future<void> _select(ReelsMode mode) async {
    final SettingsProvider provider = context.read<SettingsProvider>();
    final ProgressProvider progress = context.read<ProgressProvider>();
    await provider.setReelsMode(mode);
    if (mode == ReelsMode.scrolls &&
        !progress.scrollCounterEnabled &&
        mounted) {
      await turnOnScrollCounter(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final SettingsProvider provider = context.watch<SettingsProvider>();
    final AppSettings settings = provider.settings;
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final List<MonitoredApp> apps = monitoring.apps;
    final Set<String> counted = settings.reelsPackages(
      apps.map((a) => a.packageName),
    );
    final bool counterOn = context.select<ProgressProvider, bool>(
      (p) => p.scrollCounterEnabled,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Reels counter'),
        backgroundColor: AppColors.background,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          InfoNote(
            text: 'Android has no way for other apps to see how many reels you '
                'watch in Instagram, TikTok or YouTube, and Mindly never reads '
                'your screen. Choose how to count: an estimate from app time'
                '${Features.scrollCounter ? ', your own count, or Mindly\'s scroll counter (counts swipes)' : ' or your own count'}. '
                'The number is always labelled.',
            icon: Icons.info_outline,
          ),
          const SizedBox(height: 16),
          SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: RadioGroup<ReelsMode>(
              groupValue: settings.reelsMode,
              onChanged: (m) {
                if (m != null) _select(m);
              },
              child: Column(
                children: [
                  for (final ReelsMode m in ReelsMode.values)
                    if (Features.scrollCounter || m != ReelsMode.scrolls)
                    RadioListTile<ReelsMode>(
                      value: m,
                      title: Text(m.label),
                      subtitle: Text(switch (m) {
                        ReelsMode.estimated =>
                          'Time in short-video apps ÷ seconds per reel. '
                              'Automatic, but approximate.',
                        ReelsMode.manual =>
                          'Tap + on the dashboard for each reel. Exact if '
                              'you keep it up.',
                        ReelsMode.scrolls =>
                          'Counts each swipe in your chosen apps and shows '
                              'the brain on top of them. Needs the Mindly '
                              'scroll counter in Accessibility.',
                      }),
                    ),
                ],
              ),
            ),
          ),
          if (settings.reelsMode == ReelsMode.scrolls) ...[
            const SizedBox(height: 16),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        counterOn
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        color:
                            counterOn ? AppColors.success : AppColors.warning,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          counterOn
                              ? 'Scroll counter is on'
                              : 'Scroll counter is off',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey<String>('scroll-counter-toggle'),
                        onPressed: () => counterOn
                            ? context
                                .read<ProgressProvider>()
                                .openScrollCounterSettings()
                            : turnOnScrollCounter(context),
                        child: Text(counterOn ? 'Settings' : 'Turn on'),
                      ),
                    ],
                  ),
                  const Divider(height: 20, color: AppColors.border),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: settings.brainBubble,
                    onChanged: provider.setBrainBubble,
                    title: const Text('Show the brain on top'),
                    subtitle: const Text(
                      'A small brain floats over your chosen apps with '
                      'today\'s scrolls. Drag it to move it; tap it to open '
                      'Mindly.',
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (settings.reelsMode == ReelsMode.scrolls) ...[
            const SizedBox(height: 16),
            SectionCard(
              key: const ValueKey<String>('reel-limit-card'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reel limit',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'When you pass this many scrolls in a day, a full-screen '
                    'message covers the app. Completing a task gives you '
                    '${BrainMoodLogic.recoveryPerTask} scrolls back.',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final int n in AppConstants.reelLimitOptions)
                        ChoiceChip(
                          label: Text(n == 0 ? 'Off' : '$n'),
                          selected: settings.reelLimit == n,
                          onSelected: (_) => provider.setReelLimit(n),
                        ),
                    ],
                  ),
                  const Divider(height: 28, color: AppColors.border),
                  Text(
                    'Brain nudges',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'The brain says a short message every few scrolls, and '
                    'warns you when you are close to your limit. Needs '
                    '"Show the brain on top".',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final int n in AppConstants.nudgeEveryOptions)
                        ChoiceChip(
                          label: Text(n == 0 ? 'Off' : 'Every $n'),
                          selected: settings.nudgeEvery == n,
                          onSelected: (_) => provider.setNudgeEvery(n),
                        ),
                    ],
                  ),
                  const Divider(height: 28, color: AppColors.border),
                  ListTile(
                    key: const ValueKey<String>('schedules-entry'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.schedule_rounded,
                      color: AppColors.primary,
                    ),
                    title: const Text('Schedules'),
                    subtitle: Text(
                      settings.schedules.isEmpty
                          ? 'Bedtime, study hours, weekends'
                          : '${settings.schedules.length} set up',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SchedulesScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (settings.reelsMode == ReelsMode.estimated) ...[
            const SizedBox(height: 16),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Average time per reel',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Example: 10 minutes at ${settings.secondsPerReel} s per '
                    'reel ≈ ${600 ~/ settings.secondsPerReel} reels.',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final int s in AppConstants.secondsPerReelOptions)
                        ChoiceChip(
                          label: Text('$s s'),
                          selected: settings.secondsPerReel == s,
                          onSelected: (_) => provider.setSecondsPerReel(s),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (settings.reelsMode != ReelsMode.manual) ...[
            const SizedBox(height: 16),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    settings.reelsMode == ReelsMode.scrolls
                        ? 'Apps where scrolls count'
                        : 'Apps counted as reels',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    settings.reelsMode == ReelsMode.scrolls
                        ? 'Scrolls in other apps are never counted, and the '
                            'brain only appears in these apps.'
                        : 'All time in these apps counts, including messages '
                            'and long videos, so the estimate can be high.',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (apps.isEmpty)
                    Text(
                      'Choose monitored apps first (Settings → Monitored '
                      'apps).',
                      style: text.bodyMedium,
                    )
                  else
                    for (final MonitoredApp app in apps)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: counted.contains(app.packageName),
                        secondary: AppIcon(
                          name: app.name,
                          bytes: monitoring.iconFor(app.packageName),
                          size: 36,
                        ),
                        title: Text(app.name),
                        subtitle: ShortVideoApps.known.contains(app.packageName)
                            ? const Text('Short-video app')
                            : null,
                        onChanged: (on) {
                          final Set<String> next = Set<String>.of(counted);
                          if (on == true) {
                            next.add(app.packageName);
                          } else {
                            next.remove(app.packageName);
                          }
                          provider.setReelsApps(next.toList());
                        },
                      ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Your daily reels goal is under Settings → Manage limits. The '
            'brain\'s mood follows your reels, and each completed task gives '
            'it back some energy.',
            style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
