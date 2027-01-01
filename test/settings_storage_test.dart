import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/app_settings.dart';
import 'package:mindly/services/storage/settings_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('defaults on a fresh install', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await SettingsStorage.create();
    final s = storage.load();
    expect(s.onboardingComplete, false);
    expect(s.dailyLimitMinutes, 60);
    expect(s.unlockDurationMinutes, 15);
    expect(s.selectedCategoryIds, isEmpty);
  });

  test('saved settings survive a reload', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await SettingsStorage.create();
    await storage.save(
      const AppSettings(
        onboardingComplete: true,
        userName: 'Ali',
        selectedCategoryIds: ['fitness', 'study'],
        dailyLimitMinutes: 45,
        unlockDurationMinutes: 10,
        reelsDailyGoal: 25,
      ),
    );

    final reloaded = (await SettingsStorage.create()).load();
    expect(reloaded.onboardingComplete, true);
    expect(reloaded.userName, 'Ali');
    expect(reloaded.selectedCategoryIds, ['fitness', 'study']);
    expect(reloaded.dailyLimitMinutes, 45);
    expect(reloaded.unlockDurationMinutes, 10);
    expect(reloaded.reelsDailyGoal, 25);
  });

  test('unknown category ids are ignored and clear() resets', () async {
    SharedPreferences.setMockInitialValues({
      'selected_categories': ['fitness', 'not_a_real_category'],
    });
    final storage = await SettingsStorage.create();
    expect(storage.load().selectedCategoryIds, ['fitness']);

    await storage.clear();
    expect(storage.load().selectedCategoryIds, isEmpty);
  });
}
