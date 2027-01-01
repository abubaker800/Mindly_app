import 'package:mindly/services/tasks/scroll_service.dart';

/// Test double for [ScrollService]. Only used in tests, never in the app.
class FakeScrollService implements ScrollService {
  FakeScrollService({this.enabled = false, this.today = 0});

  bool enabled;

  /// Scrolls counted today.
  int today;
  ScrollConfig? lastConfig;
  int settingsOpened = 0;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<void> syncConfig(ScrollConfig config) async => lastConfig = config;

  @override
  Future<List<DayScrolls>> history(int days) async {
    final DateTime now = DateTime.now();
    return <DayScrolls>[
      DayScrolls(
        day: DateTime(now.year, now.month, now.day),
        counts: <String, int>{'app': today},
      ),
    ];
  }

  @override
  Future<void> clear() async => today = 0;
}
