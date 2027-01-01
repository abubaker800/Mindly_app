import 'package:flutter/foundation.dart';

import '../models/activity_log.dart';
import '../models/app_settings.dart';
import '../models/brain_mood.dart';
import '../models/monitored_app.dart';
import '../models/reels.dart';
import '../models/rewards.dart';
import '../models/task_category.dart';
import '../models/today_progress.dart';
import '../services/storage/mindly_store.dart';
import '../services/tasks/scroll_service.dart';
import 'monitoring_provider.dart';
import 'settings_provider.dart';

/// What finishing a task earned.
class TaskReward {
  const TaskReward({required this.coins, required this.bonus});

  final int coins;

  /// Daily-goal bonus earned by this task (0 if none).
  final int bonus;

  int get total => coins + bonus;
}

/// Phases 5 and 6: reels, brain mood and energy, tasks, coins, streak and
/// daily goal.
class ProgressProvider extends ChangeNotifier {
  ProgressProvider({
    required MindlyStore store,
    required SettingsProvider settings,
    required MonitoringProvider monitoring,
    required ScrollService scrolls,
    DateTime Function()? clock,
  })  : _store = store,
        _scrolls = scrolls,
        _settings = settings,
        _monitoring = monitoring,
        _clock = clock ?? DateTime.now,
        _log = store.initialLog {
    _settings.addListener(_recompute);
    _monitoring.addListener(_onMonitoring);
    _recompute();
    refreshScrolls();
  }

  final MindlyStore _store;
  final ScrollService _scrolls;
  final SettingsProvider _settings;
  final MonitoringProvider _monitoring;
  final DateTime Function() _clock;

  ActivityLog _log;

  /// Scroll counter state (scrolls reels mode).
  bool _scrollsEnabled = false;
  int _scrollsToday = 0;
  DateTime? _lastScrollFetch;
  String? _lastScrollConfig;

  /// The user agreed to turn the counter on and was sent to Android
  /// settings: switch to scroll counting once it is on.
  bool _switchToScrollsWhenOn = false;
  TodayProgress _today = const TodayProgress();
  bool _disposed = false;

  TodayProgress get today => _today;

  /// The accessibility scroll counter is turned on in Android settings.
  bool get scrollCounterEnabled => _scrollsEnabled;
  ActivityLog get log => _log;

  /// The reels source for the current settings.
  ReelsSource reelsSource() {
    final AppSettings s = _settings.settings;
    if (s.reelsMode == ReelsMode.manual) return const ManualReelsSource();
    if (s.reelsMode == ReelsMode.scrolls) return const ScrollReelsSource();
    return EstimatedReelsSource(
      packages: reelsPackages(),
      secondsPerReel: s.secondsPerReel,
    );
  }

  Set<String> reelsPackages() => _settings.settings.reelsPackages(<String>[
        for (final MonitoredApp a in _monitoring.apps) a.packageName,
      ]);

  void _recompute() {
    final DateTime now = _clock();
    final DayRecord day = _log.dayOf(now);
    final ReelsSource source = reelsSource();

    final bool usageReadable = _monitoring.status == UsageAccessStatus.granted;
    final Map<String, int> usage = <String, int>{
      for (final String p in reelsPackages()) p: _monitoring.usageMsFor(p),
    };
    final ReelsMode mode = _settings.settings.reelsMode;
    final bool available = switch (mode) {
      ReelsMode.estimated => usageReadable,
      ReelsMode.manual => true,
      ReelsMode.scrolls => _scrollsEnabled,
    };
    final int reels = available
        ? source.countFor(
            usageMs: usage,
            manualCount: day.manualReels,
            scrollCount: _scrollsToday,
          )
        : 0;

    final int effective =
        BrainMoodLogic.effectiveReels(reels, day.tasks.length);
    _today = TodayProgress(
      reelsCount: reels,
      reelsIsEstimate: source.isEstimate,
      reelsAvailable: available,
      tasksCompleted: day.tasks.length,
      streakDays: Rewards.currentStreak(_log, now),
      coins: Rewards.totalCoins(_log),
      coinsToday: day.coins,
      goalReached: day.goalReached,
      energy: BrainMoodLogic.energy(effective),
      mood: BrainMoodLogic.fromReels(effective),
    );
    _syncScrollConfig(now, day.tasks.length);
    if (!_disposed) notifyListeners();
  }

  // ---- scroll counter -----------------------------------------------------

  void _onMonitoring() {
    _recompute();
    // Monitoring refreshes every 30 s while Mindly is open: pick up new
    // scrolls at the same pace.
    refreshScrolls(minGap: const Duration(seconds: 5));
  }

  /// Reads whether the counter is on and today's scrolls from Android.
  Future<void> refreshScrolls({Duration minGap = Duration.zero}) async {
    final DateTime now = _clock();
    final DateTime? last = _lastScrollFetch;
    if (last != null && now.difference(last) < minGap) return;
    _lastScrollFetch = now;
    final bool enabled = await _scrolls.isEnabled();
    int today = 0;
    if (enabled) {
      final List<DayScrolls> h = await _scrolls.history(1);
      if (h.isNotEmpty && dayKey(h.first.day) == dayKey(now)) {
        today = h.first.total;
      }
    }
    if (_disposed) return;
    if (enabled && _switchToScrollsWhenOn) {
      _switchToScrollsWhenOn = false;
      if (_settings.settings.reelsMode != ReelsMode.scrolls) {
        await _settings.setReelsMode(ReelsMode.scrolls);
      }
    }
    if (enabled != _scrollsEnabled || today != _scrollsToday) {
      _scrollsEnabled = enabled;
      _scrollsToday = today;
      _recompute();
    }
  }

  /// Opens Android's Accessibility settings to turn the counter on or off.
  Future<bool> openScrollCounterSettings() => _scrolls.openSettings();

  /// After the user agreed to the explanation: open settings, and switch to
  /// scroll counting as soon as the counter is on.
  Future<bool> startScrollCounterSetup() {
    _switchToScrollsWhenOn = true;
    return _scrolls.openSettings();
  }

  /// Tells the native counter which apps to count, whether to show the
  /// brain, and how many tasks were done today (for its mood).
  void _syncScrollConfig(DateTime now, int tasksToday) {
    final AppSettings s = _settings.settings;
    const BrainThresholds t = BrainThresholds();
    final ScrollConfig config = ScrollConfig(
      packages: s.reelsMode == ReelsMode.scrolls
          ? reelsPackages().toList()
          : const <String>[],
      bubble: s.brainBubble,
      tasksToday: tasksToday,
      tasksDay: dayKey(now),
      recoveryPerTask: BrainMoodLogic.recoveryPerTask,
      freshMax: t.freshMax,
      normalMax: t.normalMax,
      tiredMax: t.tiredMax,
      reelLimit: s.reelLimit,
      nudgeEvery: s.nudgeEvery,
      schedules: s.schedules,
    );
    final String encoded = config.encode();
    if (encoded == _lastScrollConfig) return;
    _lastScrollConfig = encoded;
    _scrolls.syncConfig(config);
  }

  void _setLog(ActivityLog next) {
    _log = next;
    _recompute();
  }

  /// Records a finished task and awards coins (and the daily-goal bonus).
  Future<TaskReward> recordTask(
    TaskItem task, {
    String? categoryId,
    int steps = 0,
    String? unlockedApp,
  }) async {
    final DateTime now = _clock();
    final DayRecord day = _log.dayOf(now);
    final int coins = Rewards.coinsNow(task, day);
    final TaskRecord record = TaskRecord(
      taskId: task.id,
      at: now,
      coins: coins,
      steps: steps,
      unlockedApp: unlockedApp,
      title: task.title,
      categoryId: categoryId,
      verification: task.verification,
    );
    final int bonus =
        !day.goalReached && day.tasks.length + 1 >= Rewards.dailyGoalTasks
            ? Rewards.dailyGoalBonus
            : 0;
    final int id =
        await _store.addRecord(dayKey(now), record, goalBonus: bonus);
    // Read the day again: reels may have been counted while saving.
    final DayRecord latest = _log.dayOf(now);
    _setLog(
      _log.withDay(
        now,
        latest.copyWith(
          tasks: <TaskRecord>[...latest.tasks, record.withId(id)],
          goalBonus: bonus > 0 ? bonus : null,
        ),
      ),
    );
    return TaskReward(coins: coins, bonus: bonus);
  }

  /// Manual reels mode: adds (or with a negative [delta], removes) reels.
  Future<void> addManualReels(int delta) async {
    final DateTime now = _clock();
    final DayRecord day = _log.dayOf(now);
    final int next = (day.manualReels + delta).clamp(0, 9999);
    _setLog(_log.withDay(now, day.copyWith(manualReels: next)));
    await _store.setManualReels(dayKey(now), next);
  }

  /// Saves a note on a history entry. An empty note removes it.
  Future<void> setNote(TaskRecord record, String note) async {
    final String? value = note.trim().isEmpty ? null : note.trim();
    await _store.setNote(record.id!, value);
    _replaceRecord(record.id!, (r) => r.withNote(value));
  }

  /// Deletes an entry from the history. Coins and streaks don't change.
  Future<void> deleteRecord(TaskRecord record) async {
    await _store.hideRecord(record.id!);
    _replaceRecord(record.id!, (r) => r.asHidden());
  }

  void _replaceRecord(int id, TaskRecord Function(TaskRecord) change) {
    _setLog(
      ActivityLog(<String, DayRecord>{
        for (final MapEntry<String, DayRecord> e in _log.days.entries)
          e.key: e.value.copyWith(
            tasks: <TaskRecord>[
              for (final TaskRecord t in e.value.tasks)
                t.id == id ? change(t) : t,
            ],
          ),
      }),
    );
  }

  /// Re-reads the date (e.g. after midnight while the app stayed open) and
  /// the scroll counter.
  void refresh() {
    _recompute();
    refreshScrolls();
  }

  Future<void> reset() async {
    _log = ActivityLog.empty;
    await _store.clearHistory();
    await _scrolls.clear();
    _scrollsToday = 0;
    _recompute();
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.removeListener(_recompute);
    _monitoring.removeListener(_onMonitoring);
    super.dispose();
  }
}
