import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'models/guard_status.dart';
import 'models/monitored_app.dart';
import 'providers/custom_tasks_provider.dart';
import 'providers/guard_provider.dart';
import 'providers/monitoring_provider.dart';
import 'providers/progress_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/stats_provider.dart';
import 'providers/unlock_task_provider.dart';
import 'screens/home/home_shell.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/restriction/restriction_screen.dart';
import 'services/restriction/android_guard_service.dart';
import 'services/restriction/guard_service.dart';
import 'services/storage/mindly_store.dart';
import 'services/storage/monitored_apps_storage.dart';
import 'services/storage/settings_storage.dart';
import 'services/tasks/scroll_service.dart';
import 'services/tasks/step_service.dart';
import 'services/usage_tracking/android_usage_service.dart';
import 'services/usage_tracking/usage_service.dart';

/// Root widget: wires up state and picks onboarding or the main app.
class MindlyApp extends StatelessWidget {
  const MindlyApp({
    super.key,
    required this.storage,
    required this.store,
    this.usageService,
    this.guardService,
    this.stepService,
    this.scrollService,
    this.clock,
    this.useGoogleFonts = true,
  });

  final SettingsStorage storage;

  /// Custom tasks and history.
  final MindlyStore store;

  /// Defaults to the real Android implementation. Tests pass their own.
  final UsageService? usageService;

  /// Phase 3 limit guard. Defaults to the real Android implementation.
  final GuardService? guardService;

  /// Phase 4 step counting. Defaults to the real Android implementation.
  final StepService? stepService;

  /// Scroll counter and floating brain. Defaults to the Android implementation.
  final ScrollService? scrollService;

  /// Current time. Tests pass a controllable clock.
  final DateTime Function()? clock;

  /// Set to false in tests to avoid downloading fonts.
  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context) {
    final UsageService usage = usageService ?? AndroidUsageService();
    final ScrollService scrolls = scrollService ?? AndroidScrollService();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(storage),
        ),
        ChangeNotifierProvider<MonitoringProvider>(
          create: (_) => MonitoringProvider(
            service: usage,
            storage: MonitoredAppsStorage(storage.prefs),
          ),
        ),
        ChangeNotifierProvider<ProgressProvider>(
          create: (ctx) => ProgressProvider(
            store: store,
            settings: ctx.read<SettingsProvider>(),
            monitoring: ctx.read<MonitoringProvider>(),
            scrolls: scrolls,
            clock: clock,
          ),
        ),
        ChangeNotifierProvider<CustomTasksProvider>(
          create: (_) => CustomTasksProvider(store),
        ),
        ChangeNotifierProvider<GuardProvider>(
          create: (ctx) => GuardProvider(
            service: guardService ?? AndroidGuardService(),
            settings: ctx.read<SettingsProvider>(),
            monitoring: ctx.read<MonitoringProvider>(),
          ),
        ),
        ChangeNotifierProvider<UnlockTaskProvider>(
          create: (ctx) => UnlockTaskProvider(
            steps: stepService ?? AndroidStepService(),
            prefs: storage.prefs,
            guard: ctx.read<GuardProvider>(),
            monitoring: ctx.read<MonitoringProvider>(),
            settings: ctx.read<SettingsProvider>(),
            progress: ctx.read<ProgressProvider>(),
            customTasks: ctx.read<CustomTasksProvider>(),
            clock: clock,
          ),
        ),
        ChangeNotifierProvider<StatsProvider>(
          create: (ctx) => StatsProvider(
            service: usage,
            scrolls: scrolls,
            settings: ctx.read<SettingsProvider>(),
            monitoring: ctx.read<MonitoringProvider>(),
            progress: ctx.read<ProgressProvider>(),
            clock: clock,
          ),
        ),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(useGoogleFonts: useGoogleFonts),
        home: const _RootGate(),
      ),
    );
  }
}

class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> with WidgetsBindingObserver {
  late final MonitoringProvider _monitoring;
  late final GuardProvider _guard;

  /// Package whose "time is over" screen is currently open.
  String? _showingRestriction;

  @override
  void initState() {
    super.initState();
    _monitoring = context.read<MonitoringProvider>();
    _guard = context.read<GuardProvider>();
    WidgetsBinding.instance.addObserver(this);
    _monitoring.startAutoRefresh();
    _guard.restriction.addListener(_onRestriction);
    // A request may already be waiting (Mindly was opened by the guard).
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRestriction());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Also picks up a permission granted in Android Settings.
      _monitoring.startAutoRefresh();
      // Re-checks notification/overlay/battery status and (re)starts the
      // background check if it can run now.
      _guard.resync();
      // Picks up a new day if Mindly stayed open past midnight.
      context.read<ProgressProvider>().refresh();
    } else if (state == AppLifecycleState.paused) {
      _monitoring.stopAutoRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _guard.restriction.removeListener(_onRestriction);
    _monitoring.stopAutoRefresh();
    super.dispose();
  }

  /// Shows the "time is over" screen when Android asks for it, after
  /// double-checking that the app really is over its limit right now.
  Future<void> _onRestriction() async {
    final RestrictionRequest? request = _guard.restriction.value;
    if (request == null || _showingRestriction != null || !mounted) return;

    final bool onboarded =
        context.read<SettingsProvider>().settings.onboardingComplete;
    if (!onboarded) {
      _guard.clearRestriction();
      return;
    }

    _showingRestriction = request.packageName;
    await _monitoring.refresh();
    await _guard.refreshStatus();
    if (!mounted) {
      _showingRestriction = null;
      return;
    }

    final MonitoredApp? app = _monitoring.appFor(request.packageName);
    final bool stillRestricted = app != null &&
        _guard.isRestricted(app, _monitoring.usedMinutesFor(app.packageName));
    if (!stillRestricted) {
      _showingRestriction = null;
      _guard.clearRestriction();
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => RestrictionScreen(request: request),
      ),
    );
    _showingRestriction = null;
    _guard.clearRestriction();
  }

  @override
  Widget build(BuildContext context) {
    final bool done = context.select<SettingsProvider, bool>(
      (p) => p.settings.onboardingComplete,
    );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: done
          ? const HomeShell(key: ValueKey<String>('home'))
          : const OnboardingScreen(key: ValueKey<String>('onboarding')),
    );
  }
}
