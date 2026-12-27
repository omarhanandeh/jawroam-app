# Deploying `mobile-v1`

This is one checklist for deploying the whole mobile API (Groups 1–7, Group 9, push notifications, and Group 10, the notifications inbox, in BACKEND_TASKS.md, plus the pre-production fixes of 2026-12-24) in a single release. It covers the Laravel backend and the Next.js frontend, which both change. Run it on staging first, then on production. Commands run from the Laravel app root on the server.

The smoke tests use the shell variables from BACKEND_TASKS.md "Deploy checklists":

```bash
BASE="https://<host>/api/v1/mobile"
H=(-H "Accept: application/json" -H "X-Platform: android" -H "X-App-Version: 1.0.0" -H "Accept-Language: ar")
# After login:  AUTH=(-H "Authorization: Bearer $TOKEN")
```

## Server prerequisites

Production runs plain PHP, without Docker. Checked on 2026-12-17:

- **PHP 8.2.31** (CLI), the same version as the local Docker container.
- **Extensions:** `bcmath`, `gd` (with JPEG support), `intl`, `mbstring`, `pdo_mysql`, `zip`.
- **CLI `memory_limit`:** `-1` (no limit).

Differences from the local Docker image, which lacks GD JPEG and `intl`:

- The 9 admin image tests fail in Docker only, because they need GD JPEG. Production has it, so this is accepted.
- `intl` exists on production, but the destination sorting (`DestinationCatalog::sorted`) deliberately doesn't use it. Names are lower-cased and compared by Unicode code point, so Docker and production give the same order. Keep it that way.

## Before the deploy

- [ ] **The full suite passes inside Docker on PHP 8.2.31**, the same version as production, apart from the 9 admin image tests that fail in Docker only (see "Server prerequisites"). From `~/esim`, with the compose stack up:
  ```bash
  docker compose exec app php -d memory_limit=1G vendor/bin/phpunit -c phpunit.docker.xml
  ```
- [ ] **The env keys are in the server's `.env`.** Only their names are listed here. Never copy values into docs, tickets or chat.
  - `MOBILE_MIN_APP_VERSION_IOS`, `MOBILE_MIN_APP_VERSION_ANDROID`
  - `MOBILE_LATEST_APP_VERSION_IOS`, `MOBILE_LATEST_APP_VERSION_ANDROID`
  - `MOBILE_STORE_URL_IOS`, `MOBILE_STORE_URL_ANDROID`
  - `MOBILE_FEATURE_CARD_PAYMENT`, `MOBILE_FEATURE_SAVED_CARDS`: leave them unset or `false` (card payment and saved cards are Post-MVP).
  - `MOBILE_GLOBAL_REGION_CODES` (optional, read as `config('mobile.global_region_codes')`): the comma-separated `countries.code` values of the region rows the app lists as Global (API.md §2.2). Leave it unset for the default, `GL-139`. Setting it to an empty value means the app has no Global destinations. Check that each code exists as an enabled `REGION` row; a code that isn't there is ignored. Changing it needs `php artisan config:cache` again.
  - `FRONTEND_URL` (read as `config('app.frontend_url')`): it must already be set to the website's URL, because `share_url` and the legal links use it.
  - `SANCTUM_STATEFUL_DOMAINS` isn't needed: Sanctum runs in token mode only.
  - **Push notifications** (API.md §6.6, BACKEND_TASKS.md Group 9):
    - `MOBILE_FEATURE_PUSH_NOTIFICATIONS`: leave it unset or `false` for this deploy. It's turned on after the push smoke test below.
    - `MOBILE_FCM_CREDENTIALS`: the absolute path of the Firebase service account JSON key (see "Firebase" below). Only the path goes in `.env`, never the key's contents.
    - `MOBILE_FCM_PROJECT_ID`: `jawroam-5a426`.
  - **Notifications inbox** (API.md §5.7–5.9, BACKEND_TASKS.md Group 10):
    - `MOBILE_FEATURE_NOTIFICATIONS_INBOX`: leave it unset or `false` for this deploy. It's turned on after the inbox smoke test below. It's independent of the push switch.
  - **OTP cap** (optional, API.md §1.8): `MOBILE_OTP_GLOBAL_DAILY_CAP`, the most codes `otp/send` sends from the app in a UTC day. Unset gives 1000. Set it to a few times a busy day's sign-ups and resets; a warning is logged at 80 % and when it's reached.
  - **OTP phone numbers a day** (optional, API.md §1.8): `MOBILE_OTP_PHONES_PER_DEVICE_PER_DAY` (5) and `MOBILE_OTP_PHONES_PER_IP_PER_DAY` (200), how many different numbers one device and one IP can ask codes for in a UTC day.
  - **Auth calls a minute** (optional, API.md §1.8): `MOBILE_AUTH_PER_DEVICE_PER_MINUTE` (20) and `MOBILE_AUTH_PER_IP_PER_MINUTE` (300).
  - **Sign-up calls an hour** (optional, API.md §1.8): `MOBILE_REGISTER_PER_DEVICE_PER_HOUR` (10) and `MOBILE_REGISTER_PER_IP_PER_HOUR` (200). For these six keys too, unset, `0` or an invalid value gives the default. Keep the per-IP values high: mobile carriers put thousands of customers behind one address.
  - **`account_not_found` limits** (optional, API.md §1.8): `MOBILE_ACCOUNT_NOT_FOUND_PER_DEVICE` (10), `MOBILE_ACCOUNT_NOT_FOUND_PER_IP` (100) and `MOBILE_ACCOUNT_NOT_FOUND_WINDOW_MINUTES` (15). Unset, `0` or an invalid value gives the default. Reaching one never blocks a customer; it only stops telling unknown numbers apart.
  - **Cloudflare** (API.md §1.8, `config/cloudflare.php`): `TRUST_CLOUDFLARE`. **Leave it unset (off) unless the API is reached through Cloudflare.** See "The client IP" below before deciding.
- [ ] **Firebase (push notifications).** In the Firebase console, project `jawroam-5a426`:
  - The Android app and the iOS app are added to the project.
  - **iOS needs the APNs auth key** (Apple Developer account → Keys → a key with Apple Push Notifications service, uploaded under Project settings → Cloud Messaging → Apple app configuration). Until it's uploaded, FCM refuses every iOS push (`THIRD_PARTY_AUTH_ERROR`): the server logs those as `failed` in `push_deliveries` and keeps the tokens, and Android pushes work normally.
  - A service account with only the **Firebase Cloud Messaging API Admin** role (`roles/firebasemessaging.admin`), and one JSON key for it.
  - The owner puts the JSON key on the server, **outside the repository and the web root** (for example `/etc/jawroam/fcm-service-account.json`), owned by `root:www-data` with mode `640`, so the PHP-FPM and queue workers (`www-data`) can read it and nothing else can. It's never committed, copied into the repo, attached to a ticket or pasted anywhere. Nobody reads it during the deploy: `config:cache` stores only the path.
- [ ] **Admin settings are in place:** `contact.cliq_number` is set and the main store exists. Without them, CliQ checkout returns `cliq_unavailable`. The SMS and WhatsApp credentials are already in `settings`.
- [ ] **Check the live supported-devices file on the server.** It is edited from the admin (Supported devices), and until this release it was also tracked in git. `git status` alone can hide edits to it: a clone where it has git's `skip-worktree` (or `assume-unchanged`) flag shows it as clean even when it differs (the development clone had `skip-worktree`). From the Laravel root on the server:
  ```bash
  git status --short storage/data/
  git ls-files -v storage/data/supported-devices.json     # "S" = skip-worktree, "h" = assume-unchanged, "H" = no flag
  git hash-object storage/data/supported-devices.json      # the file on disk …
  git rev-parse HEAD:storage/data/supported-devices.json   # … against the committed one: different = edited on the server
  ```
  Write down the result. If the file was edited on the server, those edits exist only there: step 3 keeps them.
- [ ] **The client IP.** The app calls Laravel directly, and the per-IP limits (`mobile-auth` 300 / min, `mobile-register` 200 / hour, the login lockout, 200 OTP phone numbers a day) count by `$request->ip()`. Check what the server sees: from a phone on mobile data, call `curl -s "${H[@]}" "$BASE/app-config"` and compare the address in the web server's access log with the phone's public IP.
  - The same address: nothing to do, leave `TRUST_CLOUDFLARE` off.
  - A Cloudflare address (it's in https://www.cloudflare.com/ips/): set `TRUST_CLOUDFLARE=true`. **Recheck the ranges first:** `config/cloudflare.php` holds Cloudflare's list as published on 2026-12-24. Compare it with https://www.cloudflare.com/ips-v4 and https://www.cloudflare.com/ips-v6 on the day you turn the switch on; if they differ, update the file (and its date) in a commit and deploy that, because a range missing from the file means every visitor through it shares one address. After `php artisan config:cache`, repeat the access-log check above and confirm a failed login from the phone is counted for the phone's IP (after 5 wrong passwords for one number, the 6th try gives `too_many_attempts`, and the same number from another network still gets through). The visitor's IP is then read from `CF-Connecting-IP`, only for requests that arrive from those ranges. If a reverse proxy of our own sits between Cloudflare and PHP (PHP sees `127.0.0.1`), also set `TRUST_CLOUDFLARE_LOCAL_PROXIES=127.0.0.1`, and only if that proxy can't be reached except through Cloudflare.
  - Any other proxy address: stop and fix the web server's real-IP setting first. Without the visitor's IP every app user shares one bucket, and sign-up stops for everyone after 200 calls an hour.
- [ ] **Merge first.** Deploy `mobile-v1` merged with `getroamify-integration`, not `mobile-v1` alone: `getroamify-integration` has a commit `mobile-v1` lacks (`bce13f6`, guide body direction), and deploying `mobile-v1` alone would take that fix off the website. On a clone, not on the server:
  ```bash
  git checkout getroamify-integration && git pull
  git merge --no-ff mobile-v1                # merges cleanly (checked 2026-12-24)
  git log --oneline -1 bce13f6               # still there
  ```
  Run the suite on the merged commit (the first item of this list), then deploy **that commit**. Below, "the release commit" means it.
- [ ] **Test accounts ready:** a verified Jordanian test customer with a delivered order, a throwaway customer to delete, and a staging phone you control for the OTP test.

## Deploy

1. [ ] **Back up the database.** This release has ten migrations (six new tables or nullable columns, two small new tables, one index on `orders`, and one data migration that changes the slug of one location). Check that the dump finished and isn't empty before going on.
2. [ ] **Maintenance mode:** run plain `php artisan down`. Don't add `--render`, so the app gets the maintenance JSON envelope rather than an HTML page.
3. [ ] **Get the code, keeping the live supported-devices file** (one time, for this release). This release stops tracking `storage/data/supported-devices.json` (it's now in `storage/data/.gitignore`; a fresh install copies `database/data/supported-devices.seed.json` there once, when the file is missing). Checking out a commit that untracks a file deletes it from the disk, so copy it aside first. Maintenance mode (step 2) keeps admins from editing it meanwhile.
   ```bash
   cp -p storage/data/supported-devices.json ~/supported-devices.before-mobile-v1.json
   php -r 'json_decode(file_get_contents(getenv("HOME")."/supported-devices.before-mobile-v1.json"), true, 512, JSON_THROW_ON_ERROR); echo "backup ok\n";'
   # Always: clear any flag, then put the committed copy back. The live file almost always differs from the
   # committed one (admins edit it), with or without a flag, and git refuses a checkout that would remove a
   # changed file. The live copy is safe in ~ (checked above). Both commands do nothing when there's nothing to do.
   git update-index --no-skip-worktree --no-assume-unchanged storage/data/supported-devices.json
   git checkout -- storage/data/supported-devices.json
   git status --short storage/data/                         # must print nothing now
   git checkout <the release commit>                        # the merged, reviewed commit; this removes the tracked file
   cp -p ~/supported-devices.before-mobile-v1.json storage/data/supported-devices.json
   git status --short storage/data/                         # must not list supported-devices.json (it's ignored now)
   git check-ignore -v storage/data/supported-devices.json  # prints the .gitignore rule
   ```
   Check that the restored file belongs to the web server user (as before, for example `www-data`) and that its hash matches the one written down before the deploy (`git hash-object` or `sha1sum`). From now on deploys never touch this file.
4. [ ] **Composer:** run `composer install --no-dev --optimize-autoloader`. This installs `laravel/sanctum`, and `google/auth` (with `firebase/php-jwt` and `psr/cache`) for push notifications.
5. [ ] **Check `personal_access_tokens`:** run `php artisan migrate:status` and confirm `2019_12_14_000001_create_personal_access_tokens_table` shows as run. If it doesn't, the next step creates it.
6. [ ] **Migrations:** `php artisan migrate --force`. The new ones are:
   - `2026_12_16_000001_add_source_to_orders_table`: adds nullable `orders.source`. Existing orders stay `null`, meaning website orders.
   - `2026_12_17_000001_add_deleted_at_to_users_table`: adds nullable, indexed `users.deleted_at`.
   - `2026_12_20_000001_create_device_check_misses_table`: a new table for the model codes the device check couldn't match (API.md §7, M3).
   - `2026_12_21_000001_create_push_tokens_table`: one FCM token per signed-in app device (API.md §7, M4). It cascades from `personal_access_tokens`.
   - `2026_12_21_000002_create_push_deliveries_table`: the push send log and once-per-event guard (API.md §7, M5).
   - `2026_12_22_000001_create_notifications_table`: Laravel's standard `notifications` table, for the app's inbox (API.md §7, M6). Nothing used it before. If `migrate` says the table already exists, stop: something else created it, and it must be looked at before going on.
   - `2026_12_24_000001_create_cliq_disabled_phones_table`: phones whose deleted account had CliQ switched off (API.md §7, M7). Small and new.
   - `2026_12_24_000002_add_status_method_created_index_to_orders_table`: the index `orders_status_method_created_idx` on `orders (status, payment_method, created_at)` for the payment-reminder query (API.md §7, M8). It's the only one that touches a big table: MySQL 8 builds it in place, and it takes a few seconds to a minute on a large `orders` table. The site is in maintenance mode meanwhile, so nothing waits on it.
   - `2026_12_25_000001_give_as_21_its_own_slug`: a data migration. The location `AS-21` "Asia (20+ areas)" shared the slug `asia-20-areas` with `AS-20`; its `slug` and `slug_ar` become `asia-20-plus-areas`. `AS-20` keeps `asia-20-areas`. It changes only values that are still `asia-20-areas`, so a slug set in the admin before the deploy is kept. If another location already uses `asia-20-plus-areas`, it stops with an error naming that location and writes nothing: change that location's slug, then run `migrate` again.
   - `2026_12_25_000002_create_order_idempotency_keys_table`: the `Idempotency-Key` values of `POST /orders` (API.md §7, M9). Small and new. The new code reads it on every app order that sends a key, so don't skip it.

   **The optional email needs no migration** (sign-up and profile in the app, API.md §4.1, §5.1). `users.email` has been nullable since `2026_09_07_000001_add_b2c_customer_fields_to_users_table` and `orders.customer_email` since `2026_05_06_100003_alter_orders_table`, both older than this release. Check that both columns say `YES` (read only):
   ```sql
   select table_name, column_name, is_nullable from information_schema.columns
   where table_schema = database() and (table_name, column_name) in (('users', 'email'), ('orders', 'customer_email'));
   ```
   If either says `NO`, stop: the database doesn't match its migrations, and sign-ups or orders without an email would fail.

   Run `php artisan migrate:status` again and confirm all ten show as run, and that nothing else is pending.

   Then run `php artisan locations:duplicate-slugs` (it only reads). It should print `No duplicate slugs.` If it lists others, give one location of each pair its own slug in the admin (Locations → Edit → Page slug, both languages) once the frontend is built (step 9). From this release `sync:locations` (daily 05:00) keeps the slugs that are set.
7. [ ] **Caches:** `php artisan config:cache`, then `php artisan route:cache`.
8. [ ] **Queue and scheduler:** `php artisan queue:restart`, then check the Supervisor workers are running again (`supervisorctl status`). OTP SMS and WhatsApp messages, provider provisioning after approval and push notifications are queued jobs; push uses the existing `default` queue, so no new worker is needed. Run `php artisan schedule:list` and check that these are listed: `push:payment-reminders` (every 5 minutes), and three `model:prune` lines, `PushDelivery` (daily 04:15), `MobileNotification` (the inbox, daily 04:30) and `DeviceCheckMiss` (unmatched device codes not seen for 90 days, daily 04:45). The reminder does nothing while push and the inbox are both off.
9. [ ] **Frontend.** The Next.js app changes in this release too: embed mode for the app's web views (`?embed=1` on `/{ar,en}/terms`, `/privacy` and `/devices`: the page content only, no header, footer, WhatsApp button or tracking), the model codes in the admin's Supported devices page, the page slug fields in the admin's location form, and editing a customer without an email in the admin's Users page. `/app-config` already sends the app to those `?embed=1` pages on `jawroam.com`, so without this step the app's web views show the whole website. From the `frontend` folder of the same release commit, the way the site is normally built and restarted:
   ```bash
   npm ci
   npm run build
   # then restart the Next.js process the usual way (for example: pm2 restart <name>, or systemctl restart <service>)
   ```
   No new frontend env keys.
10. [ ] **Leave maintenance mode:** `php artisan up`.
   - [ ] **eSIM Access top-up flag** (B-9.12, optional now): `php artisan sync:esim-packages` fills `esim_packages.support_topup_type` from the provider's `supportTopUpType`. Without it, the daily 06:00 sync does the same. Check: `select support_topup_type, count(*) from esim_packages where provider = 'esim_access' and is_active = 1 group by 1;` lists 1, 2 and 3 rather than only `NULL`. The website and the agent portal don't use it. The agent API's packages answer (`GET /api/v1/packages`) returns it as `support_topup_type`, which was always `null` and now carries the provider's value.
11. [ ] **Device model codes** (for `GET /devices/check`). Dry run first, read the report, then apply:
    ```bash
    php artisan devices:merge-identifiers database/data/device-identifiers.seed.json --dry-run
    php artisan devices:merge-identifiers database/data/device-identifiers.seed.json
    ```
    It only adds codes to devices that have none, never replaces codes an admin entered, lists unknown device ids (devices deleted or renamed on the server) and skips them, validates the whole result before writing, and backs up the previous file in `storage/data/backups`. On the current data the dry run reports about 188 codes for 112 devices; a different count means the server's data differs from the development copy, so check the unknown ids before applying. Running it again later adds nothing.

    **On a server that already ran an earlier seed** (its devices have codes, so the plain merge skips them), use `--refresh` to bring the codes in line with the corrected seed. Dry run first: it lists every code it would change (before → after), every new code, and every code it keeps because the seed doesn't list it (an admin's own codes are never removed):
    ```bash
    php artisan devices:merge-identifiers database/data/device-identifiers.seed.json --refresh --dry-run
    php artisan devices:merge-identifiers database/data/device-identifiers.seed.json --refresh
    ```
    On a server that ran the earlier seed, the dry run should list 21 changed codes and 24 new ones:
    - changed from `varies (region_variant)` to `device status`: the five Galaxy A codes (`SM-A356*`, `SM-A366*`, `SM-A546*`, `SM-A556*`, `SM-A566*`), the twelve codes of the 2020 Samsung models (S20, S20+, S20 Ultra, Note20, Note20 Ultra, Z Fold2, Z Flip) and the four Pixel 3 family codes;
    - new, answering `varies (region_variant)`: the US (`U*`) and Korean (`N`) codes of those 2020 models, two for each 5G prefix and for the Z Flip's `SM-F700*` (the LTE `SM-G980*`, `SM-G985*`, `SM-N980*` and `SM-N985*` have none), and their eight China/Hong Kong codes (`SM-G9810`, `SM-G9860`, `SM-G9880`, `SM-N9810`, `SM-N9860`, `SM-F9160`, `SM-F7000`, `SM-F7070`).

    Anything else means an admin changed those codes on the server; check the Before column before applying. It backs up the file first, like the plain merge, and running it again changes nothing.

## Smoke tests

Run them in order. Each line shows the expected result.

**Config and errors**
```bash
curl -s "${H[@]}" "$BASE/app-config"                          # 200, features false
curl -s -H "Accept: application/json" "$BASE/home"            # 422 invalid_client
curl -s "${H[@]/1.0.0/0.0.1}" "$BASE/home"                    # 426 update_required (if min is above 0.0.1)
curl -s "${H[@]}" "$BASE/nope"                                # 404 not_found, mobile envelope
```

**Website** (the frontend build of step 9, and the commit kept by the merge)
```bash
curl -s https://jawroam.com/ar/terms | grep -c '<footer'                 # 1 or more: the normal page still has its footer
curl -s 'https://jawroam.com/ar/terms?embed=1' | grep -c '<footer'       # 0: embed mode, content only
curl -sI 'https://jawroam.com/ar/devices?embed=1' | grep -i x-robots-tag # noindex
```
Open one guide page with an Arabic body from the English site and check the text reads right to left (`bce13f6`).

**Rate limit key**
```bash
for i in $(seq 1 125); do curl -s -o /dev/null -w '%{http_code}\n' "${H[@]}" -H "Authorization: Bearer made-up-$i" "$BASE/app-config"; done | sort | uniq -c
# about 120 × 200 and 5 × 429: a made-up token doesn't get its own bucket. Wait a minute before the next tests.
```

**Catalogue**
```bash
curl -s "${H[@]}" "$BASE/home"                                # featured_regions present; tabs.global.count ≥ 1
curl -s "${H[@]}" "$BASE/destinations?type=global" | jq '[.data.items[].code]'   # ["GL-139"], and not in type=region
curl -s "${H[@]}" "$BASE/destinations?type=country&search=tur"
curl -s "${H[@]}" "$BASE/destinations/turkey"                 # no data_type 3, prices {amount,currency}
curl -s "${H[@]}" "$BASE/tutorials?stage=install"
curl -s "${H[@]}" "$BASE/devices" | jq '.data.total'          # same count as the admin's enabled devices
curl -s -o /dev/null -w '%{http_code}\n' "${H[@]}" -H "If-None-Match: $(curl -s -D - -o /dev/null "${H[@]}" "$BASE/devices" | awk 'tolower($1)=="etag:"{print $2}' | tr -d '\r')" "$BASE/devices"   # 304
curl -s "${H[@]}" "$BASE/devices/check?platform=ios&model=iPhone15,2" | jq '.data.status, .data.device.id'   # "supported", "apple-iphone-14-pro" (after step 11)
curl -s "${H[@]}" "$BASE/devices/check?platform=android&model=ZZ-TEST-1" | jq '.data.status'                  # "unknown" (counted in device_check_misses)
```

**Location slugs** (the data migration, and the sync keeping slugs)
```bash
curl -s "https://<host>/api/v1/countries/asia-20-areas" | jq -r '.status'        # true: AS-20
curl -s "https://<host>/api/v1/countries/asia-20-plus-areas" | jq -r '.status'   # true: AS-21, if it's enabled
php artisan sync:locations && php artisan locations:duplicate-slugs              # on the server: "No duplicate slugs."
```

**Auth** (verified test customer)
```bash
TOKEN=$(curl -s "${H[@]}" -X POST "$BASE/auth/login" \
  -d phone=7XXXXXXXX -d country_code=JO -d password='<test-password>' -d device_name=smoke | jq -r .data.token)
AUTH=(-H "Authorization: Bearer $TOKEN")
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/auth/me"                # 200, user + esims
```
Also check that the website login for the same customer still works.

**OTP** (staging phone you control)
```bash
curl -s "${H[@]}" -X POST "$BASE/auth/otp/send" -d phone=7XXXXXXXX -d purpose=register -d channel=sms   # 200, SMS arrives
curl -s "${H[@]}" -X POST "$BASE/auth/otp/send" -d phone=7XXXXXXXX -d purpose=register -d channel=sms   # 429 otp_cooldown
```

**eSIMs**
```bash
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/esims?per_page=5"
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/esims/<id>"             # esim.install + usage
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/esims/<other-user-id>"  # 404 order_not_found
```

**Checkout** (cheap non-Jordan package; a one-use test coupon from the super-admin coupons page)
```bash
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/checkout/options?package_id=<id>&coupon_code=<test-code>"   # coupon.applied true
curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/orders" -d package_id=<id> -d payment_method=cliq -d coupon_code=<test-code>   # 201, awaiting_payment
```
Check in the database that the new order has `orders.source = 'mobile'` (it isn't shown to the app). Then reject it in the admin panel, confirm `GET /esims/<id>` reads `cancelled` / `rejected`, and switch the test coupon off.

**Logout**
```bash
curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/auth/logout"    # 200
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/auth/me"                # 401 unauthenticated
```

**Account deletion** (log in as the throwaway customer first, as in Auth above; it must have no open order)
```bash
curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/account/delete" -d current_password='<pw>'   # 200
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/auth/me"                                            # 401 unauthenticated
```

**Notifications inbox** (after the tests above; BACKEND_TASKS.md Group 10)
```bash
curl -s "${H[@]}" "$BASE/app-config" | jq .data.features.notifications_inbox   # false
curl -s "${H[@]}" "${AUTH[@]}" "$BASE/notifications"                           # 200, items: []
```
Then set `MOBILE_FEATURE_NOTIFICATIONS_INBOX=true`, run `php artisan config:cache` and `php artisan queue:restart`, place a CliQ order with the test account and **reject it in the admin panel**: `GET /notifications` lists one `order_rejected`, in Arabic with `Accept-Language: ar` and in English with `en`, `/auth/me` shows `notifications.unread_count: 1`, and `POST /notifications/read-all` brings it to 0. To turn the inbox off again, set the key to `false` and repeat both commands.

**Push notifications** (an Android test phone with the app build that registers for push, signed in as the test customer)
```bash
curl -s "${H[@]}" "$BASE/app-config" | jq .data.features    # push_notifications: false
curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/push-tokens" \
  -d token='<any test string>' -d platform=android -d locale=ar -d app_version=1.0.0   # 200
curl -s "${H[@]}" "${AUTH[@]}" -X DELETE "$BASE/push-tokens"   # 200
```
Then turn push on: set `MOBILE_FEATURE_PUSH_NOTIFICATIONS=true`, run `php artisan config:cache` and `php artisan queue:restart`, and open the app on the test phone so it registers. Place a CliQ order from the phone and **reject it in the admin panel**: within a minute the phone shows "ما وصلنا تحويلك", and `push_deliveries` has one row for the order with `status = sent`. A `failed` row with `error_code = not_configured` or `credentials_unavailable` means the env path or the key file is wrong: check them, then `config:cache` and `queue:restart` again. To turn push off again, set the key to `false` and repeat both commands; nothing else changes.

## If something fails

- An app-side failure: run `php artisan down`, move `storage/data/supported-devices.json` aside (the previous release tracks it, so its checkout would be refused or would replace it), check out the previous release, copy the live file back, then `composer install --no-dev`, `php artisan config:cache`, `php artisan route:cache`, `php artisan queue:restart`, rebuild and restart the frontend from the previous release (step 9), `php artisan up`. The migrations only add nullable columns, new tables and one index, and change one location's slug, so the previous code runs with them in place: don't roll them back. The previous release's daily `sync:locations` (05:00) rewrites every slug from the provider's name, so `AS-21` goes back to the shared `asia-20-areas`, and slugs edited in the admin are lost. The migration won't run a second time: after deploying this release again, set the slug of `AS-21` in the admin. With the previous release, `git status` lists the restored live file as modified: that's expected, don't discard it.
- Sign-ups or logins from the app answering 429 `too_many_requests` for many people at once: the server isn't seeing each phone's own IP. Do "The client IP" check in "Before the deploy" again. If `otp/send` alone answers it and the log has `[OTP] Mobile OTP daily cap reached`, the global cap was hit: look at who was sending first (an attack looks like many different numbers), then raise `MOBILE_OTP_GLOBAL_DAILY_CAP` and run `php artisan config:cache` if it was real traffic.
- The notifications inbox misbehaving: set `MOBILE_FEATURE_NOTIFICATIONS_INBOX=false`, `php artisan config:cache`, `php artisan queue:restart`. No more entries are written and the app hides the inbox.
- Push notifications misbehaving: set `MOBILE_FEATURE_PUSH_NOTIFICATIONS=false`, `php artisan config:cache`, `php artisan queue:restart`. Nothing is planned or sent after that, queued pushes are skipped, and nothing else changes.
- Data damage: restore the backup from step 1.
