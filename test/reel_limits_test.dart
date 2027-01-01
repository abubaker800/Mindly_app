import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/app_settings.dart';
import 'package:mindly/models/reel_schedule.dart';
import 'package:mindly/providers/stats_provider.dart';
import 'package:mindly/services/storage/settings_storage.dart';
import 'package:mindly/services/tasks/scroll_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ReelSchedule _bedtime = ReelSchedule(
  id: 'b',
  name: 'Bedtime',
  days: ReelSchedule.everyDay,
  startMinute: 22 * 60,
  endMinute: 7 * 60,
  reelLimit: 0,
);

const ReelSchedule _study = ReelSchedule(
  id: 's',
  name: 'Study',
  days: ReelSchedule.weekdays,
  startMinute: 16 * 60,
  endMinute: 18 * 60,
  reelLimit: 10,
);

DayStats _day(int offset, {int reels = 0, int minutes = 0, int tasks = 0}) =>
    DayStats(
      day: DateTime(2026, 11, 19 - offset),
      usageMs: minutes > 0 ? <String, int>{'a': minutes * 60000} : const {},
      reels: reels,
      tasks: tasks,
      goalReached: false,
      coins: 0,
    );

void main() {
  group('ReelSchedule', () {
    test('a same-day window is active only inside it', () {
      // 2026-11-19 is a Thursday.
      expect(_study.isActiveAt(DateTime(2026, 11, 19, 15, 59)), isFalse);
      expect(_study.isActiveAt(DateTime(2026, 11, 19, 16, 0)), isTrue);
      expect(_study.isActiveAt(DateTime(2026, 11, 19, 17, 59)), isTrue);
      expect(_study.isActiveAt(DateTime(2026, 11, 19, 18, 0)), isFalse);
      // Saturday: not a weekday.
      expect(_study.isActiveAt(DateTime(2026, 11, 21, 17, 0)), isFalse);
    });

    test('an overnight window covers both sides of midnight', () {
      expect(_bedtime.isActiveAt(DateTime(2026, 11, 19, 23, 0)), isTrue);
      expect(_bedtime.isActiveAt(DateTime(2026, 11, 20, 6, 59)), isTrue);
      expect(_bedtime.isActiveAt(DateTime(2026, 11, 20, 7, 0)), isFalse);
      expect(_bedtime.isActiveAt(DateTime(2026, 11, 19, 12, 0)), isFalse);
    });

    test('overnight window uses the day it started on', () {
      const ReelSchedule friNight = ReelSchedule(
        id: 'f',
        name: 'Friday night',
        days: <int>{5},
        startMinute: 22 * 60,
        endMinute: 6 * 60,
        reelLimit: 0,
      );
      expect(friNight.isActiveAt(DateTime(2026, 11, 21, 2, 0)), isTrue); // Sat 02:00
      expect(friNight.isActiveAt(DateTime(2026, 11, 22, 2, 0)), isFalse); // Sun 02:00
    });

    test('same start and end means all day; disabled never applies', () {
      final ReelSchedule weekend = _study.copyWith(
        days: ReelSchedule.weekend,
        startMinute: 0,
        endMinute: 0,
      );
      expect(weekend.isActiveAt(DateTime(2026, 11, 21, 13, 0)), isTrue);
      expect(weekend.copyWith(enabled: false).isActiveAt(DateTime(2026, 11, 21)), isFalse);
    });

    test('survives JSON and ignores bad data', () {
      expect(ReelSchedule.decode(_bedtime.encode())?.name, 'Bedtime');
      expect(ReelSchedule.decode('not json'), isNull);
      expect(ReelSchedule.decode(jsonEncode(<String, Object>{'id': 'x'})), isNull);
    });
  });

  group('ReelLimits.effective', () {
    final DateTime studyTime = DateTime(2026, 11, 19, 17, 0);
    final DateTime freeTime = DateTime(2026, 11, 19, 12, 0);

    test('no limit at all', () {
      expect(ReelLimits.effective(0, const <ReelSchedule>[], freeTime), isNull);
    });
    test('the stricter of everyday limit and schedule wins', () {
      expect(ReelLimits.effective(50, <ReelSchedule>[_study], freeTime), 50);
      expect(ReelLimits.effective(50, <ReelSchedule>[_study], studyTime), 10);
      expect(ReelLimits.effective(5, <ReelSchedule>[_study], studyTime), 5);
      expect(ReelLimits.effective(0, <ReelSchedule>[_study], studyTime), 10);
    });
    test('a blocking schedule gives 0', () {
      expect(
        ReelLimits.effective(50, <ReelSchedule>[_study, _bedtime], DateTime(2026, 11, 19, 23)),
        0,
      );
    });
  });

  group('settings and native config', () {
    test('limit, nudge and schedules persist', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SettingsStorage storage = await SettingsStorage.create();
      await storage.save(
        const AppSettings(
          reelLimit: 100,
          nudgeEvery: 50,
          schedules: <ReelSchedule>[_bedtime],
        ),
      );
      final AppSettings loaded = (await SettingsStorage.create()).load();
      expect(loaded.reelLimit, 100);
      expect(loaded.nudgeEvery, 50);
      expect(loaded.schedules.single.name, 'Bedtime');
      expect(loaded.schedules.single.startMinute, 22 * 60);
    });

    test('unknown stored values fall back to off', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'reel_limit': 77,
        'nudge_every': 3,
        'reel_schedules': <String>['garbage'],
      });
      final AppSettings s = (await SettingsStorage.create()).load();
      expect(s.reelLimit, 0);
      expect(s.nudgeEvery, 0);
      expect(s.schedules, isEmpty);
    });

    test('config JSON carries the new fields and skips disabled schedules', () {
      final Map<String, Object?> json =
          jsonDecode(
                const ScrollConfig(
                  packages: <String>['a'],
                  bubble: true,
                  tasksToday: 0,
                  tasksDay: 'd',
                  recoveryPerTask: 10,
                  freshMax: 10,
                  normalMax: 30,
                  tiredMax: 50,
                  reelLimit: 80,
                  nudgeEvery: 20,
                  schedules: <ReelSchedule>[_bedtime],
                ).encode(),
              )
              as Map<String, Object?>;
      expect(json['reelLimit'], 80);
      expect(json['nudgeEvery'], 20);
      final List<Object?> sch = json['schedules']! as List<Object?>;
      expect((sch.single! as Map)['limit'], 0);
      expect((sch.single! as Map)['start'], 22 * 60);
    });
  });

  group('weekly report', () {
    test('compares this week with last and counts clean days', () {
      final List<DayStats> prev = <DayStats>[
        for (int i = 13; i >= 7; i--) _day(i, reels: 40, minutes: 60),
      ];
      final List<DayStats> now = <DayStats>[
        for (int i = 6; i >= 0; i--) _day(i, reels: i.isEven ? 10 : 40, minutes: 30, tasks: 1),
      ];
      final WeeklyReport r = WeeklyReport(days: now, previous: prev, reelsGoal: 30);
      expect(r.screenMinutes, 210);
      expect(r.previousScreenMinutes, 420);
      expect(r.minutesSaved, 210);
      expect(r.cleanDays, 4); // i = 6,4,2,0
      expect(r.tasks, 7);
      expect(r.calmestDay?.reels, 10);
      expect(r.summary(), contains('Time saved vs last week: 3h 30m'));
    });

    test('no records last week: no comparison, nothing saved', () {
      final WeeklyReport r = WeeklyReport(
        days: <DayStats>[for (int i = 6; i >= 0; i--) _day(i, minutes: 20)],
        previous: <DayStats>[for (int i = 13; i >= 7; i--) _day(i)],
        reelsGoal: 30,
      );
      expect(r.canCompareScreenTime, isFalse);
      expect(r.minutesSaved, 0);
      expect(r.summary(), isNot(contains('saved')));
    });
  });
}
