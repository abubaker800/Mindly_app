import 'dart:convert';

import 'package:flutter/services.dart';

import '../../models/reel_schedule.dart';

/// Scroll counts for one local day, per package.
class DayScrolls {
  const DayScrolls({required this.day, required this.counts});

  final DateTime day;
  final Map<String, int> counts;

  int get total => counts.values.fold(0, (a, b) => a + b);
}

/// What the native scroll counter needs to know (it runs without Flutter).
class ScrollConfig {
  const ScrollConfig({
    required this.packages,
    required this.bubble,
    required this.tasksToday,
    required this.tasksDay,
    required this.recoveryPerTask,
    required this.freshMax,
    required this.normalMax,
    required this.tiredMax,
    this.reelLimit = 0,
    this.nudgeEvery = 0,
    this.schedules = const <ReelSchedule>[],
  });

  /// Apps whose scrolls count. Empty = the counter does nothing.
  final List<String> packages;
  final bool bubble;
  final int tasksToday;
  final String tasksDay;
  final int recoveryPerTask;
  final int freshMax;
  final int normalMax;
  final int tiredMax;

  /// Full-screen message after this many scrolls a day (0 = off).
  final int reelLimit;

  /// A short message from the brain every this many scrolls (0 = off).
  final int nudgeEvery;
  final List<ReelSchedule> schedules;

  /// JSON matching `ScrollConfig.fromJson` in `ScrollStore.kt`.
  String encode() => jsonEncode(<String, Object>{
        'reelLimit': reelLimit,
        'nudgeEvery': nudgeEvery,
        'schedules': <Map<String, Object>>[
          for (final ReelSchedule s in schedules)
            if (s.enabled) s.toJson(),
        ],
        'packages': <String>[...packages]..sort(),
        'bubble': bubble,
        'tasksToday': tasksToday,
        'tasksDay': tasksDay,
        'recoveryPerTask': recoveryPerTask,
        'freshMax': freshMax,
        'normalMax': normalMax,
        'tiredMax': tiredMax,
      });
}

/// The optional scroll counter and floating brain (accessibility service).
abstract class ScrollService {
  /// Whether the user turned on "Mindly scroll counter" in Accessibility.
  Future<bool> isEnabled();

  /// Opens Android's Accessibility settings.
  Future<bool> openSettings();

  Future<void> syncConfig(ScrollConfig config);

  /// The last [days] days of scroll counts, today first.
  Future<List<DayScrolls>> history(int days);

  Future<void> clear();
}

/// Talks to `ScrollChannel.kt`.
class AndroidScrollService implements ScrollService {
  static const MethodChannel _channel = MethodChannel('com.mindly/scrolls');

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> isEnabled() async => await _call<bool>('isEnabled') ?? false;

  @override
  Future<bool> openSettings() async =>
      await _call<bool>('openSettings') ?? false;

  @override
  Future<void> syncConfig(ScrollConfig config) =>
      _call<bool>('syncConfig', <String, Object?>{'config': config.encode()});

  @override
  Future<List<DayScrolls>> history(int days) async {
    final List<Object?> raw =
        await _call<List<Object?>>('getHistory', <String, Object?>{
              'days': days,
            }) ??
            const <Object?>[];
    return <DayScrolls>[
      for (final Object? item in raw)
        if (item is Map && item['day'] is num)
          DayScrolls(
            day: DateTime.fromMillisecondsSinceEpoch(
                (item['day']! as num).toInt()),
            counts: <String, int>{
              if (item['counts'] is Map)
                for (final MapEntry<Object?, Object?> e
                    in (item['counts']! as Map).entries)
                  if (e.key is String && e.value is num)
                    e.key! as String: (e.value! as num).toInt(),
            },
          ),
    ];
  }

  @override
  Future<void> clear() => _call<bool>('clear');
}
