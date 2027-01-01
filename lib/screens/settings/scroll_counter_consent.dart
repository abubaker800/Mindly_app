import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/brain_mood.dart';
import '../../providers/progress_provider.dart';
import '../../widgets/brain_mascot/brain_mascot.dart';

/// Explains the scroll counter (it uses Android's Accessibility service) and
/// only then opens Android settings. This is the "prominent disclosure"
/// Google Play requires before an app asks for accessibility access.
Future<void> turnOnScrollCounter(BuildContext context) async {
  final ProgressProvider progress = context.read<ProgressProvider>();
  final bool? agreed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => const _ConsentSheet(),
  );
  if (agreed != true) return;
  await progress.startScrollCounterSetup();
}

class _ConsentSheet extends StatelessWidget {
  const _ConsentSheet();

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    Widget point(IconData icon, String s, {Color color = AppColors.primary}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 10),
              Expanded(
                  child:
                      Text(s, style: text.bodyMedium?.copyWith(height: 1.4))),
            ],
          ),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: BrainMascot(mood: BrainMood.fresh, size: 110)),
            const SizedBox(height: 8),
            Text(
              'Count your scrolls',
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'To count scrolls and show the brain on top of your apps, '
              'Mindly uses Android\'s Accessibility service. Please read what '
              'that means:',
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            point(
                Icons.swipe_vertical_rounded,
                'Mindly counts each swipe in the apps you chose (for example '
                'Instagram or TikTok). Scrolling a feed counts too.'),
            point(
                Icons.psychology_rounded,
                'A small brain floats at the top while you use those apps. It '
                'shows today\'s scrolls and gets tired as they add up. Drag it '
                'anywhere, or tap it to open Mindly.'),
            point(
                Icons.visibility_off_rounded,
                'Mindly only learns which app is open and that a scroll '
                'happened. It cannot read what is on your screen, your '
                'messages or what you type.',
                color: AppColors.success),
            point(Icons.phone_android_rounded,
                'Counts stay on your phone. Nothing is uploaded or shared.',
                color: AppColors.success),
            point(
                Icons.toggle_off_outlined,
                'You can turn it off any time in Android Settings → '
                'Accessibility.'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.lavender,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Next: in Accessibility, open "Installed apps" (or "Downloaded '
                'apps"), tap "Mindly scroll counter" and switch it on.',
                style: text.bodySmall?.copyWith(height: 1.4),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey<String>('scroll-consent-agree'),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Agree and open settings'),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Not now'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
