# Mindly

**Take Control. Feel Alive.** A digital wellbeing companion for Android, built with Flutter (UI) and Kotlin (native Android features).

## Status: all six phases (v1.0.0)

**Phase 1 (foundation and UI)**
- Design system, 8-step onboarding, dashboard, brain mascot (4 moods, idle animation)
- Task categories, daily limit, unlock duration, reels goal (presets + custom)
- Local persistence (SharedPreferences), bottom navigation (Home, Tasks, Stats, Settings)

**Phase 2 (app monitoring)**
- Installed-app discovery with real names and icons (Kotlin, `PackageManager`)
- App picker with search, plus an app step in onboarding
- Usage Access permission flow: explanation first, then Android Settings, status shown, denial handled
- Real daily usage per app and in total, from `UsageStatsManager` events since local midnight (resets with the device's local date)
- Individual daily limit per app, with used / limit / remaining on the dashboard and in Manage apps
- Auto-refresh every 30 s while the app is open, and on return from Settings

**Phase 3 (warnings and limit reminders)**
- **Settings → Limit reminders**: one switch, plus a checklist of what is needed and why (Usage access, apps, notifications, "Display over other apps", battery optimization)
- **Background limit check** (`GuardService.kt`, a foreground service): while the screen is on it checks every ~2 s which app is open, recounts usage every 20 s, and pauses while the screen is off
- **Warnings** before the limit, customizable (first: 10/5/3 min before, second: off/2/1 min before). Default 5 and 2: with a 30 min limit you are warned at 25 and 28 min
- **Limit-reached notification**, once per app per day, naming the app
- **"Your scrolling time is over!" screen** when you open an app that is past its limit. It names the app, shows used vs limit, and suggests tasks from your categories. It comes back if you return to the app. Back doesn't skip it.
- **Temporary access**: emergency access (5 min, up to 3 times a day) reopens the app; the dashboard shows "Unlocked until 14:35". Task-based unlocking (Phase 4) will use the same grant mechanism.
- Restrictions persist until local midnight (when usage resets) or until temporary access is granted
- Restarts after a reboot or app update, only if you had it switched on
- Dashboard card that points out what is missing (switch off, notifications off, overlay not allowed)

**Phase 4 (temporary app restriction: unlock by completing a task)**
- The "Your scrolling time is over!" screen now lists tasks from your chosen categories (two per category). Pick one to start it.
- **Step tasks** (Walk 500 / 1,000 steps): counted by the phone's hardware step counter (`StepCounter.kt`). Only steps after you start count, and progress survives a phone restart. Asks for the "Physical activity" permission only when you start a step task. If the phone has no step counter or you refuse the permission, Mindly says so and you choose another task.
- **Timer tasks** (study, read, meditate, breathe, run): a countdown that keeps running if you leave Mindly or lock the screen. If your monitored apps were used for more than a minute while it ran, the task doesn't count.
- **Self-reported tasks** (read pages, drink water, stretch): honor system. You can confirm after 60 seconds, with an "Only confirm if you really did it" check.
- When the task is done, the app is unlocked for **your unlock duration** (Settings, default 15 min) and reopened. Example: Instagram limit 30 min, used 35 min, walk 500 steps, Instagram is open for 15 min, then the reminder comes back.
- A running task is saved, so you can leave Mindly to walk. A dashboard banner ("In progress: Walk 500 steps") and a "Continue" button on the reminder screen take you back to it.
- Emergency access (5 min, 3 times a day) stays available, so you are never locked out of something urgent.

**Phase 5 (reels counter and brain system)**
- **Reels counter** on the dashboard, always labelled: "Estimated" or "Counted by you".
  - *Estimate* (default): time in short-video apps ÷ average seconds per reel (10–45 s, default 20). Example: 10 min in Instagram at 20 s per reel ≈ 30 reels. You choose which monitored apps count (Instagram, TikTok, YouTube, Snapchat, Facebook and others are preselected).
  - *Manual*: + / − buttons on the dashboard.
  - Built on a `ReelsSource` interface (`lib/models/reels.dart`), so a more accurate source can be added later without changing the screens.
- **Brain mood** follows your reels: 0–10 fresh, 11–30 normal, 31–50 tired, 51+ exhausted (thresholds live in `BrainThresholds`).
- **Brain recovery**: each completed task gives back 10 reels' worth of energy. An **energy bar** (0–100%) sits under the mascot. Mood changes blend smoothly (colors, eyes, mouth), with idle float and blinking.

**Phase 6 (gamification, statistics, polish)**
- **Coins** per task. Verified tasks earn more (walk 500 steps 10, study 20 min 15, read 10 min 10…). Self-reported tasks earn 2–5 coins and only 3 times a day, so they can't be farmed.
- **Daily goal**: complete 2 tasks for +15 bonus coins. **Streak**: days in a row with at least one task.
- **10 badges** (first task, 10/50 tasks, 3/7-day streak, 5,000 steps, 5 study sessions, 5 mindfulness tasks, 5 daily goals, 200 coins), each with a progress ring.
- **Rewards screen** (tap "Your productivity" on the dashboard): coins, daily goal, this week's tasks chart, badges.
- **Do a task now** (Tasks tab): do any task without an app to unlock, to earn coins and recharge the brain.
- **Statistics tab** with real data: 7-day screen-time chart with your limit line (tap a day to compare it with your average), this week vs last week, most-used apps, reels per day, tasks per day, goals reached, current and best streak.
- **Publishing polish**: launcher icon drawn from the mascot (adaptive icon on Android 8+), Poppins bundled (no internet needed), release signing setup, privacy policy (`PRIVACY.md`), version 1.0.0.

### Database (SQLite)
Custom tasks and the activity history are in `mindly.db`, through `sqflite`.
Settings stay in SharedPreferences. Nothing leaves the phone.

| Table | What | Create | Update | Delete |
|---|---|---|---|---|
| `custom_tasks` | The user's own tasks | Tasks tab > Add | Tap a task | Bin icon |
| `task_history` | Finished tasks | Finish a task | Add or edit a note | Menu > Delete (hidden, so coins and streaks stay) |
| `days` | Manual reels and goal bonus per day | Automatic | Automatic | Reset all data |

Code: `SqfliteStore` (`lib/services/storage/`), `CustomTasksProvider` and
`ProgressProvider`. History from older versions (JSON in SharedPreferences) is
imported on first start. To change a table, raise the database version in
`SqfliteStore.open` and add an `onUpgrade`.

### Scroll counter and floating brain
Optional. `ScrollCounterService` (an AccessibilityService) counts scrolls in
the short-video apps the user chose and shows the brain on top of them. It
cannot read screen content. The user turns it on from the dashboard card or
the reels settings, after a consent screen.

Before publishing with it, fill in Play Console's Accessibility API
declaration, with a video of the consent screen (`scroll_counter_consent.dart`).
To ship without it, set `Features.scrollCounter = false` in
`lib/core/constants/features.dart` and remove the `ScrollCounterService` entry
from `AndroidManifest.xml`.

### Honest notes on reels and statistics
- **No Android app can see how many reels you watched in another app.** Mindly does not read your screen. The optional scroll counter counts swipes, not reels, so it is close but not exact. The estimate counts *all* time in the chosen apps, including messages and long videos, so it can be higher than the real number. Manual mode is exact only if you keep tapping.
- Statistics read past days from Android's usage records, which most phones keep for about a week. Older days show 0. Tasks, coins, streaks and manual reels are stored by Mindly and kept for about a year.
- The estimated-reels history uses your *current* seconds-per-reel and app choice for every day.

### How the restriction works, and its limits
Android does not let normal apps force-stop or lock other apps, so Mindly **reminds and discourages; it does not block**:

| Capability | Used? | Why |
|---|---|---|
| `UsageStatsManager` | Yes | Reads how long each app was used and which app is in front. |
| Foreground service | Yes | Checks every ~2 s while the screen is on, with a visible permanent notification. |
| "Display over other apps" | Yes, optional | Lets Android open Mindly's reminder screen on top of an over-limit app. Without it, notifications are used. |
| Notifications | Yes | Warnings before the limit and the limit-reached notice. |
| Step counter + Physical activity | Yes, for step tasks | Verifies "Walk 500 steps". |
| `AccessibilityService` | Yes, optional | Only for the scroll counter and floating brain. It is set up so it cannot read screen content (`canRetrieveWindowContent="false"`). |

What this means in practice:
- The reminder appears a few seconds after the app opens, not instantly. You can briefly see the app behind it.
- If you leave the reminder and go back to the app, the reminder comes back within a few seconds, until midnight or until you have temporary access.
- Anyone determined can still get around it: by turning off Usage access or "Display over other apps", force-stopping Mindly, or using the app on another device. Mindly respects your control over your phone and does not try to stop that.
- Step counts can be off a little, and steps are only counted on phones that have a step-counter sensor. Self-reported tasks rely on honesty.

### Honest notes on Phase 3
- **Mindly cannot close or lock other apps.** Android doesn't allow that for normal apps. Mindly shows a reminder screen and notifications; it never claims an app is "blocked".
- The reminder **screen** needs "Display over other apps", because Android blocks apps from opening screens from the background. Without it, Mindly falls back to notifications.
- Android always shows a small permanent "Mindly is watching your app limits" notification while the check runs. This is required for foreground services and keeps the monitoring visible.
- Checks are not exact to the second. Warnings can arrive a few seconds late, and on phones with aggressive battery management (Xiaomi, Oppo, Vivo, Huawei, some Samsung models) they can be delayed or stopped unless Mindly is excluded from battery optimization (and, on Xiaomi, "Autostart" is allowed).
- The foreground service uses the `specialUse` type. If you publish on Google Play, you must explain that use in the Play Console declaration.

### Honest notes on usage numbers
- Usage is read from Android's usage events. It is an accurate estimate, not a stopwatch: Android may not report every event.
- If Usage Access is off, the app shows `--` and the permission status instead of numbers.
- Mindly lists apps that have a launcher icon, using a `<queries>` entry instead of the broad `QUERY_ALL_PACKAGES` permission.

## Setup

```bash
# 1. Create the Flutter project shell (generates android/, ios/ ...)
flutter create --org com.mindly --project-name mindly mindly

# 2. Unzip this archive over it. "-o" overwrites matching files and keeps the rest.
unzip -o mindly_phase3.zip -d <folder that contains "mindly">

cd mindly
flutter pub get
flutter analyze
flutter test
flutter run
```

The ZIP contains these Android files (they overwrite the generated ones):

| File | Purpose |
|------|---------|
| `android/app/src/main/AndroidManifest.xml` | `PACKAGE_USAGE_STATS` permission, app label "Mindly", launcher `<queries>` |
| `android/app/src/main/kotlin/com/mindly/mindly/MainActivity.kt` | registers the native channel |
| `android/app/src/main/kotlin/com/mindly/mindly/MindlyNative.kt` | usage access, installed apps, usage reading |
| `android/app/src/main/kotlin/com/mindly/mindly/UsageReader.kt` | shared usage and foreground-app reading (Phase 3) |
| `android/app/src/main/kotlin/com/mindly/mindly/GuardService.kt` | background limit check: warnings, limit reached, reminder screen |
| `android/app/src/main/kotlin/com/mindly/mindly/GuardStore.kt` | native settings, temporary access, once-per-day bookkeeping |
| `android/app/src/main/kotlin/com/mindly/mindly/GuardChannel.kt` | channel `com.mindly/guard`: permissions, config, grants |
| `android/app/src/main/kotlin/com/mindly/mindly/MindlyNotifications.kt` | notification channels and builders |
| `android/app/src/main/kotlin/com/mindly/mindly/BootReceiver.kt` | restarts the check after reboot or update (only if switched on) |
| `android/app/src/main/res/drawable/ic_stat_mindly.xml` | white status-bar icon |
| `android/app/src/main/kotlin/com/mindly/mindly/StepCounter.kt` | step counter and Physical activity permission for step tasks (Phase 4) |

These paths assume the `com.mindly` organisation from step 1 (package `com.mindly.mindly`). If your package is different, move the Kotlin files to match and change the `package` line at the top of each.

Phase 3 needs `compileSdk` 34 or newer (for the `specialUse` foreground-service type). Recent Flutter versions already use that; if the build says otherwise, set `compileSdk = 35` in `android/app/build.gradle(.kts)`.

## Using it on your phone
1. Run the app, finish onboarding, and choose some apps.
2. Tap **Grant usage access**, read the explanation, then in Android Settings turn on access for **Mindly**.
3. Go back to Mindly. Open an app you selected for a minute, return to Mindly, and the numbers update (or wait up to 30 s).

### Testing Phase 3
1. In **Manage apps**, give one app (e.g. YouTube) a **3 minute** limit so you don't have to wait long.
2. Open **Settings → Limit reminders**, turn the switch on and allow notifications. Tap **Allow** next to "Display over other apps" and turn it on for Mindly. Optionally fix battery optimization too.
3. Check that the permanent "Mindly is watching your app limits" notification appears.
4. Open YouTube. With the default warnings (5 and 2 min before), the first warning arrives almost immediately ("3 minutes left", because the limit is shorter than 5 minutes) and the second at about 1 minute in ("2 minutes left").
5. At 3 minutes, you get the "Your scrolling time is over!" notification and Mindly's reminder screen opens over YouTube.
6. Tap **Leave YouTube**: you go to the home screen. Open YouTube again: the screen comes back within a few seconds.
7. Tap **Emergency access**: YouTube opens for 5 minutes, and the dashboard shows "Unlocked until …". After it ends, the reminder comes back.
8. Turn "Display over other apps" off and repeat step 6: you get notifications instead of the screen.
9. Restart the phone: the monitoring notification comes back by itself.

### Testing Phase 4
1. Set up Phase 3 as above (an app with a 3 minute limit, Limit reminders on, "Display over other apps" allowed). Make sure the Fitness category is selected in the Tasks tab.
2. Use the app until the reminder screen appears. Under **Complete a task to unlock**, tap **Walk 500 steps** and allow **Physical activity**.
3. Walk. The count goes up (it can lag a few seconds; it catches up when you return to Mindly). At 500, tap **Unlock … for 15 min**: the app opens, and the dashboard shows "Unlocked until …".
4. Try a timer task such as **Complete a breathing exercise** (2 min). Open the over-limit app during the timer: the reminder comes back, and if more than a minute of use is counted, the task doesn't unlock.

## Publishing on Google Play

1. **Create an upload key** (once; keep the file and passwords safe, you need them for every update):
   ```bash
   keytool -genkey -v -keystore ~/mindly-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. **Create `android/key.properties`** (it is in `.gitignore`, never commit it):
   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=upload
   storeFile=/Users/you/mindly-upload.jks
   ```
3. **Build the bundle:** `flutter build appbundle --release` → `build/app/outputs/bundle/release/app-release.aab`.
4. **Play Console** (things Google checks for this app):
   - **Privacy policy URL**: host `PRIVACY.md` (e.g. GitHub Pages) and add your contact email to it first.
   - **Data safety**: no data collected, no data shared (everything stays on the device).
   - **Foreground service** declaration: type *special use*, explain "Checks the daily app-time limits the user set and shows warnings and a reminder screen", and add a short video of the reminder flow.
   - **Usage access**: explain in the listing that Mindly needs it to measure the apps the user picks. Google may ask for a demo video.
   - **Store listing**: icon `store/play_store_icon_512.png`, a 1024×500 feature graphic, and at least 2 phone screenshots.
   - **Target audience**: 13+.
5. **Regenerate the icon** after changing the mascot: `flutter test tool/render_icon_test.dart && sh tool/make_icons.sh`.

## Architecture

```
lib/
  main.dart, app.dart            entry point, providers, lifecycle refresh
  core/                          constants, theme, utils
  models/                        AppSettings, TaskCatalog, BrainMood, MonitoredApp, TodayProgress,
                                 TaskSession, ActivityLog, Rewards/Achievement, ReelsSource
  providers/                     SettingsProvider, MonitoringProvider, ProgressProvider,
                                 GuardProvider (Phase 3), UnlockTaskProvider (Phase 4),
                                 ProgressProvider (reels, brain, coins), StatsProvider (history)
  services/storage/              SharedPreferences wrappers
  services/usage_tracking/       UsageService interface + AndroidUsageService (platform channel)
  services/restriction/          GuardService interface + AndroidGuardService (Phase 3)
  services/tasks/                StepService + AndroidStepService (Phase 4)
  services/storage/              ... + ActivityStorage (tasks, coins, manual reels)
  screens/                       onboarding, home, dashboard, task_management,
                                 app_management, statistics, settings,
                                 restriction (reminder screen + Limit reminders setup)
  widgets/                       brain_mascot, cards, buttons, charts (MiniBarChart), common
  screens/rewards/, screens/settings/reels_settings_screen.dart
assets/google_fonts/             bundled Poppins (SIL Open Font License)
tool/                            icon renderer (mascot → launcher icons)
android/.../MindlyNative.kt      Kotlin side of the channel "com.mindly/native"
android/.../GuardChannel.kt      Kotlin side of the channel "com.mindly/guard"
android/.../GuardService.kt      the background check (runs without Flutter)
test/                            unit + widget tests (fake UsageService and
                                 GuardService, for tests only)
```

## Roadmap
1. Foundation and UI (done)
2. App monitoring (done)
3. Notifications and restrictions (done)
4. Task-based unlocking (done)
5. Reels counter and brain system (done)
6. Gamification and polish (done)
