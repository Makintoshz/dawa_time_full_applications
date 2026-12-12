# Dawa Time API

The Laravel 13 JSON API behind the Dawa Time app. It registers each phone as a device with its own Sanctum token, pairs follower phones with a parent phone by QR code, stores medicines, dose times, box photos and dose events per parent profile, serves the parent phone a versioned snapshot for its offline alarms, marks doses missed 30 minutes after their time and pushes data-only FCM signals (`paired`, `sync`, `dose_missed`, `profile_deleted`; type and ids only, never names or medicines). All endpoints live under `/api/v1` (`php artisan route:list --path=api`).

It is built to run on shared cPanel hosting: `vendor/` is committed, a browser wizard at `/install` writes the configuration, and one cron line runs every scheduled task.

## Requirements

- PHP 8.3 or newer with `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `xml`, `ctype`, `json`, `bcmath`, `fileinfo`, `gd`, `curl` (the `/install` requirements screen checks these).
- MySQL (or MariaDB).
- Writable: the project folder, `storage/` (with `storage/app`, `storage/framework`, `storage/logs`) and `bootstrap/cache`.
- A Firebase project and its service-account JSON key (for push).
- Composer only if you change dependencies; `vendor/` is in the repository.

## Local setup

```bash
cd backend
composer install            # optional: vendor/ is committed
```

Then either:

- **Wizard:** `php artisan serve` and open `http://localhost:8000/install` (see [Install wizard](#install-wizard)); or
- **By hand:** `cp .env.example .env`, set `DB_*` and `FCM_CREDENTIALS` (or put the key at `storage/app/private/fcm.json`), then `php artisan key:generate`, `php artisan migrate`, and `php artisan serve`.

Note: with a hand-made `.env` the wizard stays open until `storage/app/installed.lock` exists; create that file (any content) to close it.

Point the app at the server with `--dart-define=API_BASE_URL=http://10.0.2.2:8000` (Android emulator) or your machine's LAN address (see [`../app/README.md`](../app/README.md)).

## Tests and style

```bash
php artisan test            # PHPUnit, in-memory sqlite (phpunit.xml); no MySQL needed
vendor/bin/pint --test      # code style check (vendor/bin/pint to fix)
```

## Deploying on cPanel

Upload the whole `backend/` folder (with `vendor/`). Two layouts work:

1. **Document root at `backend/public` (preferred).** Point the domain's or subdomain's document root at the `public` folder. Nothing outside `public/` is reachable over the web.
2. **Uploaded into `public_html`.** If the document root cannot be changed, put the contents of `backend/` in `public_html`. The shipped root `.htaccess` sends every request to `public/`, refuses dotfiles (`.env`), project folders (`app`, `config`, `storage`, `vendor`, ...) and files such as `artisan`, `composer.json` and `README.md`, lets `.well-known/` through for AutoSSL, and denies everything if `mod_rewrite` is missing.

Serve the API over HTTPS only; release builds of the app refuse `http` URLs.

## Install wizard

Open `https://<your-domain>/install` (the site root redirects there until install is done):

1. **Requirements:** PHP version, extensions and writable folders.
2. **Settings:** the app URL, MySQL host, port, database, user and password, and the Firebase service-account JSON file.
3. **Result:** the wizard tests the database connection, writes `.env` (production, `APP_DEBUG=false`, file session and cache, sync queue), generates `APP_KEY`, saves the key file to `storage/app/private/fcm.json` with mode 0600, runs the migrations, creates the `public/storage` link (or shows a note if `symlink()` is disabled), writes `storage/app/installed.lock`, and shows the cron line to add.

Once `storage/app/installed.lock` exists every `/install` route returns 404. Delete that file only to rerun the wizard on purpose; the wizard rewrites `.env`.

## Cron and scheduled tasks

Add one cron job in cPanel (Cron Jobs, every minute), using the line the wizard shows:

```
* * * * * <php-cli> <base_path>/artisan schedule:run >> /dev/null 2>&1
```

`<php-cli>` is the host's PHP 8.3 command-line binary and `<base_path>` the folder that holds `artisan`. `php artisan schedule:list` shows the tasks it runs:

| Task | When | What |
|---|---|---|
| `doses:materialize` | every minute, without overlapping | creates pending dose events for the next 48 hours |
| `doses:mark-missed` | every minute, without overlapping | marks doses still pending 30 min after their time missed and pushes `dose_missed` to followers |
| `model:prune --model=App\Models\PairingCode` | hourly | deletes pairing codes expired for more than an hour |
| `lifecycle:purge` | daily at 00:00, without overlapping | deletes data whose phones are gone (below) |

### Lifecycle purge

A device is inactive when its `last_seen_at` (updated at most hourly by any authenticated request), or its `created_at` if never seen, is more than 30 days old. The purge deletes, in order:

1. **Parent profiles** with no active linked device (its parent phone or any phone of a linked follower), or, with no linked device at all, created more than 30 days ago: medicines, dose times, dose events, links, pairing codes and the `storage/app/private/photos/{profile_id}` folder. Linked phones holding a push token get `profile_deleted`.
2. **Followers** with no active device and no device holding a push token: their devices, tokens and links. The profiles they followed stay.
3. **Parent phones** attached to no profile and inactive: the device, its tokens and pairing codes.

A profile with any active linked device is never touched. Check before the first run, or any time:

```bash
php artisan lifecycle:purge --dry-run   # "Dry run: would purge N profiles, N followers, N devices."
php artisan lifecycle:purge             # "Purged N profiles, N followers, N devices."
```

A failing item is logged (`storage/logs`) with its id and exception class and skipped; the command then exits non-zero.

## Firebase service account

Push uses the FCM HTTP v1 API with a service-account JSON key (Firebase console, Project settings, Service accounts, Generate new private key). The wizard stores it at `storage/app/private/fcm.json` with mode 0600; `FCM_CREDENTIALS` in `.env` overrides the path (`config/services.php`, default `storage/app/private/fcm.json`). Never commit the key or put it under `public/`.

## Backups

Back up both:

- the MySQL database (cPanel Backup or `mysqldump`), and
- `storage/app/private` (the FCM key and the medicine box photos under `photos/`).

Keep a copy of `.env` too: its `APP_KEY` and database settings are needed to restore.

## Building a shipping package

`vendor/` must be built for the host's PHP 8.3 (`composer.json` pins `config.platform.php` to 8.3.0) and without dev packages:

```bash
composer install --no-dev --optimize-autoloader
# package backend/ (zip) for upload
composer install            # restore dev packages for tests and pint
```

Leave `.env`, `storage/app/installed.lock`, `storage/app/private/fcm.json` and logs out of the package.
