import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/brain_mood.dart';
import '../../models/monitored_app.dart';
import '../../models/task_category.dart';
import '../../providers/monitoring_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/brain_mascot/brain_mascot.dart';
import '../../widgets/buttons/primary_button.dart';
import '../../widgets/cards/info_note.dart';
import '../../widgets/cards/usage_access_card.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/limits_form.dart';
import '../../widgets/common/name_field.dart';
import '../../widgets/common/task_category_tile.dart';
import '../app_management/app_selection_screen.dart';
import 'intro_page.dart';

/// First-run flow: 4 intro pages, then 3 setup pages.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _pageCount = 8;
  static const int _categoriesPage = 4;

  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _next() {
    if (_page < _pageCount - 1) {
      _goTo(_page + 1);
    } else {
      context.read<SettingsProvider>().completeOnboarding();
    }
  }

  void _back() {
    if (_page > 0) _goTo(_page - 1);
  }

  String get _nextLabel {
    if (_page == 0) return 'Get started';
    if (_page == _pageCount - 1) return 'Start using Mindly';
    return 'Next';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final bool canContinue =
        _page != _categoriesPage || settings.selectedCategoryIds.isNotEmpty;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (_page < _categoriesPage)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: TextButton(
                        onPressed: () => _goTo(_categoriesPage),
                        child: const Text('Skip intro'),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  const _WelcomePage(),
                  const _HowItWorksPage(),
                  const _MascotPage(),
                  const _TaskUnlockPage(),
                  _CategoriesPage(selectedIds: settings.selectedCategoryIds),
                  const _LimitsPage(),
                  const _AppsPage(),
                  const _PermissionsPage(),
                ],
              ),
            ),
            _BottomBar(
              page: _page,
              pageCount: _pageCount,
              nextLabel: _nextLabel,
              onNext: canContinue ? _next : null,
              onBack: _page > 0 ? _back : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.page,
    required this.pageCount,
    required this.nextLabel,
    required this.onNext,
    required this.onBack,
  });

  final int page;
  final int pageCount;
  final String nextLabel;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < pageCount; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == page ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (onBack != null) ...[
                TextButton(onPressed: onBack, child: const Text('Back')),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: PrimaryButton(label: nextLabel, onPressed: onNext),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) {
    return const IntroPage(
      hero: BrainMascot(mood: BrainMood.fresh, size: 250),
      title: 'Welcome to Mindly',
      body: '${AppConstants.tagline}\n'
          'A friendly companion that helps you scroll less and do more of what matters.',
    );
  }
}

class _HowItWorksPage extends StatelessWidget {
  const _HowItWorksPage();

  @override
  Widget build(BuildContext context) {
    return const IntroPage(
      title: 'Less scrolling, more living',
      body:
          'Mindly does not just block apps. It helps you build better habits.',
      children: [
        FeatureRow(
          icon: Icons.timer_outlined,
          title: 'Set daily limits',
          description: 'Choose a daily time limit for each app you monitor.',
        ),
        FeatureRow(
          icon: Icons.notifications_active_outlined,
          title: 'Get gentle warnings',
          description: 'Mindly nudges you before your time runs out.',
        ),
        FeatureRow(
          icon: Icons.bolt_rounded,
          title: 'Earn your time back',
          description: 'Finish a quick, healthy task to unlock more time.',
        ),
      ],
    );
  }
}

class _MascotPage extends StatefulWidget {
  const _MascotPage();

  @override
  State<_MascotPage> createState() => _MascotPageState();
}

class _MascotPageState extends State<_MascotPage> {
  BrainMood _mood = BrainMood.fresh;

  @override
  Widget build(BuildContext context) {
    return IntroPage(
      hero: BrainMascot(mood: _mood, size: 230),
      title: 'Meet your brain',
      body: 'It mirrors your scrolling habits. Scroll less and it stays fresh. '
          'Scroll a lot and it gets tired. Tap a mood to preview it.',
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final BrainMood mood in BrainMood.values)
              ChoiceChip(
                label: Text(mood.label),
                selected: _mood == mood,
                showCheckmark: false,
                selectedColor: AppColors.primary,
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: _mood == mood ? AppColors.primary : AppColors.border,
                ),
                labelStyle: TextStyle(
                  color: _mood == mood ? Colors.white : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _mood = mood),
              ),
          ],
        ),
      ],
    );
  }
}

class _TaskUnlockPage extends StatelessWidget {
  const _TaskUnlockPage();

  @override
  Widget build(BuildContext context) {
    return const IntroPage(
      title: 'Earn your scroll time',
      body: 'When your limit is reached, Mindly asks for a small task first.',
      children: [
        FeatureRow(
          icon: Icons.hourglass_bottom_rounded,
          title: 'Your time is up',
          description:
              'You get a friendly "Your scrolling time is over!" reminder.',
        ),
        FeatureRow(
          icon: Icons.directions_walk_rounded,
          title: 'Do a quick task',
          description:
              'Walk 500 steps, study for 15 minutes, read or meditate.',
        ),
        FeatureRow(
          icon: Icons.lock_open_rounded,
          title: 'Get temporary access',
          description:
              'Enjoy a short, set amount of time. Then the limit applies again.',
        ),
      ],
    );
  }
}

class _CategoriesPage extends StatelessWidget {
  const _CategoriesPage({required this.selectedIds});

  final List<String> selectedIds;

  @override
  Widget build(BuildContext context) {
    final SettingsProvider provider = context.read<SettingsProvider>();
    return IntroPage(
      title: 'What would you like to do?',
      body: 'Pick the activities you are happy to do. Choose at least one.',
      children: [
        for (final TaskCategory c in TaskCatalog.categories)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TaskCategoryTile(
              category: c,
              selected: selectedIds.contains(c.id),
              onTap: () {
                // Next stays disabled until one category is picked, and the
                // last selected category cannot be removed.
                if (!provider.toggleCategory(c.id)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Keep at least one category selected.'),
                    ),
                  );
                }
              },
            ),
          ),
      ],
    );
  }
}

class _LimitsPage extends StatelessWidget {
  const _LimitsPage();

  @override
  Widget build(BuildContext context) {
    return const IntroPage(
      title: 'Set your limits',
      body: 'You can change all of this later in Settings.',
      children: [NameField(), SizedBox(height: 16), LimitsForm()],
    );
  }
}

class _AppsPage extends StatelessWidget {
  const _AppsPage();

  @override
  Widget build(BuildContext context) {
    final MonitoringProvider monitoring = context.watch<MonitoringProvider>();
    final List<MonitoredApp> apps = monitoring.apps;

    return IntroPage(
      title: 'Choose apps to monitor',
      body: 'Pick the entertainment apps you want Mindly to keep an eye on. '
          'You will set a separate time limit for each one. You can change this at any time.',
      children: [
        if (apps.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MonitoredApp app in apps)
                Chip(
                  avatar: AppIcon(
                    name: app.name,
                    bytes: monitoring.iconFor(app.packageName),
                    size: 22,
                  ),
                  label: Text(
                      '${app.name} · ${formatMinutes(app.dailyLimitMinutes)}'),
                  backgroundColor: AppColors.lavender,
                  side: BorderSide.none,
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AppSelectionScreen(),
              ),
            ),
            icon: Icon(apps.isEmpty ? Icons.add_rounded : Icons.edit_rounded),
            label: Text(apps.isEmpty ? 'Choose apps' : 'Change apps'),
          ),
        ),
        const SizedBox(height: 12),
        const InfoNote(
          text: 'You can skip this and choose apps later from the Home screen.',
        ),
      ],
    );
  }
}

class _PermissionsPage extends StatelessWidget {
  const _PermissionsPage();

  @override
  Widget build(BuildContext context) {
    return const IntroPage(
      title: 'Permissions, explained',
      body: 'Mindly asks for nothing right now. Each permission is requested '
          'only when you switch on the feature that needs it.',
      children: [
        FeatureRow(
          icon: Icons.bar_chart_rounded,
          title: 'Usage access',
          description: 'Lets Mindly see how long you use the apps you choose. '
              'You grant it in Android settings.',
        ),
        FeatureRow(
          icon: Icons.notifications_none_rounded,
          title: 'Notifications',
          description:
              'Sends a warning before your limit and when it is reached. '
              'Asked when you turn on Limit reminders in Settings.',
        ),
        FeatureRow(
          icon: Icons.directions_run_rounded,
          title: 'Physical activity',
          description: 'Counts your steps for walking tasks.',
        ),
        FeatureRow(
          icon: Icons.layers_outlined,
          title: 'Display over other apps (optional)',
          description:
              'Lets the "time is over" reminder appear on top of an app. '
              'Without it you get a notification instead.',
        ),
        InfoNote(
          text: 'Android does not let apps silently lock other apps. Mindly '
              'reminds and nudges you. It will never claim an app is fully blocked.',
          icon: Icons.shield_outlined,
        ),
        SizedBox(height: 16),
        UsageAccessCard(),
      ],
    );
  }
}
