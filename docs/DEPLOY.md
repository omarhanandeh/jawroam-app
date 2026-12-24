# Deploying `mobile-v1`

This is one checklist for deploying the whole mobile API (Groups 1–7 and Group 9, push notifications, in BACKEND_TASKS.md) in a single release. Run it on staging first, then on production. Commands run from the Laravel app root on the server.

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
- [ ] **Test accounts ready:** a verified Jordanian test customer with a delivered order, a throwaway customer to delete, and a staging phone you control for the OTP test.

## Deploy

1. [ ] **Back up the database.** This release has five migrations. Check that the dump finished and isn't empty before going on.
2. [ ] **Maintenance mode:** run plain `php artisan down`. Don't add `--render`, so the app gets the maintenance JSON envelope rather than an HTML page.
3. [ ] **Get the code, keeping the live supported-devices file** (one time, for this release). This release stops tracking `storage/data/supported-devices.json` (it's now in `storage/data/.gitignore`; a fresh install copies `database/data/supported-devices.seed.json` there once, when the file is missing). Checking out a commit that untracks a file deletes it from the disk, so copy it aside first. Maintenance mode (step 2) keeps admins from editing it meanwhile.
   ```bash
   cp -p storage/data/supported-devices.json ~/supported-devices.before-mobile-v1.json
   php -r 'json_decode(file_get_contents(getenv("HOME")."/supported-devices.before-mobile-v1.json"), true, 512, JSON_THROW_ON_ERROR); echo "backup ok\n";'
   # Only if git ls-files -v showed S or h: clear the flag, then put the committed copy back so the checkout isn't refused.
   git update-index --no-skip-worktree --no-assume-unchanged storage/data/supported-devices.json
   git checkout -- storage/data/supported-devices.json
   git checkout mobile-v1                                   # the reviewed commit; this removes the tracked file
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

   Run `php artisan migrate:status` again and confirm all five show as run, and that nothing else is pending.
7. [ ] **Caches:** `php artisan config:cache`, then `php artisan route:cache`.
8. [ ] **Queue and scheduler:** `php artisan queue:restart`, then check the Supervisor workers are running again (`supervisorctl status`). OTP SMS and WhatsApp messages, provider provisioning after approval and push notifications are queued jobs; push uses the existing `default` queue, so no new worker is needed. Run `php artisan schedule:list` and check that `push:payment-reminders` (every 5 minutes) and the `PushDelivery` prune (daily 04:15) are listed. They do nothing while push is off.
9. [ ] **Leave maintenance mode:** `php artisan up`.
   - [ ] **eSIM Access top-up flag** (B-9.12, optional now): `php artisan sync:esim-packages` fills `esim_packages.support_topup_type` from the provider's `supportTopUpType`. Without it, the daily 06:00 sync does the same. Check: `select support_topup_type, count(*) from esim_packages where provider = 'esim_access' and is_active = 1 group by 1;` lists 1, 2 and 3 rather than only `NULL`. The website and the agent portal don't use it. The agent API's packages answer (`GET /api/v1/packages`) returns it as `support_topup_type`, which was always `null` and now carries the provider's value.
10. [ ] **Device model codes** (for `GET /devices/check`). Dry run first, read the report, then apply:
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

**Catalogue**
```bash
curl -s "${H[@]}" "$BASE/home"                                # featured_regions present; tabs.global.count ≥ 1
curl -s "${H[@]}" "$BASE/destinations?type=global" | jq '[.data.items[].code]'   # ["GL-139"], and not in type=region
curl -s "${H[@]}" "$BASE/destinations?type=country&search=tur"
curl -s "${H[@]}" "$BASE/destinations/turkey"                 # no data_type 3, prices {amount,currency}
curl -s "${H[@]}" "$BASE/tutorials?stage=install"
curl -s "${H[@]}" "$BASE/devices" | jq '.data.total'          # same count as the admin's enabled devices
curl -s -o /dev/null -w '%{http_code}\n' "${H[@]}" -H "If-None-Match: $(curl -s -D - -o /dev/null "${H[@]}" "$BASE/devices" | awk 'tolower($1)=="etag:"{print $2}' | tr -d '\r')" "$BASE/devices"   # 304
curl -s "${H[@]}" "$BASE/devices/check?platform=ios&model=iPhone15,2" | jq '.data.status, .data.device.id'   # "supported", "apple-iphone-14-pro" (after step 10)
curl -s "${H[@]}" "$BASE/devices/check?platform=android&model=ZZ-TEST-1" | jq '.data.status'                  # "unknown" (counted in device_check_misses)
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

**Push notifications** (an Android test phone with the app build that registers for push, signed in as the test customer)
```bash
curl -s "${H[@]}" "$BASE/app-config" | jq .data.features    # push_notifications: false
curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/push-tokens" \
  -d token='<any test string>' -d platform=android -d locale=ar -d app_version=1.0.0   # 200
curl -s "${H[@]}" "${AUTH[@]}" -X DELETE "$BASE/push-tokens"   # 200
```
Then turn push on: set `MOBILE_FEATURE_PUSH_NOTIFICATIONS=true`, run `php artisan config:cache` and `php artisan queue:restart`, and open the app on the test phone so it registers. Place a CliQ order from the phone and **reject it in the admin panel**: within a minute the phone shows "ما وصلنا تحويلك", and `push_deliveries` has one row for the order with `status = sent`. A `failed` row with `error_code = not_configured` or `credentials_unavailable` means the env path or the key file is wrong: check them, then `config:cache` and `queue:restart` again. To turn push off again, set the key to `false` and repeat both commands; nothing else changes.

## If something fails

- An app-side failure: run `php artisan down`, move `storage/data/supported-devices.json` aside (the previous release tracks it, so its checkout would be refused or would replace it), check out the previous release, copy the live file back, then `composer install --no-dev`, `php artisan config:cache`, `php artisan route:cache`, `php artisan queue:restart`, `php artisan up`. The migrations only add nullable columns and new tables, so the previous code runs with them in place: don't roll them back. With the previous release, `git status` lists the restored live file as modified: that's expected, don't discard it.
- Push notifications misbehaving: set `MOBILE_FEATURE_PUSH_NOTIFICATIONS=false`, `php artisan config:cache`, `php artisan queue:restart`. Nothing is planned or sent after that, queued pushes are skipped, and nothing else changes.
- Data damage: restore the backup from step 1.
