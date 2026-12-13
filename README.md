# Dawa Time

Dawa Time reminds your father or mother to take their medicines on time, and lets you follow along from your own phone. The same app goes on both phones: on first launch you choose **Parent's phone** or **Follower's phone**. You set everything up from your phone; your parent only has to answer the alarm.

العربية: [README.ar.md](README.ar.md)

<p align="center">
  <img src="images/image1.png" alt="Dawa Time installed on the iPhone home screen" height="780">
</p>

> [!WARNING]
> **Disclaimer.** Dawa Time is a reminder tool, **not a medical device**, and it does not give medical advice. It is provided **"as is", without any warranty**. Alarms, notifications, sync and pairing depend on the phone, its settings and battery optimization, the network, push services and the server, and any of them can fail, be delayed or stop working. The authors and contributors are **not liable** for any missed, late, duplicated or wrong dose, any failed or delayed alarm or alert, any loss or exposure of data, any downtime, or any other harm or loss arising from using or being unable to use this software. Always follow the instructions of your doctor or pharmacist, and do not rely on this app as the only safeguard for medicines that matter to someone's health. If you run your own server, you are responsible for operating, securing and backing it up.

## Screenshots

<div align="center">
  <img src="images/image2.png" alt="Welcome screen: choose the follower or the parent's phone" height="780">
  &nbsp;&nbsp;&nbsp;
  <img src="images/image3.png" alt="Welcome screen in Arabic" height="780">
  <br>
  <img src="images/image4.png" alt="Pairing: the follower scans the QR code shown on the parent's phone" height="780">
  &nbsp;&nbsp;&nbsp;
  <img src="images/image5.png" alt="New medicine form on the follower's phone" height="780">
</div>

## Features

### On your parent's phone

- **An alarm at every dose time:** it rings loudly and shows up even when the phone is locked, with the medicine's name, a photo of its box and the dose (for example "1 tablet").
- **One big button to confirm:** "I took it ✓". If the dose is not confirmed, the alarm rings again 15 minutes later.
- **Made for older eyes and hands:** large text and large, clear buttons; nothing to type and nothing to set up.
- **A home screen with today's doses:** the next dose with its time and photo, then the rest of the day.

### On your phone (the follower)

- **Pair once:** scan the QR code on your parent's phone, or type the 8-digit number under it.
- **Manage the medicines:** name, box photo, dose, times of day, start and end dates. Changes reach your parent's phone automatically.
- **See today at a glance:** which doses were taken and which were missed.
- **Get alerted:** if a dose is still not confirmed 30 minutes after its time, you get a notification.

### General

- **Several followers** per parent (brothers, sisters, a carer), and one follower can follow both parents.
- **English by default**, Arabic (right-to-left) available from the settings.
- **Your own server:** all the data (medicines, their photos and the dose history) is stored on your server, not with any company.
- **"Delete my data" in the settings:** erases the data and returns the app to how it was when first installed.
  - **On the parent's phone:** removes the parent's medicines, photos and dose history from the server, and the parent disappears from the followers' phones.
  - **On a follower's phone:** unpairs you from the parent and wipes the app on your phone. The parent's medicines stay if they have another follower; if you were their last follower, their medicines, photos and history are removed from the server too.

On Android and on iPhone with iOS 26 or newer the alarm is a real full-screen alarm. On older iPhones it is a time-sensitive notification with sound.

## Repository layout

| Folder                          | What it is                                                                                                         |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| [`backend/`](backend/README.md) | The Laravel API (PHP 8.3+, MySQL). Runs on shared cPanel hosting, with a browser install wizard and one cron line. |
| [`app/`](app/README.md)         | The Flutter app for Android and iOS.                                                                               |

## Requirements

- **Server:** PHP 8.3 or newer with `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `xml`, `ctype`, `json`, `bcmath`, `fileinfo`, `gd`, `curl`; MySQL or MariaDB; HTTPS; cron.
- **Push:** a Firebase project, its service-account JSON key (server) and its app config files (phones).
- **App:** Flutter 3.x with Dart 3.14 or newer; Android SDK, and Xcode on a Mac for iOS.
- **Composer** to install the PHP packages.

## Set up Firebase (before the backend)

Firebase delivers the notifications. The backend install asks for its key file, so do this first. The generated files stay on your machine; never commit them.

1. If you will publish the app under your own name, change the application id / bundle id first (see [`app/README.md`](app/README.md)), because Firebase registers the apps by that id.
2. Install the Firebase CLI: <https://firebase.google.com/docs/cli#setup_update_cli>
3. In `app/`: `dart pub global activate flutterfire_cli`, then `firebase login`, then `flutterfire configure` (choose android + ios).
4. Server key: Firebase console → Project settings → Service accounts → Generate new private key. Keep this JSON file: the install wizard asks for it (for a local setup, save it as `backend/storage/app/private/fcm.json`).
5. iOS push only: upload an APNs key (`.p8`) in Project settings → Cloud Messaging.

## Install the backend

### On your machine

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
```

Set `DB_*` in `.env` and put the Firebase service-account key at `storage/app/private/fcm.json` (or point `FCM_CREDENTIALS` at it), then:

```bash
php artisan migrate
php artisan serve
```

Instead of editing `.env` by hand you can open `http://localhost:8000/install` after `php artisan serve` and use the wizard (below).

### On a server (cPanel or similar)

1. Build the packages for production on your machine:

   ```bash
   cd backend
   composer install --no-dev --optimize-autoloader
   ```

2. Upload the whole `backend/` folder, including `vendor/`. Point the domain's document root at `backend/public` (preferred). If you cannot change the document root, put the contents of `backend/` in `public_html`; the shipped `.htaccess` routes requests to `public/` and blocks the private folders.
3. Open `https://<your-domain>/install`. The wizard checks the requirements, asks for the app URL, the database and the Firebase key file, then writes `.env`, generates the app key, runs the migrations and shows the cron line. When it is done, `/install` is closed.
4. Add the cron line it shows (every minute):

   ```
   * * * * * <php-cli> <path-to-backend>/artisan schedule:run >> /dev/null 2>&1
   ```

   It materializes upcoming doses, marks missed doses and sends the alerts, prunes old pairing codes, and runs the daily clean-up of data whose phones are gone for 30 days.

5. Serve the API over **HTTPS** only: release builds of the app refuse `http`.
6. Back up the database and `storage/app/private` (the Firebase key and the medicine photos), and keep a copy of `.env`.

After `composer install --no-dev`, run `composer install` again on your machine to get the test tools back.

## Point the app at your server

Once the backend is installed, open `app/lib/src/core/config/app_config.dart` and put your server's address in `defaultApiBaseUrl`:

```dart
static const String defaultApiBaseUrl = 'https://dawa.example.com';
```

Use the same address you gave the install wizard: `https`, no `/` at the end and no `/api`. Release builds refuse anything but `https`.

## Build the app

1. Install the packages and run it:

   ```bash
   cd app
   flutter pub get
   flutter run
   ```

   To try it against a server on your own machine instead, override the address for that run, without editing the file:

   ```bash
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000     # Android emulator -> your machine
   ```

2. Build the release:

   ```bash
   flutter build appbundle --release     # Android (Google Play)
   flutter build ipa --release           # iOS (App Store)
   ```

   Set your own signing keys before publishing. See [`app/README.md`](app/README.md) for the platform notes.

## Tests

```bash
cd backend && composer install && php artisan test     # in-memory SQLite, no MySQL needed
cd app && flutter test && flutter analyze
```

## License

Copyright (c) 2026 Makintoshz. Licensed under the [GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0). The software is provided as is, without warranty; see the disclaimer above.

## Support me

If this project helped you, you can support it here:

- **Bitcoin (BTC):** `bc1qzygngwzmvtm8ec3lufxn38p5le37yncst0ptme`
- **Ethereum (ETH):** `0xf657Bc52bb3eFC44276f521aa947229c92A22651`
- **USDT (TRON / TRC20):** `TSnDYLQnwF9uBwj1p9N1chL8EYbwgWjRhS`
- **PayPal:** https://www.paypal.com/ncp/payment/TMERR4EV3MGXG
- **Ko-fi:** https://ko-fi.com/makintoshz
