<div align="center">

<img src="store/play_store_icon_512.png" alt="Mindly brain mascot" width="140">

# Mindly

**Take Control. Feel Alive.**

A digital wellbeing companion for Android that helps you scroll less,<br>
and lets you earn screen time back with healthy habits.

![Version](https://img.shields.io/badge/version-1.0.0-7866D8)
![Platform](https://img.shields.io/badge/platform-Android-3FA776?logo=android&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-UI-5141A8?logo=flutter&logoColor=white)
![Kotlin](https://img.shields.io/badge/Kotlin-native-5141A8?logo=kotlin&logoColor=white)
![Privacy](https://img.shields.io/badge/data-stays%20on%20device-3FA776)

[Features](#features) · [How it works](#how-it-works) · [Getting started](#getting-started) · [Architecture](#architecture) · [Privacy](#privacy-and-permissions)

</div>

---

## Overview

Short-video feeds are designed to be endless. Mindly lets you set a daily limit for each app, warns you before you reach it, and shows a reminder screen when your time is up. If you want more time, you earn it by walking, studying, reading or meditating.

A friendly brain mascot shows how your scrolling is going: it tires as you watch more reels and recovers as you complete tasks.

<div align="center">

| <img src="android/app/src/main/res/drawable-nodpi/brain_fresh.png" width="110" alt="Fresh brain"> | <img src="android/app/src/main/res/drawable-nodpi/brain_normal.png" width="110" alt="Normal brain"> | <img src="android/app/src/main/res/drawable-nodpi/brain_tired.png" width="110" alt="Tired brain"> | <img src="android/app/src/main/res/drawable-nodpi/brain_exhausted.png" width="110" alt="Exhausted brain"> |
|:---:|:---:|:---:|:---:|
| **Fresh** | **Normal** | **Tired** | **Exhausted** |
| 0–10 reels | 11–30 reels | 31–50 reels | 51+ reels |

</div>

## Features

| Feature | What it does |
|---|---|
| **App time limits** | A daily limit for each app, with used and remaining time at a glance |
| **Early warnings** | Two customizable alerts before a limit, 5 and 2 minutes ahead by default |
| **Earn time back** | Complete a task to unlock an app for 15 minutes, or a duration you choose |
| **Verified tasks** | Walking is checked by the phone's step counter; study, reading and meditation use a timer |
| **Custom tasks** | Add, edit and delete your own tasks |
| **Reels tracking** | An estimate from app time, a manual count, or an optional scroll counter |
| **Reel limits and schedules** | Set a daily reel limit and scroll-free times |
| **Rewards** | Coins, a daily goal, streaks and 10 badges |
| **Statistics** | A 7-day screen-time chart, weekly comparison, most-used apps and task history |
| **Emergency access** | 5 minutes, up to 3 times a day, so you are never locked out of something urgent |

## How it works

```mermaid
flowchart LR
    A[Choose apps<br>and set limits] --> B[Use your phone<br>as usual]
    B --> C[Get a warning<br>before the limit]
    C --> D[Limit reached:<br>reminder screen]
    D --> E[Complete<br>a healthy task]
    E --> F[App unlocked<br>for a short time]
    F --> D
```

Limits reset at midnight, local time.

## Getting started

### Requirements

- [Flutter](https://docs.flutter.dev/get-started/install) (stable channel) and the Android SDK
- JDK 17 or newer
- An Android phone; a real device is best, since emulators may lack a step counter and real app usage

### Install and run

```bash
git clone https://github.com/abubaker800/Mindly_app.git
cd Mindly_app
flutter pub get
flutter run
```

### First use

1. Complete onboarding and choose the apps you want to limit.
2. Tap **Grant usage access** and turn it on for Mindly in Android Settings.
3. Open **Settings → Limit reminders**, switch it on and follow the checklist.

### Run the checks

```bash
flutter analyze
flutter test
```

The unit and widget tests run without a device. For features that need a real phone, follow the [device testing guide](docs/TESTING.md).

## Architecture

The interface is written in Flutter. Features that need deeper Android access are written in Kotlin and connected through platform channels.

```mermaid
flowchart TB
    UI[Screens and widgets] --> P[Providers<br>app state]
    P --> S[Services]
    S --> DB[(SQLite and<br>SharedPreferences)]
    S <-->|Platform channels| K[Kotlin layer]
    K --> U[Usage stats]
    K --> G[Background limit check<br>and reminders]
    K --> N[Step and<br>scroll counters]
```

| Layer | Technology |
|---|---|
| Interface | Flutter, Material Design, bundled Poppins font |
| State management | `provider` |
| Storage | `sqflite` for tasks and history, `shared_preferences` for settings |
| Native Android | Kotlin: `UsageStatsManager`, foreground service, overlay, sensors |

<details>
<summary><b>Project structure</b></summary>

```text
lib/
├── core/          Constants, theme and utilities
├── models/        Data models, task catalog, rewards and brain mood
├── providers/     App state
├── screens/       Onboarding, dashboard, tasks, statistics, rewards, settings
├── services/      Storage, usage tracking, limit reminders, step and scroll counting
└── widgets/       Brain mascot, cards, charts and shared components

android/app/src/main/kotlin/com/mindly/mindly/
                   Native usage reading, background checks, overlays and sensors
assets/            Bundled fonts
docs/              Device testing and publishing guides
store/             Play Store listing and icon
test/              Unit and widget tests
tool/              Launcher icon generator
```

</details>

<details>
<summary><b>Database</b></summary>

Tasks and history are stored in `mindly.db`.

| Table | Contents |
|---|---|
| `custom_tasks` | Tasks the user created |
| `task_history` | Completed tasks and their notes |
| `days` | Manual reel counts and daily goal bonuses |

To change a table, raise the database version in `SqfliteStore.open` and add an `onUpgrade`.

</details>

## Privacy and permissions

Mindly has no account, no ads, no analytics and no server. Release builds do not request internet permission. See the full [privacy policy](PRIVACY.md).

| Permission | Why it is needed |
|---|---|
| Usage access | Measures time in the apps you choose |
| Notifications | Shows warnings and limit reminders |
| Display over other apps *(optional)* | Shows the reminder screen over an app that is past its limit |
| Physical activity | Counts steps, requested only when you start a walking task |
| Foreground service and start after reboot | Keeps limit checks running while reminders are on |
| Accessibility service *(optional)* | Powers the scroll counter and floating brain; it cannot read screen content |

## Good to know

- **Mindly reminds; it does not block.** Android does not let regular apps close or lock other apps, so the reminder appears a few seconds after an over-limit app opens.
- **Reel counts are approximate.** Android does not reveal how many reels you watched. The estimate uses time spent in the app, and the scroll counter counts swipes.
- **Battery settings matter.** Some phones, including Xiaomi, Oppo, Vivo and Huawei models, may delay reminders unless Mindly is excluded from battery optimization.
- **Usage history is limited.** Most phones keep detailed usage records for about a week.

## Publishing

See the [publishing guide](docs/PUBLISHING.md) for release signing, app bundles and Play Console declarations.

## Author

**Muhammad Abubaker** · [@abubaker800](https://github.com/abubaker800)

Found a bug or have an idea? [Open an issue](https://github.com/abubaker800/Mindly_app/issues).

## Acknowledgements

[Poppins](https://fonts.google.com/specimen/Poppins) is bundled under the [SIL Open Font License](assets/google_fonts/OFL.txt).
