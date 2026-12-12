# Dawa Time app

The Flutter app for Android and iOS. On first run a phone chooses a mode: the **parent** phone rings full-screen medicine alarms (offline, from its last synced snapshot) and confirms doses; **follower** phones pair with it by QR, manage its medicines and box photos, see today's doses, and are alerted when a dose is missed. Arabic (RTL) is the default language. It talks to the Laravel API in [`../backend`](../backend/README.md).

Code layout: `lib/src/{core,features,localization,routing}` (Clean Architecture, BLoC, get_it, GoRouter).

## Requirements

- Flutter 3.x with Dart `^3.14.0` (see `pubspec.yaml`).
- Android Studio / Android SDK for Android; Xcode on a Mac for iOS (deployment target 15.0; alarms use AlarmKit on iOS 26+ and time-sensitive notifications below 26).
- A running API (see the backend README) and a Firebase project.

## Firebase setup

2. From `app/`:

   ```bash
   dart pub global activate flutterfire_cli
   firebase login
   flutterfire configure        # pick or create a project, choose android + ios
   ```

   This writes `google-services.json`, `GoogleService-Info.plist`, `firebase.json` and `lib/firebase_options.dart`. All four are in `.gitignore`: never commit them.
3. Server key: Firebase console → Project settings → Service accounts → Generate new private key. Save it as `backend/storage/app/private/fcm.json`.
4. iOS push only: upload an APNs key (`.p8`, needs a paid Apple Developer account) in Project settings → Cloud Messaging.

For App Store / TestFlight builds, set `aps-environment` to `production` in `ios/Runner/Runner.entitlements`.

## Bundle id

`com.dawatime.app` on both platforms (`android/app/build.gradle.kts` `applicationId`, `ios/Runner.xcodeproj` `PRODUCT_BUNDLE_IDENTIFIER`). The final id and Firebase project are still open; change both places and the Firebase apps together.

## API address

The server URL is `defaultApiBaseUrl` in `lib/src/core/config/app_config.dart`: set it to your server. `--dart-define=API_BASE_URL` overrides it for one run or build:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000          # Android emulator -> host
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000      # physical phone on the LAN (debug only)
flutter build appbundle --dart-define=API_BASE_URL=https://api.example.com
```

`http` is accepted only in debug and profile builds; a release build refuses anything but `https`.

## Tests and analysis

```bash
flutter pub get
flutter test
flutter analyze
```

## Localization

Strings live in ARB files in `lib/src/localization` (`app_ar.arb` is the template, plus `app_en.arb`), configured by `l10n.yaml`. After editing them run:

```bash
flutter gen-l10n
```

(`flutter pub get` / `flutter run` also generate them, since `pubspec.yaml` sets `generate: true`.) Output goes to `lib/src/localization/generated`. Every user-facing string goes through the ARB files.

## Release builds

Android:

```bash
flutter build appbundle --release --dart-define=API_BASE_URL=https://<your-api>
```

The `release` build type still signs with the debug key (`android/app/build.gradle.kts`); configure an upload keystore before publishing. The app requests `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, which needs a declaration in the Play Console.

iOS:

```bash
flutter build ipa --release --dart-define=API_BASE_URL=https://<your-api>
```

Open `ios/Runner.xcworkspace` in Xcode, set the team and signing for the Runner target (Push Notifications and Background Modes `fetch` + `remote-notification` are already declared), set `aps-environment` to `production`, then archive or upload the `.ipa`. `Runner.entitlements` does not declare the Time Sensitive Notifications capability used by the iOS < 26 alarm fallback; check it in Xcode for that path.

