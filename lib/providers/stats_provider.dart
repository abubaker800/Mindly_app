import 'package:flutter/foundation.dart';

import '../models/activity_log.dart';
import '../models/monitored_app.dart';
import '../models/reels.dart';
import '../models/rewards.dart';
import '../services/tasks/scroll_service.dart';
import '../services/usage_tracking/usage_service.dart';
import 'monitoring_provider.dart';
import 'progress_provider.dart';
import 'settings_provider.dart';

/// One day in the statistics.
class DayStats {
  const DayStats({
    required this.day,
    required this.usageMs,
    required this.reels,
    required this.tasks,
    required this.goalReached,
    required this.coins,
  });

  final DateTime day;

  /// Per monitored app. Empty if Android has no data for that day.
  final Map<String, int> usageMs;
  final int reels;
  final int tasks;
  final bool goalReached;
  final int coins;

  int get screenMinutes => usageMs.values.fold(0, (a, b) => a + b) ~/ 60000;

  /// Anything recorded for this day (usage, reels or tasks).
  bool get hasData => usageMs.isNotEmpty || reels > 0 || tasks > 0;
}

/// Seven days compared with the seven before them, for the weekly report.
class WeeklyReport {
  const WeeklyReport({
    required this.days,
    required this.previous,
    required this.reelsGoal,
  });

  /// This week, oldest first, ending today.
  final List<DayStats> days;

  /// The 7 days before [days], oldest first.
  final List<DayStats> previous;
  final int reelsGoal;

  int get screenMinutes => days.fold(0, (s, d) => s + d.screenMinutes);
  int get previousScreenMinutes =>
      previous.fold(0, (s, d) => s + d.screenMinutes);

  /// Android may not have records for last week, so only compare real data.
  bool get canCompareScreenTime =>
      previous.any((d) => d.usageMs.isNotEmpty) && previousScreenMinutes > 0;

  /// Minutes less than the week before (0 if more or unknown).
  int get minutesSaved => canCompareScreenTime
      ? (previousScreenMinutes - screenMinutes).clamp(0, 1 << 30)
      : 0;

  int get reels => days.fold(0, (s, d) => s + d.reels);
  int get previousReels => previous.fold(0, (s, d) => s + d.reels);
  bool get canCompareReels => previous.any((d) => d.reels > 0);

  int get tasks => days.fold(0, (s, d) => s + d.tasks);
  int get coins => days.fold(0, (s, d) => s + d.coins);
  int get goalDays => days.where((d) => d.goalReached).length;

  /// Days with reels at or under the daily goal.
  int get cleanDays => days.where((d) => d.reels <= reelsGoal).length;

  /// The day with the fewest reels, among days with data.
  DayStats? get calmestDay {
    final List<DayStats> withData = days.where((d) => d.hasData).toList();
    if (withData.isEmpty) return null;
    return withData.reduce((a, b) => b.reels < a.reels ? b : a);
  }

  /// Plain-text summary, for copying and sharing.
  String summary() {
    final StringBuffer b = StringBuffer('My Mindly week\n');
    b.writeln('Screen time: ${_fmt(screenMinutes)}'
        '${canCompareScreenTime ? ' (last week ${_fmt(previousScreenMinutes)})' : ''}');
    b.writeln('Reels / scrolls: $reels');
    b.writeln('Days under my reel goal: $cleanDays/7');
    b.writeln('Tasks done: $tasks');
    if (minutesSaved > 0) {
      b.writeln('Time saved vs last week: ${_fmt(minutesSaved)}');
    }
    return b.toString().trimRight();
  }

  static String _fmt(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}

/// Phase 6: history for the Statistics tab.
///
/// App usage for past days is read from Android's usage events (the same
/// source as today's numbers). Android keeps them for a limited time,
/// usually about a week, so Mindly asks for the last 14 days and shows what
/// it gets. Tasks, coins and manual reels come from Mindly's own log.
class StatsProvider extends ChangeNotifier {
  StatsProvider({
    required UsageService service,
    required ScrollService scrolls,
    required SettingsProvider settings,
    required MonitoringProvider monitoring,
    required ProgressProvider progress,
    DateTime Function()? clock,
  })  : _service = service,
        _scrolls = scrolls,
        _settings = settings,
        _monitoring = monitoring,
        _progress = progress,
        _clock = clock ?? DateTime.now;

  static const int days = 14;

  final UsageService _service;
  final ScrollService _scrolls;
  final SettingsProvider _settings;
  final MonitoringProvider _monitoring;
  final ProgressProvider _progress;
  final DateTime Function() _clock;

  bool _loading = false;
  bool _loaded = false;
  String? _error;
  bool _noAccess = false;
  List<DayUsage> _usage = <DayUsage>[];
  Map<String, int> _scrollsByDay = <String, int>{};
  bool _disposed = false;

  bool get loading => _loading;
  bool get loaded => _loaded;
  String? get error => _error;

  /// Usage access is off, so screen time and the reel estimate are missing.
  bool get noAccess => _noAccess;

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _notify();
    final List<String> packages = <String>[
      for (final MonitoredApp a in _monitoring.apps) a.packageName,
    ];
    try {
      _usage = packages.isEmpty
          ? <DayUsage>[]
          : await _service.getUsageHistoryMs(packages, days);
      _error = null;
      _noAccess = false;
    } on UsagePermissionException {
      _usage = <DayUsage>[];
      _noAccess = true;
    } on UsageServiceException catch (e) {
      _usage = <DayUsage>[];
      _error = e.message;
    } catch (_) {
      _usage = <DayUsage>[];
      _error = 'Could not read usage history right now.';
    }
    try {
      _scrollsByDay = <String, int>{
        for (final DayScrolls d in await _scrolls.history(days))
          dayKey(d.day): d.total,
      };
    } catch (_) {
      _scrollsByDay = <String, int>{};
    }
    _loading = false;
    _loaded = true;
    _notify();
  }

  /// The last [count] days, oldest first, ending today.
  List<DayStats> lastDays(int count) {
    final DateTime today = startOfDay(_clock());
    final ActivityLog log = _progress.log;
    final ReelsSource source = _progress.reelsSource();
    final Map<String, DayUsage> byDay = <String, DayUsage>{
      for (final DayUsage u in _usage) dayKey(u.day): u,
    };

    return <DayStats>[
      for (int i = count - 1; i >= 0; i--)
        () {
          final DateTime day = DateTime(today.year, today.month, today.day - i);
          final DayRecord record = log.dayOf(day);
          final Map<String, int> usage =
              byDay[dayKey(day)]?.usageMs ?? const <String, int>{};
          return DayStats(
            day: day,
            usageMs: usage,
            reels: source.countFor(
              usageMs: usage,
              manualCount: record.manualReels,
              scrollCount: _scrollsByDay[dayKey(day)] ?? 0,
            ),
            tasks: record.tasks.length,
            goalReached: record.goalReached,
            coins: record.coins,
          );
        }(),
    ];
  }

  /// Minutes per monitored app over the last [count] days, most used first.
  List<MapEntry<MonitoredApp, int>> mostUsed(int count) {
    final Map<String, int> totals = <String, int>{};
    for (final DayStats d in lastDays(count)) {
      d.usageMs.forEach((p, ms) => totals[p] = (totals[p] ?? 0) + ms);
    }
    final List<MapEntry<MonitoredApp, int>> out = <MapEntry<MonitoredApp, int>>[
      for (final MonitoredApp a in _monitoring.apps)
        MapEntry<MonitoredApp, int>(a, (totals[a.packageName] ?? 0) ~/ 60000),
    ]..sort((a, b) => b.value.compareTo(a.value));
    return out;
  }

  /// This week against the week before.
  WeeklyReport weeklyReport() {
    final List<DayStats> all = lastDays(14);
    return WeeklyReport(
      days: all.sublist(7),
      previous: all.sublist(0, 7),
      reelsGoal: reelsGoal,
    );
  }

  /// Days in a row (ending today) with reels at or under the daily goal.
  /// Counting starts at the first day with any data, so a new install does
  /// not begin with a made-up streak.
  int get cleanStreak {
    final List<DayStats> all = lastDays(days);
    final int first = all.indexWhere((d) => d.hasData);
    if (first < 0) return 0;
    int streak = 0;
    for (int i = all.length - 1; i >= first; i--) {
      if (all[i].reels > reelsGoal) break;
      streak++;
    }
    return streak;
  }

  bool get reelsAreEstimated => _progress.reelsSource().isEstimate;

  ReelsMode get reelsMode => _settings.settings.reelsMode;

  int get currentStreak => Rewards.currentStreak(_progress.log, _clock());
  int get bestStreak => Rewards.bestStreak(_progress.log);
  int get dailyLimitMinutes => _monitoring.totalLimitMinutes;
  int get reelsGoal => _settings.settings.reelsDailyGoal;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
