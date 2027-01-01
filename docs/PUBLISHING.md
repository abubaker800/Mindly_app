# Publishing on Google Play

[← Back to README](../README.md)

## 1. Create an upload key

Do this once. Keep the file and passwords safe: you need them for every update.

```bash
keytool -genkey -v -keystore ~/mindly-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

## 2. Configure signing

Create `android/key.properties`. It is listed in `.gitignore`; never commit it.

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=/Users/you/mindly-upload.jks
```

Without this file, release builds are signed with the debug key and cannot be published.

## 3. Build the app bundle

```bash
flutter build appbundle --release
```

The bundle is written to `build/app/outputs/bundle/release/app-release.aab`.

## 4. Complete the Play Console

- **Privacy policy:** add a contact email to [PRIVACY.md](../PRIVACY.md), host it, and enter its URL.
- **Data safety:** no data collected and no data shared.
- **Foreground service:** declare the *special use* type. Explain that it checks the daily limits the user set and shows warnings and a reminder screen. Include a short video of the reminder flow.
- **Usage access:** explain in the listing that it measures the apps the user picks. Google may ask for a demo video.
- **Accessibility API:** complete the declaration for the scroll counter, with a video of its consent screen.
- **Store listing:** use the text in [store/LISTING.md](../store/LISTING.md) and the icon in `store/`. Add a 1024×500 feature graphic and at least 2 phone screenshots.
- **Target audience:** 13+.

### Shipping without the scroll counter

To avoid the Accessibility API review, set `Features.scrollCounter = false` in `lib/core/constants/features.dart` and remove the `ScrollCounterService` entry from `AndroidManifest.xml`.

## Regenerating the icon

After changing the mascot, run this on macOS:

```bash
flutter test tool/render_icon_test.dart && sh tool/make_icons.sh
```
