import 'dart:convert';

/// A time window (for example "Bedtime" or "Study hours") with its own reel
/// limit. While a schedule is active, the scroll counter uses its limit when
/// that is stricter than the everyday one. A limit of 0 means "no scrolling".
class ReelSchedule {
  const ReelSchedule({
    required this.id,
    required this.name,
    required this.days,
    required this.startMinute,
    required this.endMinute,
    required this.reelLimit,
    this.enabled = true,
  });

  final String id;
  final String name;

  /// Weekdays the schedule starts on, using [DateTime.weekday] (1 = Monday).
  final Set<int> days;

  /// Minutes after midnight. If [endMinute] is not after [startMinute] the
  /// window runs past midnight (for example 22:00 to 07:00).
  final int startMinute;
  final int endMinute;

  /// Reels allowed per day while active. 0 blocks scrolling completely.
  final int reelLimit;
  final bool enabled;

  static const Set<int> everyDay = <int>{1, 2, 3, 4, 5, 6, 7};
  static const Set<int> weekdays = <int>{1, 2, 3, 4, 5};
  static const Set<int> weekend = <int>{6, 7};

  bool get blocksScrolling => reelLimit == 0;

  /// Whether the window is open at [t].
  bool isActiveAt(DateTime t) {
    if (!enabled || days.isEmpty) return false;
    final int minute = t.hour * 60 + t.minute;
    final int today = t.weekday;
    final int yesterday = today == 1 ? 7 : today - 1;
    if (startMinute < endMinute) {
      return days.contains(today) &&
          minute >= startMinute &&
          minute < endMinute;
    }
    // Past midnight (or a 24 h window when start == end).
    if (startMinute == endMinute) return days.contains(today);
    return (days.contains(today) && minute >= startMinute) ||
        (days.contains(yesterday) && minute < endMinute);
  }

  ReelSchedule copyWith({
    String? name,
    Set<int>? days,
    int? startMinute,
    int? endMinute,
    int? reelLimit,
    bool? enabled,
  }) =>
      ReelSchedule(
        id: id,
        name: name ?? this.name,
        days: days ?? this.days,
        startMinute: startMinute ?? this.startMinute,
        endMinute: endMinute ?? this.endMinute,
        reelLimit: reelLimit ?? this.reelLimit,
        enabled: enabled ?? this.enabled,
      );

  Map<String, Object> toJson() => <String, Object>{
        'id': id,
        'name': name,
        'days': <int>[...days]..sort(),
        'start': startMinute,
        'end': endMinute,
        'limit': reelLimit,
        'enabled': enabled,
      };

  String encode() => jsonEncode(toJson());

  static ReelSchedule? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? name = raw['name'];
    final Object? start = raw['start'];
    final Object? end = raw['end'];
    final Object? limit = raw['limit'];
    final Object? days = raw['days'];
    if (id is! String ||
        name is! String ||
        start is! int ||
        end is! int ||
        limit is! int ||
        days is! List) {
      return null;
    }
    if (start < 0 || start > 1439 || end < 0 || end > 1439 || limit < 0) {
      return null;
    }
    return ReelSchedule(
      id: id,
      name: name,
      days: <int>{
        for (final Object? d in days)
          if (d is int && d >= 1 && d <= 7) d,
      },
      startMinute: start,
      endMinute: end,
      reelLimit: limit,
      enabled: raw['enabled'] is bool ? raw['enabled'] as bool : true,
    );
  }

  static ReelSchedule? decode(String source) {
    try {
      return fromJson(jsonDecode(source));
    } catch (_) {
      return null;
    }
  }

  /// "22:00" style label for [minute].
  static String clock(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:'
      '${(minute % 60).toString().padLeft(2, '0')}';

  String get window => '${clock(startMinute)} – ${clock(endMinute)}';

  String get daysLabel {
    if (days.length == 7) return 'Every day';
    if (_same(days, weekdays)) return 'Weekdays';
    if (_same(days, weekend)) return 'Weekends';
    const List<String> names = <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    return ([...days]..sort()).map((d) => names[d - 1]).join(', ');
  }

  static bool _same(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);
}

/// Works out which reel limit applies right now.
class ReelLimits {
  const ReelLimits._();

  /// Active schedules at [now].
  static List<ReelSchedule> active(List<ReelSchedule> all, DateTime now) =>
      all.where((s) => s.isActiveAt(now)).toList();

  /// The reel limit in force at [now]: the stricter of the everyday limit
  /// ([base], 0 = none) and any active schedule. `null` means no limit.
  /// `0` means scrolling is blocked.
  static int? effective(int base, List<ReelSchedule> all, DateTime now) {
    int? best = base > 0 ? base : null;
    for (final ReelSchedule s in active(all, now)) {
      if (best == null || s.reelLimit < best) best = s.reelLimit;
    }
    return best;
  }
}
