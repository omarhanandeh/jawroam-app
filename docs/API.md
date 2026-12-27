# Jawroam Mobile API v1: Target Contract (MVP)

**Status:** this is a target design; none of it exists yet. It will be built from scratch on the backend branch **`mobile-v1`**, created from the latest **`origin/getroamify-integration`**, under **`/api/v1/mobile`**.

**Scope:** the MVP described in [PLAN.md](PLAN.md) §6: Phases 0–5, **CliQ only**, **with promo codes** (coupons, §6.1, §6.2). These are Post-MVP (§9): card payment, saved cards, top-up, invoices, and order cancellation by the customer. The native device check (§3.6, §3.7) was added on 2026-12-20. **Push notifications** (§3.1 `features.push_notifications`, §5.5, §5.6, §6.6) were added on 2026-12-21, as backend Group 9 after the MVP. The **notifications inbox, v1** (§3.1 `features.notifications_inbox`, §4.7 `notifications`, §5.7–5.9) was added on 2026-12-22, as backend Group 10. **Usage is in the MVP** (§2.4).

**Sources:**
- Field names and rules come from the backend branch **`getroamify-integration`**, which is the real main line: its models, migrations, enums and services.
- **Pinned base commit:** `origin/getroamify-integration` **`2c9e708`** (2026-12-17, "feat(guides): tap-to-zoom lightbox for tutorial images"). It includes the coupons feature (PR #146) that §6.1 and §6.2 use. Since `80125e3`: PR #151 (WhatsApp `esim_delivery`) changes only how the "eSIM ready" WhatsApp message is sent: `Order::storeActivationCode()` and `markSuccess()` now queue `SendOrderReadyWhatsAppJob` with a trigger, a new `whatsapp_messages` table records each send, and a 131053 webhook failure sends one SMS. Order statuses, columns, `CliqOrderService` and the checkout and coupon services are unchanged, so §2.4 and §6 are unchanged. The tutorials commit only touches `frontend/` (image zoom on guide pages), so `GET /tutorials` (§3.5) is unchanged. Earlier: PRs #147–#149 only touched `frontend/`.
- **The base branch moves fast.** Before starting each backend group (§11), fetch, compare the branch tip with the pinned commit (`git log 2c9e708..origin/getroamify-integration`), re-check the services that group reuses, then update the pinned commit here.
- That branch sells packages from **two eSIM providers**: eSIM Access and **Roamify**. Each location picks one provider in `countries.supplier`, and `EsimPackage::fromSelectedSupplier()` applies that choice. The contract hides the provider from the app; where the providers behave differently, this document says so.
- The old `mobile-api` branch was read only to understand the business logic. Nothing in this contract depends on it.

**Markers used in this document:**

| Marker | Meaning |
|---|---|
| 🗄️ **new column / table** | Needs a migration on `getroamify-integration`. All migrations are listed in §7. |
| 🛰️ **needs provider check** | The value comes from an eSIM provider. §8 lists what the backend code shows each provider supports, and what still needs a test with real eSIMs. |
| ❓ **decide** | An open choice for the backend. A default is proposed. |
| ✅ **Decided** | A choice that was open and has been made. |

---

## Contents

1. [Conventions](#1-conventions)
2. [Shared objects](#2-shared-objects)
3. [Config and catalogue](#3-config-and-catalogue)
4. [Auth](#4-auth)
5. [Account](#5-account)
6. [Checkout and eSIMs](#6-checkout-and-esims)
7. [Database changes](#7-database-changes)
8. [Provider-dependent data](#8-provider-dependent-data-needs-provider-check)
9. [Out of scope (Post-MVP)](#9-out-of-scope-post-mvp)
10. [Screen → endpoint map](#10-screen--endpoint-map)
11. [Build order for Laravel](#11-build-order-for-laravel)

---

## 1. Conventions

### 1.1 Base URL and headers

`{BASE_URL}/api/v1/mobile`

| Header | Required | Value |
|---|---|---|
| `Accept` | yes | `application/json` |
| `Accept-Language` | no | `ar` (default) or `en`. Sets the language of `message` and of localised fields such as `name`. |
| `X-Platform` | yes | `ios` or `android`. If it's missing or invalid, the server returns 422 `invalid_client`. |
| `X-App-Version` | yes | Semver, for example `1.0.0`. If it's missing or invalid, the server returns 422 `invalid_client`. |
| `X-Device-Model` | no | For example `iPhone15,2`. Stored with the token, and on login in `user_devices.device_model` (a column the base branch added, with `os_version`). |
| `X-Device-Id` | no | A random id the app makes once per install (a UUID), 16–64 letters, digits, `-` or `_`; not a hardware or advertising id. Used only as the key of the per-device limits of §1.8 (`mobile-auth`, `mobile-register`, the `otp/send` phone numbers, `account_not_found`), and never stored in the database or logged. A missing or invalid value is ignored: only the much higher per-IP limits apply then. **The app should send it on every request.** Added 2026-12-27. |
| `Authorization` | for 🔒 endpoints | `Bearer <token>` |

🔒 marks endpoints that require a token. 🔓 marks endpoints where a token is optional.

**Language** (✅ **Decided 2026-12-16**): `Accept-Language` **always** picks the response language, for success and error responses alike, signed in or not. A missing header, or one that names neither `ar` nor `en`, gives `ar`. `users.locale` never overrides it: it's only a stored preference that the app syncs with `PATCH /settings` (§5.3). The rule lives in `SetMobileLocale`, which both the mobile route group and the mobile error renderer use. The website keeps its own rule.

**Exception: `GET /app-config` (§3.1)** skips both client checks. Missing or invalid `X-Platform` / `X-App-Version` don't give 422 `invalid_client`, and an old version doesn't give 426 `update_required` (§1.7). The app needs this endpoint to learn `min_app_version` and the store URLs, so it must always answer. The app still sends the headers, and the server stores them when they're valid.

### 1.2 Response envelope

**Every** endpoint, including lists, uses the same envelope.

**Success:**

```json
{ "status": true, "message": "OK", "data": { } }
```

- `data` is always an object, never a bare array. Lists go under a named key, such as `data.items`.
- `message` is a short localised text. The app may show it in a toast but must not parse it.

**Error:**

```json
{
  "status": false,
  "message": "Localised text the app can show",
  "error_code": "otp_cooldown",
  "errors": { "phone": ["…"] },
  "data": { "resend_cooldown": 42, "blocked_until": null }
}
```

- `error_code` is **always present** on errors and is in `snake_case`. The app branches on `error_code`, never on `message`.
- `errors` appears **only with 422 `validation_failed`**. It maps each field name to a list of localised messages, in the same format as Laravel's validator.
- `data` is optional on errors. It appears only for the codes documented as carrying it: OTP timing, `otp_invalid`, lockouts and rate limits (`retry_after`), `account_has_open_orders`, and `cliq_daily_limit` on `POST /orders` (§6.2).

✅ **Decided:** errors may carry an optional `data` object. It's the only key added to the error shape `{status, message, error_code, errors?}`, and OTP errors need it to carry `resend_cooldown` and `blocked_until`.

### 1.3 Money

Every price is an object:

```json
{ "amount": 9.5, "currency": "JOD" }
```

- `amount` is a JSON **number**, rounded the same way the backend stores it (`PriceQuote::amount()`). The app does all formatting: decimals, symbol and Western digits.
- `currency` is an ISO 4217 code from `currencies.code`.
- In the MVP every price is in **JOD**, because CliQ is paid in JOD (`CliqCheckoutService::CURRENCY`). There's no currency parameter and no `users.currency_code` column. Multi-currency is Post-MVP.
- Prices use the existing `PackagePriceService::b2c($package, 'JOD', $store)`. At checkout they also use `DiscountService::forQuote(..., 'cliq')`. This gives the same CliQ price as the website.

### 1.4 Other formats

| Kind | Format |
|---|---|
| Timestamps | ISO 8601 in UTC with an offset, for example `2026-12-11T09:30:00+00:00`. `null` when unknown. |
| IDs | Integers (database ids). One exception: notification ids (§5.7) are UUID strings, as Laravel's `notifications` table stores them. |
| Phones | E.164, for example `+962791234567`. Requests may instead send local digits plus `country_code` (§4). |
| Booleans | Real JSON booleans. |
| Missing values | Keys are always present. A value that isn't known is `null`; keys are never left out. |

### 1.5 Pagination

Lists that can grow take `?page=1&per_page=20`. `per_page` is capped at 50. The response looks like this:

```json
"data": {
  "items": [ ],
  "pagination": { "page": 1, "per_page": 20, "total": 37, "has_more": true }
}
```

### 1.6 Auth tokens

- These endpoints return `data.token`, a Sanctum personal access token in the form `{id}|{random}`. The app treats it as an opaque string: it stores it and sends it back, and never parses it or assumes a length.
  - `POST /auth/login`
  - `POST /auth/otp/verify` with purpose `register`
  - `POST /auth/reset-password`
- Tokens are **Laravel Sanctum personal access tokens**, stored in `personal_access_tokens`. Each device gets its own token.
  - The app sends it as `Bearer <token>`.
  - Sanctum stores only `sha256` of the random part, as `users.api_token` does today.
  - `name` holds the device name from `device_name` (or `"{platform} app"`). Platform, app version and device model are recorded in `user_devices` by `UserDeviceRecorder`, not on the token.
  - Sanctum updates `last_used_at` on every request.
  - `users.api_token` stays as it is. The website's `auth.customer` middleware uses it, so a mobile login never signs the user out of the website, and the reverse is also true.
  - The exceptions are a password reset, a password change and account deletion: each also clears `users.api_token`, so website sessions end too. The website already does this on its own password reset.
- **Sanctum on `mobile-v1`:** installed in B-3.1 (`laravel/sanctum` v3.3.3). `origin/getroamify-integration` doesn't have it yet; it arrives with the `mobile-v1` merge.
  - `User` uses `HasApiTokens`. `config/sanctum.php` is published with `expiration = null`, so tokens don't expire on a timer.
  - **Token mode only:** `config('sanctum.guard')` is `[]`, so the Sanctum guard never checks a web session and accepts only personal access tokens. `EnsureFrontendRequestsAreStateful` isn't enabled anywhere, so Sanctum's cookie/SPA mode never touches the website. `stateful` and `SANCTUM_STATEFUL_DOMAINS` are unused.
  - The `personal_access_tokens` migration (`2019_12_14_000001_create_personal_access_tokens_table.php`) has been in the repo since the initial commit, so there's no new migration. `Sanctum::ignoreMigrations()` stops the package from loading its own copy. Check `php artisan migrate:status` on each environment to confirm the table exists.
  - The two token kinds are kept apart: a Sanctum token is rejected by `auth.customer`, `auth.agent` and `auth.admin`, and a website `api_token` is rejected by the Sanctum guard.
- A user can hold at most **5** mobile tokens. Creating a sixth deletes the token with the oldest `last_used_at`; a token that was never used counts from its `created_at` (`MobileTokens::issue`).
- Tokens don't expire on a timer. They're deleted in these cases:
  - Logout deletes the current token.
  - A password change deletes all tokens except the current one, and clears `users.api_token`.
  - A password reset deletes all tokens, and clears `users.api_token`.
  - Account deletion deletes all tokens.
  - Deleting a token, for any of these reasons or when a sixth token prunes the oldest, also deletes that device's push token (§5.5), through a database cascade.
- **`auth.mobile` is the only protection for 🔒 mobile routes** (`AuthenticateMobileCustomer`, B-3.3). It runs the Sanctum guard itself, so routes use `auth.mobile` alone, never `auth:sanctum`: that would skip the customer rules below. `MobileEndpointSweepTest` counts only `auth.mobile` as protected. It runs before route-model binding, so a guest gets 401, not 404.
- `auth.mobile` accepts the token only when it belongs to a `User` with `role = customer`, `status = active`, `deleted_at = null` and no linked agent. These are the same rules as `AuthenticateCustomer`. (The `deleted_at` check comes with the column, in B-5.1.)
  - A valid token whose user has `status = suspended` gives **403 `account_suspended`**, the same code as login (§4.4). The app signs the user out (clears the token and cached user) and shows the server's `message`.
  - Anything else gives 401 `unauthenticated`.

### 1.7 Status codes and common error codes

| HTTP | `error_code` | When |
|---|---|---|
| 401 | `unauthenticated` | There's no token, the token is unknown, or it was revoked. The app clears the token and goes to Login. |
| 403 | `account_suspended` | `users.status = suspended`, on login and on every 🔒 endpoint. The app signs the user out and shows the message. |
| 403 | `forbidden` | The request is understood but not allowed (an authorization check refused it). The app shows the message and stays on the screen. |
| 404 | `not_found` | Unknown route or record. Some endpoints use a more specific code, listed with the endpoint. |
| 409 | (per endpoint) | A business rule refused the request, for example `cliq_jordan_only`. |
| 422 | `validation_failed` | The form request failed. The response includes `errors`. |
| 422 | `invalid_client` | `X-Platform` or `X-App-Version` is missing or invalid. |
| 426 | `update_required` | `X-App-Version` is below `min_app_version` for the platform. Every endpoint returns this except `GET /app-config`. |
| 429 | `too_many_requests` | A plain rate limit. `data.retry_after` gives the seconds to wait. |
| 500 | `server_error` | Anything unexpected. The message is generic. |
| 503 | `maintenance` | Laravel maintenance mode. |

Codes specific to an endpoint are listed with that endpoint.

### 1.8 Rate limits

These named limiters are defined in `RouteServiceProvider`:

| Limiter | Limit | Applies to |
|---|---|---|
| `mobile` | 120 / min per token or IP | Every endpoint except the `mobile-auth` ones |
| `mobile-auth` | 20 / min per device (`X-Device-Id`) and 300 / min per IP | login, register, `otp/*`, reset-password |
| `mobile-register` | 10 / hour per device (`X-Device-Id`) and 200 / hour per IP | register, on top of `mobile-auth` |
| `mobile-checkout` | 10 / min per user | `POST /orders` |

**Per token** means a real Sanctum token: one that exists and hasn't expired. A bearer value that names no token (made up, revoked, logged out) counts against the caller's IP, so it never opens a new bucket (`MobileRateLimit::clientKey()`).

**`mobile-auth`** (changed 2026-12-27; it was 20 / min per IP) counts all its endpoints together. The device is the main limit. The IP limit is high because mobile carriers put thousands of customers behind one address (CGNAT). Without a valid `X-Device-Id`, only the IP limit counts. A call refused for the device isn't counted for the IP. Both are in `config('mobile.auth')`, env `MOBILE_AUTH_PER_DEVICE_PER_MINUTE` and `MOBILE_AUTH_PER_IP_PER_MINUTE`. These endpoints don't go through `mobile`, whose 120 per IP would come first.

**`mobile-register`** (changed 2026-12-27; it was 20 / hour per IP) works the same way: the device is the main limit, and without a valid `X-Device-Id` only the IP limit counts. Every call counts, refused ones (`phone_taken`, `validation_failed`) included. Both are in `config('mobile.auth')` (`register_per_device_per_hour`, `register_per_ip_per_hour`), env `MOBILE_REGISTER_PER_DEVICE_PER_HOUR` and `MOBILE_REGISTER_PER_IP_PER_HOUR`. The website keeps its own 5 an hour.

There's **no per-phone limiter on `otp/send`**. `OtpService`'s own rules (§4.2) are the only per-phone limit, so a send inside the cooldown always reaches the app as `otp_cooldown` with its `resend_cooldown`, never as a generic `too_many_requests`.

**Three daily caps on `otp/send`** (`OtpSendLimits`, added 2026-12-24, per device since 2026-12-27), so nobody can send codes to an endless list of numbers:

| Cap | Limit | When it's reached |
|---|---|---|
| Different phone numbers per device (`X-Device-Id`): the main cap | 5 per UTC day (`config('mobile.otp.phones_per_device_per_day')`, env `MOBILE_OTP_PHONES_PER_DEVICE_PER_DAY`) | 429 `too_many_requests` for a 6th number, whatever the IP. Without a valid `X-Device-Id` only the IP cap counts. |
| Different phone numbers per IP | 200 per UTC day (`config('mobile.otp.phones_per_ip_per_day')`, env `MOBILE_OTP_PHONES_PER_IP_PER_DAY`) | 429 `too_many_requests` for a 201st number. For both this cap and the device's: a number already used that day is not counted again; the per-phone rules decide. A refused number isn't counted for either. A registered phone (`phone_taken`) isn't counted. An `account_not_found` answer isn't counted either, because nothing is sent. The silent 200 for a reset that can't be done (§4.2) is counted, so it looks like a real send. |
| Codes sent from the app, all users | 1000 per UTC day (`config('mobile.otp.global_daily_cap')`, env `MOBILE_OTP_GLOBAL_DAILY_CAP`) | 429 `too_many_requests` for every send until the next day. A warning is logged once at 80 % and once at the cap. Only codes really sent count (not `otp_cooldown`, `otp_blocked` or `phone_taken`). |

All three answer with `data.retry_after`, the seconds to the next UTC day. The app shows the generic "too many requests" message.

**Limits on `account_not_found`** (`AccountNotFoundLimits`, added 2026-12-27), so nobody can scan numbers for accounts. `POST /auth/login` and `POST /auth/otp/send` with `purpose=reset` share the counts, set in `config('mobile.account_not_found')`:

| Count | Default | Env |
|---|---|---|
| `account_not_found` answers per device (`X-Device-Id`, §1.1): the main limit | 10 | `MOBILE_ACCOUNT_NOT_FOUND_PER_DEVICE` |
| `account_not_found` answers per IP: high, because mobile carriers put thousands of customers behind one address (CGNAT) | 100 | `MOBILE_ACCOUNT_NOT_FOUND_PER_IP` |
| The window both are counted in, in minutes | 15 | `MOBILE_ACCOUNT_NOT_FOUND_WINDOW_MINUTES` |

- **They never refuse a request or return 429.** Once either is reached, the server just stops saying `account_not_found` until the window ends:
  - A registered phone goes on as usual: login works and the reset code is sent.
  - An unknown phone gets the neutral answer: 401 `invalid_credentials` on login (the same as a wrong password), or the 200 of a real send on `otp/send`, with nothing sent.
- The app needs no handling for this: it can always get `invalid_credentials` or a 200 for a phone with no account.
- Without a valid `X-Device-Id`, only the IP limit counts.
- Only answers that really said `account_not_found` count, the same number twice included. A device over its limit therefore doesn't use up the IP's count.
- `purpose=register` and `/auth/register` aren't affected.
- The other limits still apply, and can still give a 429: `mobile-auth`, the login locks (§4.4) and the `otp/send` caps above.

**The client IP.** Per-IP limits use the connecting address. Behind Cloudflare that would be a Cloudflare edge shared by everyone, so the server has a switch (`TRUST_CLOUDFLARE`, off by default, `config/cloudflare.php`): on, a request that arrives from one of Cloudflare's published ranges gets its IP from `CF-Connecting-IP`; from any other address the header is ignored.

---

## 2. Shared objects

### 2.1 `User`

Comes from `users`.

```json
{
  "id": 42,
  "name": "Omar Ali",
  "initials": "OA",
  "email": "omar@example.com",
  "phone": "+962791234567",
  "phone_verified": true,
  "locale": "ar",
  "created_at": "2026-11-01T10:00:00+00:00"
}
```

| Field | Source |
|---|---|
| `id`, `name`, `email`, `phone`, `locale`, `created_at` | The columns with the same names. `email` is `null` for a customer who has none: it's optional at sign-up (§4.1) and can be removed (§5.1). |
| `initials` | Derived from `name`: the first letter of the **first and the last name part**, in upper case; one part gives one letter. Arabic `عبد` and the word after it form one part, and a leading `ال` is skipped when taking a part's letter. Diacritics and tatweel never become an initial. Examples: "Omar Ali Hanandeh" → "OH", "عبد الله محمد" → "عم", "عمر الحنانده" → "عح", "عبد الرحمن" → "ع", "Omar" → "O". |
| `phone_verified` | `phone_verified_at !== null`. |

### 2.2 `Destination`

Comes from `countries`. It's used in the lists on 01 and 01.1 and in the header of 02 and 03.

```json
{
  "id": 7,
  "type": "country",
  "code": "TR",
  "slug": "turkey",
  "name": "تركيا",
  "name_alt": "Turkey",
  "flag_url": "https://…/flags/tr.svg",
  "image_url": "https://…/countries/turkey.jpg",
  "countries_count": null,
  "from_price": { "amount": 4.5, "currency": "JOD" },
  "is_popular": true
}
```

| Field | Source |
|---|---|
| `type` | `country`, `region` or `global`. A row with `countries.type = 'REGION'` (`Country::isRegion()`) is a `region`, or `global` when its `code` is in `config('mobile.global_region_codes')` (default `['GL-139']`, case-insensitive; `DestinationCatalog::typeOf()`). Every other row is a `country`. ✅ **Decided 2026-12-20:** global is decided by the region row's code, **not** by `esim_packages.region` (the sync writes the country-code list there, never `'global'`) or by the name. The same rule types every `Destination`: lists, `home.popular` / `featured_regions`, `covering_regions`, banner links, checkout and an order's `package.destination`. A global row appears only under `type=global` and in `tabs.global.count`, never in the Regions tab. Mobile API only: the website keeps its own rule. |
| `code` | `countries.code`. For a region this is the region code, for example `EU-42`. |
| `slug` | `countries.slug`. The English slug is used in both languages, so routes stay the same when the user switches language. |
| `name` | `name_ar` for `ar`, `name` for `en`. |
| `name_alt` | The name in the other language: `countries.name` for `ar`, `name_ar` for `en`. Sent on every `Destination` (lists, `home.popular`, the header of 02 and 03, `covering_regions`). It's the second line of the rows on 01.1, so a customer can find a country by either name; the server's `search` already matches both (§3.3). `null` only when that column is empty. |
| `flag_url` | Built from `code` for countries. `null` for regions. |
| `image_url` | The banner the website shows on this destination's page, as an absolute URL (`LocationBannerResolver`, the same code as the website). In order: the location's own `countries.banner_image`; for a country only, the banner of the first enabled region that covers it and has one (by `sort`, then `name`); the default banner (`/images/banners/default-location.webp`). It's the same in both languages and **never `null`**. The `banners` table plays no part: its rows (`home`, `store`) have dates, an active flag and an order, location banners don't. ✅ **Changed 2026-12-25:** it used to be only the location's own banner, else `null`. |
| `countries_count` | For regions and global, the number of enabled countries in `sub_locations`, so it always equals the length of `covered_countries` (§3.4). `null` for countries. ✅ **Changed 2026-12-25:** it used to count every entry of `sub_locations`. |
| `from_price` | The lowest `Package.price` among the destination's purchasable packages (§2.3). A destination with **no purchasable package isn't returned** in any list. |
| `is_popular` | `countries.is_featured`. |

Only destinations whose `countries.status` is active are returned.

### 2.3 `Package` (a purchasable offer)

Comes from `esim_packages`. **Only purchasable packages are returned.** A package is purchasable when all of the following are true:
- `is_active = true`.
- `data_type` is `1` (fixed data) or `2` (unlimited). **Daily packages (`data_type = 3`) are never returned.** This matches `CliqCheckoutService::unavailableReason()` and the card checkout.
- `PackagePriceService::b2c()` gives a price above 0.
- The package comes from its location's chosen provider: the query uses **`EsimPackage::fromSelectedSupplier()`**, as the website and both checkouts do on the base branch. A package from the other provider is never listed or sold.
- `requires_travel_date = false`. ✅ **Decided:** packages that need a travel start date are left out of the mobile API for now. Some Roamify packages need one when the eSIM is generated (`requirements.travelDate`, saved in `esim_packages.requires_travel_date`), but `RoamifyService::applyEsim()` sends only `esimId`. The website still sells them. Checkout (6.1, 6.2) refuses them too, with 404 `package_not_found`.

**There are two kinds of unlimited package, one per provider:**

| Provider | How it's stored | How the API lists it |
|---|---|---|
| eSIM Access | `data_type = 2`. The price is **per day**. | **One offer per period.** The package appears once for each value in `StoreCheckoutService::UNLIMITED_DAYS` (3, 7, 14 and 30), each with its own `days` and its own price, `b2c()->times(days)`. Checkout needs `days`. |
| Roamify | `is_unlimited = true`, `data_type = null`, `data_volume = 'Unlimited'`. The price covers the **whole** `duration` (`RoamifyPackageSyncService` never uses `data_type 2` for this reason). | **One offer**, with `days = duration`. Checkout doesn't take `days`. |

As a result, the app can show and buy every list item the same way, and the duration chips on 02 and 03 count items by `days`.

```json
{
  "offer_id": "318:7",
  "package_id": 318,
  "type": "unlimited",
  "name": "Turkey Unlimited",
  "days": 7,
  "data_gb": null,
  "data_mb": null,
  "daily_cap": { "data_gb": 1, "data_mb": 1024, "after_cap": "512 Kbps", "period": "day" },
  "price": { "amount": 21.0, "currency": "JOD" },
  "original_price": null,
  "best_value": false,
  "popular": true,
  "speed": "4G/5G",
  "operators": ["Turkcell", "Vodafone"],
  "topup_supported": false,
  "validity_starts": "on_first_use",
  "covered_countries_count": 1
}
```

| Field | Source and rule |
|---|---|
| `offer_id` | `"{package_id}"` for data packages and `"{package_id}:{days}"` for unlimited ones. The app uses it only as a list key. |
| `package_id` | `esim_packages.id`. Checkout receives it together with `days`. |
| `type` | `unlimited` when `data_type = 2` (eSIM Access) or `is_unlimited = true` (Roamify); otherwise `data` (`data_type = 1`). |
| `name` | `esim_packages.name`. ✅ **Decided:** there's no Arabic name column, so the app builds its own localised title from the destination name, `type`, `data_gb` / `data_mb` and `days` (TASKS.md "Package titles"), and uses `name` only as a fallback. |
| `days` | `esim_packages.duration`, except for eSIM Access unlimited offers, where it's the offer's period (3, 7, 14 or 30). |
| `data_gb`, `data_mb` | `data` only; both are `null` for `unlimited`. They're parsed from `esim_packages.data_volume`, which both providers store as text such as `"5GB"` or `"500MB"` using base 1024 (`EsimPackageData::formatVolume` and `RoamifyPackageSyncService::formatMb`). `data_mb` is the exact value in MB, as an integer. `data_gb` is `data_mb / 1024`, rounded to 2 decimals. The app shows MB when `data_gb < 1`. |
| `daily_cap` | `unlimited` only; `null` for `data`. An object `{data_gb, data_mb, after_cap, period}`, or `null` when the provider gives no cap. It comes from a different place for each provider:<br>• **Roamify:** `data_gb` / `data_mb` are parsed from `esim_packages.fup_threshold` (for example `"1GB"`, from Roamify's `throttle.throttleThreshold`). `after_cap` is `fup_policy` (for example `"384 Kbps"`, from `throttle.throttleSpeed`). Both are filled by the package sync. `period = "day"`.<br>• **eSIM Access:** `data_gb` / `data_mb` are parsed from `data_volume`, which for `dataType 2` is the daily high-speed allowance. `period = "day"`. `after_cap` is `fup_policy` if it's set.<br>✅ **Confirmed (B-8.1, 2026-12-17):** both providers work the same way. The cap is per day (for example 1 GB a day), renewed every day for the plan's days, and after the cap the speed drops to `fup_policy`. `after_cap` is the `fup_policy` text as stored, and the app shows it unchanged.<br>The server always sends `period = "day"` when there's a cap. The app still shows "per day" only when `period = "day"`, and shows the cap without a period if it's ever `null`. |
| `price` | `PackagePriceService::b2c($package, 'JOD', $store)`, multiplied by `days` for unlimited. This is the price **after** the package discount and **before** any payment-method discount. |
| `original_price` | The price before the package discount when one applies, otherwise `null`. The card uses it to show a struck-through price. |
| `best_value` | `esim_packages.badge = 'best_value'`. |
| `popular` | `esim_packages.badge = 'popular'`. |
| `speed` | `esim_packages.speed`, or `null`. |
| `operators` | `EsimPackage::operatorNames()`, a list of strings. It already handles both providers: eSIM Access `operatorList` objects (`operatorName`) and Roamify carrier names (`signals[0].carriers`). Resolved, no provider check needed. |
| `topup_supported` | Roamify: `esim_packages.with_top_up` (Roamify's `withTopUp`; `null` is treated as `false`). eSIM Access: `support_topup_type` is set and isn't `1`, and the package isn't a daily-limit plan (`data_type` 2 or 3), which can never be topped up (`TopUpEligibility::flagAllows()`). ✅ **Checked 2026-12-21** against real `/open/package/list` responses: the provider's key is `supportTopUpType` (capital U); `1` = no top-up, `2` = top-up (every data plan we've topped up), `3` = only on daily plans. Until then the sync read `supportTopupType`, so the column was `null` everywhere and this field was `false` for every eSIM Access package. No MVP screen uses this field. |
| `validity_starts` | `on_install` when `active_type = 1`, `on_first_use` when `active_type = 2` (`EsimPackage::validityFromFirstUse()`), otherwise `null`. Roamify fills `active_type` from its `activation` field (`installation` or `first-use`). Lets 02 / 03 say when the days start counting. |
| `covered_countries_count` | The number of ISO codes in `location_code`. It's 1 for a single country. |

### 2.4 `Order` (an eSIM order, as the app sees it)

Comes from `orders`, limited to rows where `customer_user_id` is the current user. It's used by `GET /esims`, `GET /esims/{id}` and the order screens 06 and 06a.

```json
{
  "id": 1201,
  "order_number": "JW-20261211-0042",
  "status": "awaiting_payment",
  "cancel_reason": null,
  "payment_method": "cliq",
  "price": { "amount": 9.5, "currency": "JOD" },
  "created_at": "2026-12-11T09:30:00+00:00",
  "paid_at": null,
  "package": {
    "package_id": 318,
    "type": "data",
    "name": "Turkey 5GB 7 Days",
    "data_gb": 5,
    "data_mb": 5120,
    "days": 7,
    "daily_cap": null,
    "destination": { "code": "TR", "slug": "turkey", "name": "تركيا", "flag_url": "https://…/flags/tr.svg", "type": "country" }
  },
  "cliq": {
    "payment_ref": "482913",
    "alias": "JAWROAM",
    "amount": { "amount": 9.5, "currency": "JOD" },
    "status": "pending"
  },
  "discount": {
    "coupon_code": "JAW20",
    "original": { "amount": 10.5, "currency": "JOD" },
    "package_discount": { "amount": 0.0, "currency": "JOD" },
    "coupon_discount": { "amount": 1.0, "currency": "JOD" },
    "payment_discount": { "amount": 0.0, "currency": "JOD" }
  },
  "esim": null
}
```

**`status`** is worked out on the server, so the app never has to combine raw columns. The rules are checked in order, and the first one that matches wins.

The mapping is implemented **once**, in its own class `App\Support\Mobile\MobileOrderStatus`, and every endpoint that needs an order's app status uses it. The class has two parts:
- `MobileOrderStatus::of(Order $order): string`, which returns the `status` below, and `cancelReason(Order $order): ?string`.
- `MobileOrderStatus::scopeTo(Builder $query, array $statuses)`, the same rules as SQL conditions on `orders`. It's used to count or filter orders without loading them: `GET /auth/me` (`esims.awaiting_payment`), `GET /esims?status=`, and the open-orders check on account deletion (§5.4).

Unit tests check that both parts give the same answer for every combination of columns.

| `status` | Rule |
|---|---|
| `cancelled` | `orders.status` is `cancelled` or `force_cancelled`. |
| `failed` | `orders.status = failed`. |
| `awaiting_payment` | `customer_status = pending` and `orders.status = pending`. |
| `processing` | `orders.status` is `pending` or `processing`, for example a CliQ order that's approved but that the provider hasn't finished. |
| `expired` | `orders.status = success` and `Order::isExpired()` is true. On the base branch `Order::expiresAt()` also stops at `orders.provider_expired_at`, which the Roamify `EXPIRED` event sets. 🛰️ |
| `active` | `orders.status = success` and `activated_at !== null`. Both providers fill `activated_at` automatically (§8). |
| `ready` | `orders.status = success` and the eSIM isn't activated yet, so it's ready to install (11.1.1b). |

`ready` vs `active` is **in the MVP**: 11.1.1b shows the install card and 11.1.1c shows the active state with usage.

A Roamify eSIM that the provider revoked or deleted (`REVOKED` / `DELETED`) isn't a separate status: the webhook only flags the order for an admin (`needs_review`), and the order keeps its status.

**`cancel_reason`** is set only when `status = cancelled`. It has one of these values:
- `rejected`: `customer_status = rejected`, meaning an admin cancelled the CliQ order (`CliqOrderService::reject()`), for example because the transfer never arrived.
- `cancelled`: any other cancellation.

**`payment_method`** is never `null`. It's one of three values, checked in this order (✅ **Decided 2026-12-16**):
- `cliq`: a CliQ order. CliQ orders are identified by `customer_status !== null` (`Order::isCliq()`), **not** by `orders.payment_method`, which is `wallet` for CliQ orders on the base branch. Every order the app creates in the MVP is `cliq`.
- `agent`: an order placed through the admin or agent panel (`buyer_type = agent`) and linked to the customer by phone (`CustomerOrderLinker`). The customer didn't pay it in the app or on the website.
- `card`: any other customer order, which is a card payment on the website (HyperPay). Post-MVP, card orders from the app use it too.

**`price`** is what the customer pays: `display_price` and `display_currency`, both set from `PriceQuote::snapshot()` at checkout. `orders.price` is the USD amount charged to the store's wallet and is **never** shown.
- `price` is **`null`** for legacy orders without `display_price` (✅ **Decided 2026-12-16**). The server never falls back to `orders.price`. The app then shows no price, and `cliq.amount` is `null` too.

**`paid_at`** is `orders.paid_at`, the time an admin marked the CliQ transfer as received (`CliqOrderService::markPaid`).

**`discount`** is the price breakdown the customer saw at checkout, so the payment card on 11.1.1a, b and c can show the discount lines. It's `null` when the order wasn't discounted (`orders.discount_snapshot` is `null`, or has no `display` block).

| Field | Source |
|---|---|
| `coupon_code` | The code of `orders.coupon_id` (`coupons.code`), or `null` when no coupon applied. The snapshot's `coupon.code` is the fallback if the coupon row was deleted. |
| `original` | `discount_snapshot.display.original`: the price before any discount. |
| `package_discount` | `display.package_discount`. `0` when a coupon replaced the package discount. |
| `coupon_discount` | `display.coupon_discount`, or `0` when the key is missing (orders created before coupons, or without one). |
| `payment_discount` | `display.payment_discount`. |

- Every amount is `{amount, currency}`, with `currency` from the snapshot's `currency` (JOD for CliQ). `original − package_discount − coupon_discount − payment_discount` equals `price`, because both come from the same checkout result; the app shows the values and never computes them.
- The app shows a line only when its amount is above 0, with the coupon line labelled with `coupon_code`.

**`package`** comes from `orders.package_snapshot`, which is saved at checkout and doesn't change afterwards. If the snapshot is missing, the server falls back to the related `esim_packages` row.
- `days` is `period_num` for eSIM Access unlimited orders (`data_type = 2`), and the snapshot's `duration` for every other order, including Roamify unlimited.
- `destination` is found from the snapshot's `country` and `location_code`.

**`cliq`** is present for CliQ orders and `null` for others:

| Field | Source |
|---|---|
| `payment_ref` | **Not for display** (2026-12-27). `orders.payment_ref`, 6 digits: the admin's own reference for the order. It stays in the response for compatibility only. Don't show it to the customer or ask them to write it in the transfer note: it confused customers, and the website no longer shows it. The website's own `POST /customer/checkout/cliq` and `GET /customer/orders/{id}` keep the field under the same rule. |
| `alias` | `Setting::getValue('contact.cliq_number')` (`CliqCheckoutService::alias()`). This is where the customer sends the money. |
| `amount` | The same as `price`, so `null` when `price` is `null`. |
| `status` | `customer_status`: `pending`, `approved` or `rejected`. |

**CliQ orders have no expiry.** A CliQ order stays `pending` until an admin approves it or cancels it manually; there's no payment window, no countdown and no scheduled job (§6.3).

**`esim`** is `null` until `orders.status = success`. After that it looks like this:

```json
"esim": {
  "iccid": "8985200001234567890",
  "activated_at": "2026-12-12T07:15:00+00:00",
  "expires_at": "2026-12-19T07:15:00+00:00",
  "install": {
    "available": true,
    "lpa": "LPA:1$smdp.example.com$ABCD-1234",
    "ios_install_url": "https://esimsetup.apple.com/esim_qrcode_provisioning?carddata=LPA:1$…",
    "android_install_url": "https://…",
    "qr_image_url": "https://…/orders/1201/qr.png",
    "share_url": "https://jawroam.com/i/Xk3…"
  },
  "usage": {
    "used_bytes": 1288490188,
    "total_bytes": 5368709120,
    "remaining_bytes": 4080218932,
    "unlimited": false,
    "updated_at": "2026-12-13T09:00:00+00:00",
    "daily": null
  },
  "can_top_up": true
}
```

| Field | Source |
|---|---|
| `iccid` | `orders.iccid`. 🛰️ |
| `activated_at` | `orders.activated_at`. It's filled automatically by both providers (§8): the eSIM Access `ESIM_STATUS` webhook (`IN_USE`), and for Roamify the `esim.status` `ACTIVATED` webhook and the usage sync (`startedAt`). It's the activation (first use), not the installation, so an eSIM that's installed but not used yet still reads as `ready`. |
| `expires_at` | **`null` until the eSIM is activated.** After activation it's `Order::expiresAt()`: activation + the package's `duration`, extended by any top-ups and capped by `provider_expired_at`. The app shows "days left" from this value on 11.1.1c. ✅ **Decided:** the backend's pre-activation expiry (`created_at` + 6 months, `Order::UNACTIVATED_VALID_MONTHS`) isn't shown in the app for now. It still drives `status = expired` for an eSIM that was never activated. |
| `install.lpa` | `Order::lpaActivationCode()`, which reads `ac` or `activation_url`. For Roamify, `ac` holds the `lpaCode` (written by `Order::storeActivationCode()`). |
| `install.ios_install_url`, `install.android_install_url` | `Order::installUrls()`. For Roamify it returns the provider's own one-tap links (`activation_url` = `iosQuickInstall`, `android_quick_install`) when both are https; otherwise, and for eSIM Access, links are built from the LPA code (`EsimSetupUrl::all`). |
| `install.qr_image_url` | `Order::qr_code_url` (`getQrCodeUrlAttribute`). For Roamify this is the provider's `qrCodeUrl`. |
| `install.share_url` | `Order::installLink()`: the website's short install page `{FRONTEND_URL}/i/{token}`, or `null` when the order has no install page. The token is random and never contains the ICCID or LPA, so the app can share or open it safely. |
| `install.available` | `lpa !== null`. When it's `false`, the app shows "being prepared" and refreshes. Roamify can deliver late: if the instant order returns no profile yet, `RoamifyProvisionOrderJob` calls `/api/esim/apply` and polls until it's ready. |
| `usage` | **In the MVP** (11.1.1c usage bar). Both providers fill the same `orders` columns (§8): the eSIM Access and Roamify usage syncs every 3 hours, plus their usage webhooks. `null` until the first reading arrives (`data_usage_bytes = null`); the app then shows "usage not available yet". Fields:<br>• `used_bytes` = `data_usage_bytes`.<br>• `unlimited` = the package is unlimited (`is_unlimited` or `data_type = 2`, from the snapshot). ✅ **Decided 2026-12-17:** it doesn't depend on `total_data_bytes`. For an unlimited order the top-level fields always mean the **whole plan**, because a provider's `total_data_bytes` there may be the daily cap. The app then shows "used X" with no bar total.<br>• `total_bytes` = `total_data_bytes` for a data eSIM; always `null` for unlimited.<br>• `remaining_bytes` = `max(0, total − used)` for a data eSIM with a total; always `null` for unlimited.<br>• `updated_at` = `usage_last_update_time`, shown as "last updated".<br>• `daily` = today's use against the daily cap, `{used_bytes, cap_bytes, remaining_bytes, capped, after_cap}`, or `null`. ✅ **Decided 2026-12-17:** the key is in the contract, but the server sends **`daily: null` for every order for now**, because it isn't known yet whether a provider's counter resets every day (§8.3, question 4). When it's filled, it comes from the provider's own daily numbers, never worked out from the reading history: `capped` is true when `used_bytes ≥ cap_bytes`, and `after_cap` is `daily_cap.after_cap`. Data eSIMs always get `null`.<br>Bytes, not MB, so nothing is rounded on the server; the app formats them.<br>**How the app shows an unlimited eSIM:** while `daily` is `null`, "X used in total" with no bar, plus the package's `daily_cap` as text, for example "1 GB a day at full speed, then 512 Kbps" (the same wording as the package card). When `daily` is set later: a bar "used today X of 1 GB", "X used in total" below it, and when `capped` is true, that the speed is `after_cap` until the cap renews. |
| `can_top_up` | The same eSIM can be topped up, with no new install (`TopUpEligibility::forDisplay()`). Only for an `orders.status = success` order with an ICCID that hasn't expired. **Roamify:** `orders.with_top_up` is `true` (`null`, never stored, reads as `false`). **Daily-limit plans** (`data_type` 2 or 3): always `false`, as on the website. **eSIM Access:** the live answer the `data_low` push cached for this eSIM (6 hours; §6.6), else the package's `support_topup_type` (§2.3: anything but `1`), else `false`. Reading `GET /esims` or `GET /esims/{id}` never calls a provider. ✅ **v1:** there's no top-up in the app. When it's `true`, the app can offer "top up on WhatsApp" with `support.whatsapp_url` from `/app-config` (§3.1, the admin setting `contact.whatsapp_number`, the same number the website uses); the top-up itself is done by the team from the agent portal. |

### 2.5 `Device` (a phone in the supported-devices list)

✅ **Added 2026-12-20.** Used by `GET /devices` (§3.6) and `GET /devices/check` (§3.7).

```json
{
  "id": "samsung-galaxy-s23",
  "brand": { "id": "samsung", "name": "سامسونج" },
  "name": "Galaxy S23",
  "search_terms": ["Galaxy S23", "جالاكسي S23", "Samsung", "سامسونج"],
  "esim": "supported",
  "popular": true,
  "note": null
}
```

| Field | Source |
|---|---|
| `id` | The device id in the supported-devices JSON (`SupportedDeviceRepository`, `storage/data/supported-devices.json`), for example `samsung-galaxy-s23`. A string, not a database id: this data has no table. |
| `brand.id`, `brand.name` | The brand's `id` and its name in the request language (`name_ar`, or `name` when that's empty, for `ar`; `name` for `en`). These brand ids are **not** the `device_brands` slugs of `GET /tutorials` (§3.5), even where they look the same. |
| `name` | The Latin model name (`model`) in **both** languages, as the design shows it ("iPhone 16 Pro Max" in the Arabic screen too). ✅ **Decided 2026-12-20.** |
| `search_terms` | For the app's search on the phone: `model`, `model_ar`, the brand's `name` and `name_ar`, without empty or repeated values. The same in both languages. Searching should normalize the query and the terms the same way as the website's search (`App\Support\ArabicText::normalize`): lower-case; أ إ آ ٱ → ا; ى ی ئ → ي; ؤ → و; ة → ه; ک → ك; Arabic-Indic digits → 0–9; drop diacritics and tatweel; collapse spaces. Then "ايفون" finds "آيفون". |
| `esim` | `unsupported` when `esim_supported` is false; `varies` when it's true and `regional_variations` is true (support depends on where the phone was sold); else `supported`. |
| `popular` | The admin's "popular" flag. The app shows popular devices first. |
| `note` | The device's caveat in the request language (`note_ar` / `note`, the other one when empty), or `null`. For example the China note on iPhones. |

---

## 3. Config and catalogue

**Catalogue freshness.** The destinations and packages of §3.2–3.4 and the package check of §6.1 / §6.2 come from one built catalogue that the server keeps for **60 seconds** (`CatalogCache`). It's dropped at once when a package, a stored price, a location, a discount, a currency rate, a pricing rule or the main-store setting is written, so admin changes show immediately; a discount that starts or ends by its dates shows within the minute. What a customer is charged is never read from it: checkout always prices the package again.

### 3.1 `GET /app-config` 🔓

Splash (00) loads this. It never returns 426, so an outdated app can still find out that it has to update.

```json
"data": {
  "min_app_version": { "ios": "1.0.0", "android": "1.0.0" },
  "latest_app_version": { "ios": "1.0.0", "android": "1.0.0" },
  "store_urls": { "ios": "https://apps.apple.com/…", "android": "https://play.google.com/…" },
  "features": { "card_payment": false, "saved_cards": false, "push_notifications": false, "notifications_inbox": false },
  "links": {
    "devices_url": "https://jawroam.com/ar/devices?embed=1"
  },
  "legal": {
    "terms_url": "https://jawroam.com/ar/terms?embed=1",
    "privacy_url": "https://jawroam.com/ar/privacy?embed=1",
    "terms_version": "1.0",
    "privacy_version": "1.0"
  },
  "support": {
    "whatsapp_number": "+962790000000",
    "whatsapp_url": "https://wa.me/962790000000",
    "email": "support@jawroam.com"
  }
}
```

| Field | Source |
|---|---|
| `min_app_version`, `latest_app_version`, `store_urls` | New keys in `config/mobile.php`, read from env. Versions default to `1.0.0`. A store URL that isn't set is `null`, and the app then hides its store button. |
| `features.card_payment` | `config('mobile.features.card_payment')`, default `false`. **Always `false` in the MVP.** |
| `features.saved_cards` | `config('mobile.features.saved_cards')`, default `false`. **Always `false` in the MVP.** |
| `features.push_notifications` | `config('mobile.features.push_notifications')`, env `MOBILE_FEATURE_PUSH_NOTIFICATIONS`, default `false`. While it's `false`, the app doesn't ask for notification permission and doesn't call §5.5, and the server sends no pushes (§6.6). |
| `features.notifications_inbox` | `config('mobile.features.notifications_inbox')`, env `MOBILE_FEATURE_NOTIFICATIONS_INBOX`, default `false`. ✅ **Decided (2026-12-22):** its own flag, independent of `push_notifications`: the inbox can be on while pushes are off. While it's `false`, the app hides the inbox (the bell on 01a and the Notifications row on 11) and the server writes no entries (§5.7). The endpoints §5.7–5.9 work either way. |
| `links.devices_url` | `https://jawroam.com/{lang}/devices?embed=1`, the website's device-compatibility page, in the request's language. The app opened it in a web view for Device check (09) before the native screen (§3.6, §3.7); it stays for older app builds. Always the live site, like the legal links below. |
| `legal.terms_url`, `legal.privacy_url` | `https://jawroam.com/{lang}/terms?embed=1` and `https://jawroam.com/{lang}/privacy?embed=1`, in the request's language. |
| *(all three links)* | Always the live site, never `FRONTEND_URL` or `APP_URL`. The language comes from `Accept-Language` (`ar` or `en`, else `ar`). The URLs are fixed in `config('mobile.site_urls')`, one per language, with no env override, so a staging or local backend still links to the real pages. The site only serves them with the language prefix. |
| *(`?embed=1`)* | The website's embed mode, for the app's web view. The page shows only its content, with its own styling and direction (RTL for `ar`). It has no header, menu, footer, floating WhatsApp button, bottom bar, banners, install prompt or popups. It loads no tracking scripts (GTM, and with it Meta Pixel and GA), and it is not indexed. A device page opened from the embedded list (`/{lang}/devices/{id}`) stays embedded. Other links inside the content (for example "View eSIM plans" or Contact) open the normal site. Without `?embed=1` the pages are unchanged. |
| `legal.terms_version`, `legal.privacy_version` | `config('legal.terms_version')` and `config('legal.privacy_version')`. |
| `support.whatsapp_number` | `Setting::getValue('contact.whatsapp_number')`, in E.164. |
| `support.whatsapp_url` | `https://wa.me/{digits}`. |
| `support.email` | `Setting::getValue('contact.support_email')`. |

The flags are real booleans. The app still treats a missing or invalid value as `false` (PLAN §0.1).

### 3.2 `GET /home` 🔓

Used by the Store tab (01 and 01a).

```json
"data": {
  "banners": [
    { "id": 3, "title": "…", "image_url": "https://…", "link": { "type": "country", "value": "turkey", "destination": { "slug": "turkey", "type": "country" } } },
    { "id": 4, "title": "…", "image_url": "https://…", "link": { "type": "package", "value": "318", "destination": { "slug": "turkey", "type": "country" } } }
  ],
  "popular": [ /* Destination, at most 10 */ ],
  "featured_regions": [ /* Destination, type region or global, at most 10 */ ],
  "tabs": {
    "countries": { "count": 190 },
    "regions":   { "count": 8 },
    "global":    { "count": 1 }
  }
}
```

| Field | Source |
|---|---|
| `banners` | Rows in `banners` with `position = 'home'` and `is_active`, inside their `start_date` / `end_date`, ordered by `sort_order`. `image_url` is `mobile_image`, or `desktop_image` when that's empty. `link.type` is `banners.link_type` (`none`, `url`, `country`, `region` or `package`), and `link.value` is `link_value`. `link.destination` is `{slug, type}` (the `Destination` fields) for `country`, `region` and `package` links, and `null` for `url` and `none`. |
| Package links | For `link_type = package`, `link_value` is an `esim_packages.id`. **The app opens that package's destination page** (02 for a country, 03 for a region or global) using `link.destination`, and preselects the package when it's in the list. The server fills `link.destination` from the package's location (the same rule as `Country::matchesPackage()`). A package banner whose package isn't purchasable (§2.3), or has no matching destination, is **left out** of `banners`. |
| `popular` | Enabled countries (`status = 'enabled'`) with `is_featured = true` and at least one purchasable package (§2.2), ordered by `countries.sort` ascending, then the localised name, then `id`. A `null` `sort` counts as `0`. At most 10 (`HomeController::POPULAR_LIMIT`). Regions and global are never in it. |
| `featured_regions` | The same rule for regions and global: enabled `REGION` rows with `is_featured = true` and at least one purchasable package, ordered by `sort` ascending, then the localised name, then `id` (a `null` `sort` counts as `0`). At most 10 (`HomeController::FEATURED_REGIONS_LIMIT`). Each entry's `type` is `region` or `global` (§2.2). ✅ **Added 2026-12-20**, additive: older app builds ignore the key. |
| `tabs.*.count` | The number of destinations of each type that have a purchasable package. A global row (§2.2) counts in `global` only, never in `regions`. It feeds the "Show all countries (+190)" link. |

### 3.3 `GET /destinations` 🔓

Used by All destinations (01.1) and the lists on the Store tab.

**Query:**

| Param | Rule |
|---|---|
| `type` | Required. `in:country,region,global`. |
| `search` | Optional, string, max 50. The query and every compared value go through `App\Support\ArabicText::normalize` (lower-case; أ إ آ ٱ → ا; ى ی ئ → ي; ؤ → و; ة → ه; ک → ك; Arabic-Indic digits → 0–9; no diacritics or tatweel; spaces collapsed). Matches anywhere in `name`, `name_ar` or a server-side alias (`config/destination_aliases.php`: UAE, دبي, KSA, USA, امريكا, UK, بريطانيا, …), or equals `code` (a code no longer matches on a part). A query that folds to nothing counts as no search. Aliases are never returned. ✅ **Changed 2026-12-22.** |

```json
"data": { "items": [ /* Destination */ ], "total": 190 }
```

This list isn't paginated, because the full list has fewer than 250 rows. Every `type` uses the same order: featured first (`is_featured = true`), then by `sort` ascending, then by the localised name, then by `id`. A `null` `sort` counts as `0`. With a `search`, results are ranked by their best match: equal to the whole value (or the code), then the value starts with the query, then a word starts with it (a word starting with ال also counts from right after it, so امارات finds الإمارات), then anywhere. Ties keep the order above. ✅ **Changed 2026-12-20:** `country` used to ignore `is_featured`, so a non-featured country with the default `sort` 0 came before a featured one with a higher `sort`. Only the order changed; the website's endpoints keep theirs.

### 3.4 `GET /destinations/{slug}` 🔓

Returns everything for the country page (02) and the region or global page (03) in one call.

`{slug}` is matched ignoring case against `countries.slug`, then against `countries.slug_ar`, the slug of Arabic website links (`/ar/esim/{slug_ar}`), so a deep link from an Arabic page opens the same destination. A `slug` match wins over another row's `slug_ar`. The response always carries the English `slug` (§2.2), which the app routes by. ✅ **Added 2026-12-23.**

```json
"data": {
  "destination": { /* Destination */ },
  "covered_countries": [
    { "code": "DE", "name": "ألمانيا", "flag_url": "https://…" }
  ],
  "packages": [ /* Package */ ],
  "covering_regions": [ /* Destination, type region or global */ ],
  "filter_by": "volume"
}
```

| Field | Rule |
|---|---|
| `covered_countries` | Regions and global only; empty for a country. It has one entry for each ISO code in `sub_locations` that is an **enabled** country (`countries.status`), with the name from `countries`, ordered by that name. A disabled or hidden country, or a code with no `countries` row, is left out. The region's packages don't change: they still match on the whole `sub_locations` set. It feeds the country sheet on 03. ✅ **Changed 2026-12-25:** disabled countries and codes without a row used to be listed. |
| `packages` | The purchasable offers for this destination (`Country::matchesPackage()`), ordered by `type`, then `days`, then `price`. The app splits them into the Data and Unlimited tabs and builds the filter chips as `filter_by` says. |
| `covering_regions` | Countries only; empty for regions. Lists the regions whose `sub_locations` include this country's code and that have a purchasable package. They're ordered like the region list (§3.3): featured first, then `sort`, then the localised name, then `id`. It feeds the "regional plans that cover this country" block on 02. |
| `filter_by` | How the app groups the package filter chips: `"volume"` (one chip per data amount, from `data_mb`) or `"days"` (one chip per duration, from `days`). It follows the supplier chosen on this destination's own `countries` row (`supplier`), so it changes when an admin switches the supplier: eSIM Access gives `"volume"`, Roamify gives `"days"`. A region follows its own row, not the rows of the countries it covers. The map is `config/mobile.php` `package_filter_by`; a supplier not listed there, or any other value, gives `"days"`. The provider itself stays hidden. ✅ **Added 2026-12-23.** |

**Errors:** 404 `destination_not_found`.

### 3.5 `GET /tutorials` 🔓

Used by the "Install steps" row on 11.1.1b and the guide tiles on Help (11.6). Comes from `tutorials` and `device_brands`.

**Query:**

| Param | Rule |
|---|---|
| `platform` | Optional. `in:ios,android`. Defaults to the `X-Platform` header. |
| `stage` | Optional. `in:pre_purchase,install,on_arrival,troubleshooting` (`TutorialStage`). Defaults to `install`. |
| `brand` | Optional. A device brand `slug` from `brands`: `string`, `max:100`, `regex:/^[a-z0-9-]+$/`. Android only: it is ignored on iOS. An unknown or inactive slug is the same as no brand (no error). |
| `phone_language` | Optional. `in:ar,en`. The language of the phone screens the user wants in the video and images. It only picks the guide variant; it never changes the text language. Without it, the variant follows `Accept-Language`. |

```json
"data": {
  "items": [
    {
      "id": 9,
      "slug": "install-samsung",
      "title": "تثبيت الشريحة على سامسونج",
      "platform": "android",
      "stage": "install",
      "brand": { "slug": "samsung", "name": "سامسونج" },
      "youtube_id": "abc123",
      "body": "markdown… ![](https://api.jawroam.com/storage/tutorials/2026/12/step1.png)"
    },
    {
      "id": 5,
      "slug": "install-android",
      "title": "تثبيت الشريحة على أندرويد",
      "platform": "android",
      "stage": "install",
      "brand": null,
      "youtube_id": null,
      "body": "markdown…"
    }
  ],
  "brands": [
    { "slug": "samsung", "name": "سامسونج" },
    { "slug": "xiaomi", "name": "شاومي" }
  ]
}
```

- Returns rows where `is_published = true`, `stage` is the requested stage, and `platform` is the requested platform or `all` (`TutorialPlatform`).
- **Order:** with no brand, the rows are ordered by `sort_order` (then `id`). With a brand, that brand's guides come first, then the general guides (Android without a brand, and `all`), each group by `sort_order`.
- **`brand`:** `{ slug, name }` for a brand guide, `null` for a general one. `name` follows `Accept-Language`.
- **`brands`:** the active brands (`is_active`) that have at least one published Android guide in the requested stage, ordered by the brand's `sort_order`, then `id`. It does not depend on `brand`. It feeds the brand picker. It is always `[]` on iOS.
- **Text:** `title` and `body` come from `title_ar` and `body_ar`, or from `title_en` and `body_en`, depending on `Accept-Language` only (the other language is used when that one is empty).
- **Phone language variant:** within rows of the same platform, stage and brand, if there are rows for both phone languages (`phone_language`), only the one matching `phone_language` is returned, or the one matching `Accept-Language` when the param is missing. Rows with `phone_language = null` are always kept. The choice is made separately for each brand and for the general guides.
- **Images in `body`:** every image URL is absolute. Relative URLs (for example `/storage/tutorials/…`) are put on `APP_URL` (`ASSET_URL` if set), and `//host/…` gets `APP_URL`'s scheme. This covers markdown images `![](…)`, HTML `<img src="…">`, and the `[label]: …` definitions used by reference-style images. Links and URLs that are already absolute are left as they are. The website's `/api/v1/tutorials` bodies are not changed.
- The response is cached (`TutorialCache`) per platform, stage, `Accept-Language`, resolved brand and `phone_language`. An unknown or inactive slug uses the no-brand cache entry. Admin edits to guides or brands clear the cache.

**Errors:** 422 `validation_failed` for an invalid `platform`, `stage`, `brand` or `phone_language`.

### 3.6 `GET /devices` 🔓

✅ **Added 2026-12-20.** Device check (09): the brand chips and the device list. It takes no parameters: the whole list comes in one response, and the app searches and filters it on the phone.

```json
"data": {
  "brands": [
    { "id": "apple", "name": "أبل", "devices_count": 37 },
    { "id": "samsung", "name": "سامسونج", "devices_count": 55 }
  ],
  "items": [ /* Device (§2.5) */ ],
  "total": 201,
  "data_version": "3f0c…"
}
```

- **What's listed:** enabled devices of enabled brands, the same set as the website's device pages.
- **Not paginated** (§1.5 doesn't apply). The list has about 200 rows (about 40 KB).
- **Order:** brands by their `sort_order`. Within a brand, `popular` devices first, then the order they have in the data. `brands` uses the same brand order and counts the brand's listed devices.
- **`data_version`:** a hash of the stored data. It changes with every admin edit or import. The app can use it to drop an old cached `check` result.
- **Caching:** the server caches the list per data version and language, so an admin edit shows at once. The response carries `ETag` (a hash of the body), `Cache-Control: public, max-age=3600` and `Vary: Accept-Language`. A request with `If-None-Match` set to the current `ETag` gets **304 Not Modified with no body**. The app should keep the last list on the phone, show it straight away, and revalidate it with `If-None-Match`.
- Model codes (`identifiers`, §3.7) are never returned.

### 3.7 `GET /devices/check` 🔓

✅ **Added 2026-12-20.** This phone's eSIM support, for the "your phone" card on 09 and the compat banners on 01, 02, 03 and 04a.

**Query:**

| Param | Rule |
|---|---|
| `platform` | Optional, `in:ios,android`. Defaults to `X-Platform`. |
| `model` | Optional, string, max 100. The phone's model code: `utsname.machine` on iOS (for example `iPhone15,2`), `Build.MODEL` on Android (for example `SM-S918B`). Defaults to `X-Device-Model`. It's cleaned the same way as that header (§1.1); a value that doesn't pass is treated as no model. |
| `manufacturer` | Optional, string, max 100. Android's `Build.MANUFACTURER`. It's only recorded with an unknown code (below), never used to match. |

```json
"data": {
  "status": "supported",
  "matched_by": "identifier",
  "model": "SM-S918B",
  "device": { /* Device (§2.5) */ },
  "note": null
}
```

| Field | Rule |
|---|---|
| `status` | `supported`, `unsupported`, `varies` or `unknown`. The matched code's own `esim` override when it has one, else the device's `esim` (§2.5). `unknown` when nothing matched. |
| `matched_by` | `identifier`, or `null` when `unknown`. |
| `model` | The code that was checked, or `null` when there was none. |
| `device` | The matched `Device`, or `null`. |
| `note` | The caveat to show: the matched code's `note_key` text when it has one (for example "this is the China version of the phone, which doesn't support eSIM"), else the device's `note`, else `null`. |

**Matching:**
- **Model codes only, never names.** Each device in the data can carry `identifiers`: `{platform, value, esim, note_key}`. A `value` ending in `*` matches by prefix (`SM-S918*`). Codes compare without case and whitespace. An exact code wins over a prefix, and a longer prefix wins over a shorter one, so `SM-S9180` (a China model with `esim: unsupported`) can override `SM-S918*`. Each code belongs to one device. A name such as "Galaxy S23" is `unknown`: a wrong "yes" from a fuzzy name match is worse than "unknown".
- Only enabled devices of enabled brands match.
- iOS codes don't tell regional models apart (`iPhone15,2` is the same in every country). For iPhones, a match is `supported` with the device's China `note`.
- **Unknown codes are counted** in `device_check_misses` (§7), one row per platform, manufacturer and model, with a count, for a later admin report. Simulator codes (`arm64`, `x86_64`, `i386`, the Android emulator's `sdk_gphone*`) and requests with no model aren't counted. Recording never fails the request. The table is bounded: at most 500 new codes a UTC day (`config('mobile.device_check.new_misses_per_day')`; codes already in it are still counted), and rows not seen for 90 days are deleted daily.

**What the app shows:**
- `supported`: the green state.
- `varies`: the yellow state with `note` and the *#06# tip (an EID means the phone supports eSIM).
- `unsupported`: the red state with `note`. Checkout (04a) warns but **doesn't block**.
- `unknown`: a neutral state ("ما قدرنا نتأكد من جهازك"), not red. The "your phone" card shows the phone's name with no badge. Actions: search the list (§3.6) and the *#06# tip. **Unknown never blocks checkout.**
- The app runs the check in the background at launch and caches the result per `model` and `data_version` (§3.6), re-checking at most once a day.

**Errors:** 422 `validation_failed` for an invalid `platform`, or a `model` or `manufacturer` over 100 characters.

---

## 4. Auth

Users sign in with phone + password. OTP is used **only** to verify the phone at sign-up and for forgot password (PLAN §0, 9b).

**Phone input on every endpoint:** `phone` is required. Send it either in E.164 (`+962791234567`) or as local digits with `country_code` (for example `JO`; the default is `JO`). The server normalises it with `PhoneNumberService` and compares it with `users.phone`. A number that can't be parsed gives 422 `validation_failed` on `phone`.

### 4.1 `POST /auth/register`

Sign up (10.1), step 1. It **checks the form and writes nothing**: no user is created and no token is returned. The account is created only after the phone is verified (§4.3). This is how the website works (`CustomerAuthController::verifyOtp` → `createCustomer`), and it means no account exists with a phone its owner hasn't proved.

After a 200, the app keeps the form data **in memory**, opens the OTP sheet (10.1.1) and calls `POST /auth/otp/send` with `purpose: register`. It sends the same fields again with the code in §4.3.

**Body:**

| Field | Rules |
|---|---|
| `name` | Required, string, 2–100 characters. |
| `email` | **Optional** (since 2026-12-27; it was required before). Email, max 255, trimmed and lower-cased. Must not belong to another user. Left out, `null` or blank all mean no email, stored as `null`. |
| `phone` | Required, a valid mobile number. Must not belong to any user. |
| `country_code` | Optional, ISO 3166-1 alpha-2. Default `JO`. |
| `password` | Required, min 8, `confirmed`. |
| `password_confirmation` | Required. |
| `accept_terms` | Required, `accepted`. The design's single checkbox covers both Terms and Privacy. |

The phone and email checks are the website's own, shared through `CustomerRegistrationService::availability()`. A phone linked to an agent or used by a non-customer account also gives `phone_taken`.

**Without an email** everything else works the same: the customer signs in and resets the password by phone, orders are placed with `customer_email = null`, no order email is sent, and the eSIM is delivered in the app (§6.5) and on WhatsApp as usual.

**200:**

```json
"data": {
  "phone": "+962791234567",
  "whatsapp_available": true
}
```

- `phone` is the normalised E.164 number. The app uses it in the OTP sheet's phone chip and sends it back unchanged.
- `whatsapp_available` is `OtpService::whatsappAvailableFor($phone)`. When it's `false`, the OTP sheet offers SMS only.

**Errors:** 409 `phone_taken`, 409 `email_taken`, 422 `validation_failed`, 429 `too_many_requests` (`mobile-register`).

### 4.2 `POST /auth/otp/send`

Sends or resends a code. It's used by the OTP sheet (10.1.1), the resend link on 10.1.2, and Forgot password (10.2). It wraps `OtpService`, which applies these rules:
- A code is valid for 5 minutes.
- There's a 60-second cooldown between sends.
- After 4 sends in a cycle, the phone is blocked for 1 hour.
- A code allows 5 wrong attempts.

**Body:**

| Field | Rules |
|---|---|
| `phone`, `country_code` | As described above. |
| `purpose` | Required. `in:register,reset`. |
| `channel` | Required. `in:sms,whatsapp`. If WhatsApp isn't available for the number, `OtpService` sends by SMS instead, and the response gives the channel that was actually used. |

**Rules for each purpose:**
- `register`: the phone must **not** belong to any user. If it does, the server returns 409 `phone_taken` (someone registered it after §4.1 was called).
- `reset`: the phone must belong to an active customer with no linked agent. **No code is sent otherwise:**
  - **No account has this phone:** 404 `account_not_found` (✅ **Decided 2026-12-27**; it used to be a silent 200). After too many of these answers (§1.8) it's the silent 200 again.
  - **An account has it but can't reset here** (suspended, staff, or linked to an agent): still **200** with the same body as a real send, so the endpoint doesn't reveal the account's kind or status.
  - ✅ **Accepted (2026-12-16):** a second `reset` send within 60 seconds still tells a silent 200 (such an account, or an unknown phone over the limit of §1.8) from a real send: it gets 200 again, a normal account gets `otp_cooldown`. This is accepted because registration already reveals a registered phone through `phone_taken`.

**200:**

```json
"data": {
  "phone": "+962791234567",
  "channel": "whatsapp",
  "expires_in": 300,
  "resend_cooldown": 60,
  "sends_remaining": 3,
  "blocked_until": null
}
```

| Field | Meaning |
|---|---|
| `channel` | The channel `OtpService` chose. If a WhatsApp send fails later, the job falls back to SMS (`markSmsFallback`). |
| `expires_in` | Seconds until the code expires (300). |
| `resend_cooldown` | Seconds until the next send is allowed. The resend countdown on 10.1.2 uses this value; the app never hard-codes it. |
| `sends_remaining` | Sends left in this cycle before the 1-hour block (`4 − phone_otps.sends_count`). |
| `blocked_until` | Always `null` on success. It's included so the shape matches the error response. |

**Errors.** Each of the two 429 errors carries `data` with the same timing keys:

| HTTP | `error_code` | `data` |
|---|---|---|
| 429 | `otp_cooldown` | `{ "resend_cooldown": 42, "blocked_until": null }`. The seconds left, from `OtpService`'s `retry_after`. |
| 429 | `otp_blocked` | `{ "resend_cooldown": null, "blocked_until": "2026-12-11T10:30:00+00:00" }`. From `phone_otps.blocked_until`. Drives the 10.1.1b banner ("try again in N min"). |
| 409 | `phone_taken` | None. Register only. |
| 404 | `account_not_found` | None. Reset only: no account has this phone. Nothing was sent. Over the limits of §1.8 it's the 200 above instead. |
| 429 | `too_many_requests` | `{ "retry_after": 50400 }`. One of the daily caps of §1.8 (too many different phone numbers from this device or this IP, or the global cap). Nothing was sent. |
| 503 | `otp_send_failed` | None. **Reserved: not returned today, because sends are queued** (`OtpService` never reports a provider failure to the caller). It stays in the contract, and the app handles it: the provider failed, and the app may retry. |

**How `phone_otps` handles the two purposes:**
- `phone_otps` has one row per phone (`firstOrNew(['phone' => …])`).
- The endpoint always calls `OtpService::sendInitial()`, never `resend()`. `sendInitial()` reuses the row, keeps the cooldown and block counters, and clears `verified_at`. `resend()` would fail with `otp_not_found` once a code has been verified.
- The purpose is checked against `users` and isn't stored in `phone_otps`. A phone can't need both purposes at the same time: it's either not registered (register) or registered (reset).

### 4.3 `POST /auth/otp/verify`

Verify OTP (10.1.2). Both purposes use it. For `register` it's also sign-up step 2: **this is where the account is created.**

**Body:**

| Field | Rules |
|---|---|
| `phone`, `country_code` | As described above. |
| `purpose` | Required. `in:register,reset`. |
| `code` | Required, exactly 6 digits. |
| `device_name` | Optional, max 100. Stored with the token. |
| `name`, `email`, `password`, `password_confirmation`, `accept_terms` | For `purpose = register`, with the same rules as §4.1: all **required** except `email`, which is optional. Ignored for `reset`. The app sends the values it kept from 10.1. |

**What happens for `purpose = register`, in order:**
1. The registration fields are validated (422 `validation_failed`).
2. The code is checked with `OtpService::verify()`. A wrong code is `otp_invalid` whether or not the email is registered, so without the code this endpoint says nothing about an email (changed 2026-12-24; the email used to be checked first).
3. The email, if one was sent, is checked (409 `email_taken`). The code stays usable: the app goes back to the email field, and the customer sends the same code again with another email. A right code takes no attempt.
4. The user is created through `CustomerRegistrationService::create()`, the same service the website uses:
   - From the request: `name`, `email`, `password` (hashed by the model cast), `phone`, `phone_normalized` and `country_code`.
   - `signup_country` (same as `country_code`), `signup_source = 'mobile'`, `role = 'customer'`, `status = 'active'`.
   - `locale`, from `Accept-Language`.
   - `terms_version` and `terms_accepted_at`, and `privacy_version` and `privacy_accepted_at` (`LegalConsent`; the versions come from `config/legal.php`).
   - `phone_verified_at = now()` and `phone_verification_method` (the channel that `OtpService::verify()` returns).
   - Agent orders already placed for this phone are linked to the new account. This is the website's existing step (`CustomerOrderLinker::linkExistingOrders()`), kept because it's part of the shared service. It links only orders with `buyer_type = agent` and no `customer_user_id`, matched on `phone_normalized`. There are no guest orders to link: B2C orders always belong to a signed-in customer.
   - The `phone_otps` row is deleted.
   - If the phone was registered in the meantime, the unique index stops the insert, and the server returns 409 `phone_taken`.
5. The user is signed in: a token is created and the device is recorded with `UserDeviceRecorder`.

**201 for `purpose = register`:**

```json
"data": { "token": "12|…", "user": { /* User, phone_verified: true */ } }
```

**200 for `purpose = reset`:** returns a one-time reset token, valid for 15 minutes. Its hash is stored in `phone_otps.reset_token_hash`, a column that already exists on the base branch:

```json
"data": { "reset_token": "…", "expires_in": 900 }
```

**Errors:**

| HTTP | `error_code` | `data` |
|---|---|---|
| 422 | `otp_invalid` | `{ "attempts_remaining": 3 }` |
| 422 | `otp_expired` | None. The app offers to resend. |
| 429 | `otp_max_attempts` | None. The app must request a new code. |
| 404 | `otp_not_found` | None. There's no pending code for this phone. |
| 409 | `email_taken` | None. Register only. The app goes back to 10.1 with the error on the email field. |
| 409 | `phone_taken` | None. Register only. The app goes back to 10.1 with the error on the phone field. |
| 422 | `validation_failed` | None. `errors` lists the fields, as usual. |

### 4.4 `POST /auth/login`

Login (10).

**Body:**

| Field | Rules |
|---|---|
| `phone`, `country_code` | As described above. |
| `password` | Required, string. |
| `device_name` | Optional, max 100. |

**200:**

```json
"data": { "token": "…", "user": { /* User */ } }
```

The password check is the website's own, shared through `CustomerLoginService`. **Phone verification isn't checked at login**, the same as on the website. Every account the app creates is verified (§4.3); older unverified website accounts can sign in here as they can on the website, and a password reset marks their phone as verified.

On success the server also does two things:
- If `users.locale` is empty, it sets it from `Accept-Language`.
- It records the device with `UserDeviceRecorder` (`event = 'login'`).

Login doesn't touch `users.api_token`, so the user stays signed in on the website.

**Errors:**

| HTTP | `error_code` | `data` / notes |
|---|---|---|
| 404 | `account_not_found` | None. No account has this phone (✅ **Decided 2026-12-27**; it used to be `invalid_credentials`). A deleted account (§5.4) counts as none. Over the limits of §1.8 it's `invalid_credentials` instead. The website's login is unchanged. |
| 401 | `invalid_credentials` | Wrong password, a phone linked to an agent or a staff account, or an unknown phone over the limits of §1.8. All return the same code, so the response doesn't reveal which one it is. |
| 403 | `account_suspended` | |
| 429 | `too_many_attempts` | `{ "retry_after": 900 }`. Two locks, both counting failed attempts only (`invalid_credentials` and `account_not_found`; `account_suspended` doesn't count), each for 15 minutes: **5 failures for the same phone and IP**, and **10 failures for the same phone from any IPs**, so guessing one account's password from many IPs is capped too. Every spelling of a phone counts as the same phone. While either is locked, login is refused even with the right password; `retry_after` is the later of the two. A successful login clears both counts. This uses Laravel's `RateLimiter`, so no new column is needed. |

### 4.5 `POST /auth/reset-password`

New password (10.3). Signs the user in.

**Body:**

| Field | Rules |
|---|---|
| `phone`, `country_code` | As described above. |
| `reset_token` | Required, string. |
| `password` | Required, min 8, `confirmed`. |
| `password_confirmation` | Required. |
| `device_name` | Optional. |

The server does the following, in order:
1. Checks `reset_token` against `phone_otps.reset_token_hash`, including its 15-minute lifetime.
2. Clears the reset token so it can't be used again.
3. Updates `users.password`, and sets `phone_verified_at` if it was empty (the code proved the phone), as the website does.
4. **Deletes all of the user's mobile tokens** and clears `users.api_token`, so website sessions end too.
5. Creates a new token.

Steps 1–4 are the website's own reset, shared through `CustomerPasswordResetService`.

**200:** `{ "token": "…", "user": { /* User */ } }`

**Errors:** 422 `invalid_reset_token` (wrong, already used or expired), 422 `validation_failed`.

### 4.6 `POST /auth/logout` 🔒

Deletes the current token only. **200** with `data: {}`.

### 4.7 `GET /auth/me` 🔒

Used by Splash (when a token is stored) and Profile (11). Checkout (04) doesn't call it: its read-only phone comes from `contact` in §6.1.

```json
"data": {
  "user": { /* User */ },
  "esims": { "total": 3, "awaiting_payment": 1 },
  "notifications": { "unread_count": 2 }
}
```

- `esims.total` counts the user's orders, the same orders that `GET /esims` returns.
- `esims.awaiting_payment` counts those with `status = awaiting_payment`.
- Both counts are used for badges and empty states.
- `notifications.unread_count` counts the user's unread inbox entries (§5.7), for the bell and the menu badge. It's there whatever `features.notifications_inbox` says (0 when there are none).

Sanctum updates the token's `last_used_at` on its own.

---

## 5. Account

### 5.1 `PATCH /profile` 🔒

Edit account (11.2). The phone can't be changed here.

**Body:**

| Field | Rules |
|---|---|
| `name` | Optional, string, 2–100 characters. |
| `email` | Optional, email, max 255. Must not belong to any other user: the same check as sign-up (§4.1, `CustomerRegistrationService::availability()`). Left out, it stays as it is. `null` or blank **removes** it (since 2026-12-27; it was a 422 before). |
| `current_password` | **Required when `email` changes**, which includes adding and removing it; ignored otherwise (a blank email for a customer who has none is no change). |

**200:** `{ "user": { /* User */ } }`

**Errors:** 403 `wrong_password`, 409 `email_taken`, 429 `too_many_attempts` (5 wrong passwords lock it for 15 minutes; the same limit is shared with 5.2 and 5.4), 422 `validation_failed`.

### 5.2 `PUT /profile/password` 🔒

Change password (11.4).

**Body:** `current_password` (required), `password` (required, min 8, `confirmed`) and `password_confirmation`.

The server updates `users.password`, deletes **every other** mobile token and clears `users.api_token`, so website sessions end too. The current token stays valid.

**200:** `data: {}`

**Errors:** 403 `wrong_password`, 422 `password_unchanged` (the new password is the same as the current one), 429 `too_many_attempts`, 422 `validation_failed`.

### 5.3 `PATCH /settings` 🔒

Language sheet (11.3). The app switches language immediately and then saves the choice here. If the call fails, the app keeps the new language.

**Body:** `locale` (required, `in:ar,en`), saved to `users.locale`.

**200:** `{ "user": { /* User */ } }`

### 5.4 `POST /account/delete` 🔒

Delete account (11). It's a `POST` rather than a `DELETE`, because some HTTP clients drop the body of a `DELETE` request.

**Body:** `current_password` (required).

**What it does** 🗄️ (needs `users.deleted_at`, §7):
1. Deletes all of the user's mobile tokens, push tokens (§5.5) and inbox entries (§5.7), and clears `users.api_token`, so website sessions end too. It also deletes the user's rows in `push_deliveries` (the push send log) and `user_devices` (the device history: device type, brand, model, OS and browser of each login and install).
2. Anonymises the user row:
   - `name = 'Deleted user'`
   - `email`, `phone` and `phone_normalized` set to `null`
   - `password` set to a random hash
   - `deleted_at = now()`

   After this, the same phone and email can register again.
3. Deletes the user's `phone_otps` row, so no code or reset token outlives the account.
4. Keeps the user's `orders`, which are financial records. `customer_email` and `customer_phone` on those orders stay as they were.

**What stays after a deletion** (for the privacy text):
- The anonymised `users` row: id, `Deleted user`, the dates, country, signup source, the terms and privacy versions accepted, and `deleted_at`. No name, phone, email or usable password.
- The user's `orders` with the phone and email they were placed with, and what hangs on them: top-ups, payments, coupon uses (`coupon_redemptions`), order audit logs, usage readings and the SMS / WhatsApp message log of each order.
- If an admin had switched CliQ off for the account, the phone's digits in `cliq_disabled_phones` (§7 M7), so the switch isn't undone by registering again.
- Nothing else that names the customer: no tokens, push tokens, inbox entries, push log, device history or OTP row.

**Registering the same phone again** gives a new account with none of the old orders. Three things follow the phone, not the account (2026-12-24): the daily CliQ order limit (§6.3), a coupon's uses per customer (§6.1) and CliQ switched off by an admin.

✅ **Decided:** deletion is refused while the user has any order whose app status is `awaiting_payment` or `processing` (§2.4, checked with `MobileOrderStatus::scopeTo()`), so a CliQ transfer or a paid eSIM that isn't delivered yet isn't lost. The server returns **409 `account_has_open_orders`** with:
- `message` (ar): "ما بتقدر تحذف حسابك وعندك طلب لسا ما خلص دفعه أو تجهيزه. استنى لحد ما يخلص أو يتلغى، أو تواصل معنا على واتساب."
- `message` (en): "You can’t delete your account while an order is awaiting payment or being prepared. Wait until it’s done or cancelled, or contact us on WhatsApp."
- `data`: `{ "open_orders": [ { "id": 1201, "order_number": "JW-20261211-0042", "status": "awaiting_payment" } ] }`, so the app can link to each order.

The check runs after the password check, so a wrong password still gives `wrong_password` first.

**200:** `data: {}`

**Errors:** 403 `wrong_password`, 409 `account_has_open_orders`, 429 `too_many_attempts`.

### 5.5 `POST /push-tokens` 🔒

Registers this device for push notifications (§6.6), or updates its registration. The app calls it only while `features.push_notifications` is `true` and the user has allowed notifications: after login, sign-up and session restore, and again when FCM gives a new token, when the user changes the app language, and after an app update.

**Body:**

| Field | Rules |
|---|---|
| `token` | Required, string, max 4096. The FCM registration token. |
| `platform` | Required, `in:ios,android`. |
| `locale` | Required, `in:ar,en`. The app's current language; pushes to this device use it. |
| `app_version` | Required, semver, max 20. |

**What it does** 🗄️ (`push_tokens`, §7 M4):
- It's an upsert, safe to repeat. One push token is kept **per mobile token** (§1.6), so each signed-in device has at most one.
- If the same FCM token is held by another mobile token, of this user or another one (the phone was signed in to another account), that row is deleted first, so one phone never gets another account's pushes.
- The row is deleted with its mobile token: on logout, password change or reset, account deletion and token pruning (§1.6).
- It works whatever the value of `features.push_notifications`; only sending depends on it.

**200:** `data: {}`

**Errors:** 422 `validation_failed`.

### 5.6 `DELETE /push-tokens` 🔒

Removes this device's push token. No body. The app calls it before `POST /auth/logout`, and when the user turns notifications off in the phone's settings. Logout removes it anyway, so a failed call needs no retry.

**200:** `data: {}`, also when there was nothing to remove.

### 5.7 `GET /notifications` 🔒

Notifications inbox (11.7), v1. The user's entries, **newest first**, paginated (§1.5).

**What's in it:** one entry for every push event of §6.6 (`esim_ready`, `payment_reminder`, `order_rejected`, `order_cancelled`, `order_failed`, `data_low`, `topup_ready`), with the same rules: only orders `GET /esims` lists, never for a suspended or deleted user, once per event per order (`data_low`: per top-up cycle; `topup_ready`: per top-up), the same delays and conditions. An entry is written **whether or not a push was sent**: without a push token, with notifications off on the phone, or with `features.push_notifications` off. Entries are written only while `features.notifications_inbox` is `true` (§3.1); one written stays, even if the event stops holding later. **No marketing entries.** Entries are kept for **90 days**, read or not, and deleted with the account (§5.4).

**Query:** `page`, `per_page` (§1.5, capped at 50), `unread` (optional boolean: `1` / `true` lists only unread entries, for the Unread tab).

**200:**

```json
"data": {
  "items": [
    {
      "id": "6f1c9a0e-8b5d-5c1e-9a43-2d7f0b1e4c55",
      "event": "esim_ready",
      "title": "شريحتك جاهزة",
      "body": "شريحة تركيا جاهزة للتثبيت. افتح التطبيق وثبّتها قبل ما تسافر.",
      "order_id": 1201,
      "read_at": null,
      "created_at": "2026-12-21T12:00:00+00:00"
    }
  ],
  "pagination": { "page": 1, "per_page": 20, "total": 1, "has_more": false },
  "unread_count": 1
}
```

| Field | Source |
|---|---|
| `id` | The `notifications.id` UUID (a string), for §5.8. |
| `event` | One of the §6.6 events. **The app doesn't need to know it:** it may use it for an icon, with a generic icon for any other value. |
| `title`, `body` | **Always non-empty strings**, rendered on every request in the request language (`Accept-Language`) with the push texts of §6.6, so a language change shows at once. The server stores the event and its values, not the text. An event the server has no text for (added later) gets a generic title and body ("عندك إشعار جديد" / "You have a new notification"), so the app can always show an item. |
| `order_id` | The order (and eSIM) the entry is about, for `GET /esims/{id}` and Order details (11.1.1), like a tapped push. `null` for a future entry that isn't about an order. |
| `read_at` | When the user read it (§5.8, §5.9), `null` while unread. |
| `created_at` | When the event happened (was planned). |
| `unread_count` | All the user's unread entries, not only this page; the same as `/auth/me` `notifications.unread_count`. |

`:destination` is the destination name at the time of the event, in the request language; `:remaining`, `:volume` and `:days` are formatted as in §6.6. `data_low` uses the rechargeable, not rechargeable or neutral text, as the push did; when no push was sent and the server can't tell without asking the provider, the neutral one.

**Errors:** 422 `validation_failed`.

### 5.8 `POST /notifications/{id}/read` 🔒

Marks one entry read, when the user opens it. Safe to repeat: an entry already read keeps its first `read_at`.

**200:** `{ "notification": { /* item as in §5.7 */ }, "unread_count": 0 }`

**Errors:** 404 `notification_not_found` (an unknown or malformed id, or another user's entry: the same answer, so ids can't be probed).
- `message` (ar): "ما لقينا هالإشعار."
- `message` (en): "We couldn’t find this notification."

### 5.9 `POST /notifications/read-all` 🔒

"Mark all read" on 11.7: marks every unread entry of the user read. No body. Safe to repeat.

**200:** `{ "unread_count": 0 }`

---

## 6. Checkout and eSIMs

### 6.1 `GET /checkout/options` 🔒

Checkout (04). Returns the price breakdown for each payment method, with an optional promo code.

**Query:**

| Param | Rules |
|---|---|
| `package_id` | Required, integer. |
| `days` | Optional, integer, `in:3,7,14,30`. **The app always sends the offer's `days`.** The server uses it only for an eSIM Access unlimited package (`data_type = 2`), where it's required, and ignores it for every other package, including Roamify unlimited. |
| `coupon_code` | Optional, string, max 50. Trimmed and upper-cased (`Coupon::normalizeCode()`); an empty value means no code. |

```json
"data": {
  "package": { /* Package, for this package_id + days */ },
  "destination": {
    "slug": "turkey",
    "type": "country",
    "name": "تركيا",
    "name_alt": "Turkey",
    "flag_url": "https://…/flags/tr.svg"
  },
  "methods": [
    {
      "method": "cliq",
      "available": true,
      "unavailable_reason": null,
      "open_order": null,
      "original": { "amount": 10.0, "currency": "JOD" },
      "package_discount": { "amount": 0.0, "currency": "JOD" },
      "coupon_discount": { "amount": 1.0, "currency": "JOD" },
      "payment_discount": { "amount": 0.45, "currency": "JOD" },
      "payment_discount_percent": 5,
      "total": { "amount": 8.55, "currency": "JOD" },
      "coupon": { "applied": true, "reason": null, "percentage": 10, "reduced_by_floor": false }
    }
  ],
  "coupon": { "code": "SUMMER10" },
  "contact": { "phone": "+962791234567" }
}
```

| Field | Rule |
|---|---|
| `destination` | The package's destination, for the order summary's name and flag on 04: `{slug, type, name, name_alt, flag_url}`, with the same values as the `Destination` fields of §2.2 (`name` in the request's language, `flag_url` `null` for regions). It's the package's `countries` row, the one whose page (02 or 03) lists the offer. Always present. |
| `methods` | **MVP: only `cliq`.** Post-MVP, `card` will be added behind `features.card_payment`. While the flag is `false`, `card` is left out of the list entirely rather than listed as unavailable. |
| `available` / `unavailable_reason` | `CliqCheckoutService::unavailableReason($user, $package)`. The possible reasons are `cliq_unavailable`, `cliq_jordan_only`, `package_not_supported`, `cliq_disabled` and `cliq_daily_limit`. Jordan packages can be paid by CliQ like any other (2026-12-25), so `cliq_jordan_package` is no longer returned. **The app always shows the CliQ card, disabled, with a message for the reason**, and disables "Pay now". No reason hides the card. |
| `open_order` | `null` unless `unavailable_reason` is `cliq_daily_limit` (2026-12-24). Then it's `{ "order_id": 1201, "status": "awaiting_payment" }`: the customer's most recent CliQ order of today that is still open, with the same rules and the same values as the `data` of `POST /orders`' 429 (§6.2). Both keys are `null` when there's nothing to open. With an `order_id`, the app offers to open that order (`GET /esims/{id}`, §6.5) next to the disabled CliQ card, so the customer can get back to the payment details. |
| `original` | The price before any discount: `PackagePriceService::b2c()` in JOD, `× days` for eSIM Access unlimited. |
| `package_discount` | The package's own discount. `0` when there's none, or when a coupon replaced it. |
| `coupon_discount` | What the coupon takes off, after the minimum-price floor. `0` when no code was sent or the coupon wasn't applied. |
| `payment_discount`, `payment_discount_percent` | The CliQ payment-method discount, or `0` and `0` when there isn't one. |
| `total` | What the customer will transfer. It equals the `display_price` that `POST /orders` will store for the same `package_id`, `days` and `coupon_code`. |
| `coupon` (per method) | `null` when no `coupon_code` was sent. Otherwise `{applied, reason, percentage, reduced_by_floor}` for this method. `reason` is `null` when applied, else one of the coupon reasons below. `reduced_by_floor` is `true` when the minimum price cut the coupon's saving. |
| `coupon` (top level) | `{code}`, the normalised code, or `null` when none was sent. |
| `contact` | The WhatsApp number shown read-only on 04 (`users.phone`). The email isn't returned or shown. |

**Prices come from one shared service.** The breakdown is built by the same code the website's quote uses (`CheckoutQuoteService`, extracted from `Customer\CheckoutController@quote`, BACKEND_TASKS B-7.1): `PackagePriceService::b2c()`, then `CouponService::validate()` when a code is sent, then `DiscountService::forQuote($agent, $package, $quote, $days, 'cliq', $coupon)`. The money fields come from its `display` block. A coupon **replaces** the package discount only when it saves strictly more; it never stacks with it.

**Coupon reasons.** An unusable or non-winning code **doesn't fail this request**: it returns 200 with `coupon.applied = false` and a `reason`, so the app can show the message under the promo field and the price without the coupon.

| `reason` | Meaning | Comes from |
|---|---|---|
| `coupon_invalid` | Unknown, switched off, not started yet, or for another store. | `CouponService::validate()` |
| `coupon_expired` | Past its end date. | same |
| `coupon_used_up` | Every use is taken. | same |
| `coupon_customer_limit` | This customer already used it the allowed number of times. Uses count by account and by the phone number of the order, so they survive deleting the account and registering the same number again. | same |
| `coupon_not_for_package` | Doesn't cover this package or destination. | same |
| `coupon_not_for_payment_method` | Not valid for CliQ. | same |
| `coupon_package_offer_better` | Valid, but the package's own discount saves more, so that's used. | `DiscountService::forQuote()` |
| `coupon_no_saving` | Valid, but it saves nothing at this price. | same |
| `coupon_below_minimum_price` | Valid, but the minimum price leaves nothing of it. | same |

**Errors:** 404 `package_not_found` (the package is unknown, inactive, daily, has no price, needs a travel date, or isn't from its location's chosen provider), 422 `days_required` (an eSIM Access unlimited package without a valid `days`), 422 `validation_failed`.

### 6.2 `POST /orders` 🔒

The "Pay now" button on 04, which leads to 04b.

**Body:**

| Field | Rules |
|---|---|
| `package_id` | Required, integer. |
| `days` | Same as in 6.1. The app always sends it. |
| `payment_method` | Required. `in:cliq` in the MVP. |
| `coupon_code` | Optional, same rules as in 6.1. The app sends the code only when 6.1 returned `coupon.applied = true` for CliQ; otherwise it sends none. |

**Header (optional, 2026-12-25):** `Idempotency-Key`, any text up to 255 characters, for example a UUID. Spaces around it are trimmed, an empty one counts as none, and a longer one is 422 `validation_failed` (`errors.idempotency_key`). See "Repeated requests" below.

A request that isn't a repeat calls `CliqCheckoutService::start()`, as the website does, which does the following:
- Checks `unavailableReason()`, `days` and the JOD currency.
- Validates the coupon with `CouponService::forCheckout()`. A code that can't be used stops the checkout with its reason (see the errors below).
- Prices with `DiscountService::forQuote(..., 'cliq', $coupon)`. If the coupon doesn't win against the package discount, the order is created **without** it, at the price 6.1 showed.
- In one transaction: locks the user row and then the coupon row, checks `cliq_enabled` and the daily limit again, creates the order with `customer_status = pending`, `payment_method = wallet`, a new 6-digit `payment_ref`, the JOD price snapshot, `discount_snapshot` and `coupon_id`, and, when the coupon applied, takes one use with `CouponService::reserve()` under that lock, so two customers can't both get a coupon's last use. The website's CliQ and card checkouts take the same locks in the same order, and a transaction that still hits a database deadlock is tried again. If `reserve()` refuses (for example the last use was just taken), the whole order is rolled back.

`$locale` is the request language (`ar` or `en` from `Accept-Language`), so `orders.locale` is set and the eSIM is delivered on WhatsApp in the user's language. (`Order::checkoutLocale()` reads an `X-Locale` header on the website; the mobile controller passes the language itself.)

**201:** `{ "order": { /* Order, status awaiting_payment, cliq filled */ } }`

**200:** the same shape, with an order that already existed: this request repeats an earlier one. Nothing was created or charged. The app treats it like a 201, but follows `order.status`, which can be later than `awaiting_payment`.

**Repeated requests** (2026-12-25, `OrderReplay`). Two rules, checked in this order, before every other check of this endpoint except the field validation. So a repeat is never answered with `cliq_daily_limit`, `package_not_found` or a coupon error, and it doesn't count toward the daily limit (§6.3).

1. **Same `Idempotency-Key`:** the same key from the same customer within 24 hours always returns the first order, whatever the body says and whatever happened to the order since (it can be `cancelled`). The app must therefore make **a new key for each new purchase**, and send the same key only when it retries that purchase.
2. **Same offer, with or without a key:** if the customer has an open CliQ order (`awaiting_payment` or `processing`) for the same `package_id`, created in the last 10 minutes on the app or the website, that order is returned. For eSIM Access unlimited, `days` must match too, because each period is its own offer with its own price. The order keeps its price: a `coupon_code` sent only the second time isn't applied. A key sent with such a request then stands for that order.

- Keys belong to one customer and are compared exactly (case matters). The 24 hours run from the request that first used the key; after that the key can be used again.
- A request that fails doesn't use up its key, so the same key can be sent again after the error is fixed.
- Requests sent at the same time are covered: both rules are checked again under the customer's row lock, so one gets 201 and the others 200 with the same order.
- To buy the same package twice on purpose, the customer waits 10 minutes, or until the first order is delivered or cancelled. The website's CliQ checkout follows rule 2 through the same code; it has no `Idempotency-Key`.

**Errors:**

| HTTP | `error_code` | Notes |
|---|---|---|
| 409 | `cliq_unavailable` | |
| 409 | `cliq_jordan_only` | |
| 409 | `package_not_supported` | |
| 409 | `cliq_disabled` | |
| 429 | `cliq_daily_limit` | Don't retry automatically. Carries `data: { "order_id": 1201, "status": "awaiting_payment" }`, see below. |
| 422 | `coupon_invalid` | The coupon reasons from `CouponService::forCheckout()` or `reserve()`. Same HTTP status as the website's CliQ checkout. The app shows the message under the promo field, clears the code and reloads 6.1. |
| 422 | `coupon_expired` | |
| 422 | `coupon_used_up` | |
| 422 | `coupon_customer_limit` | |
| 422 | `coupon_not_for_package` | |
| 422 | `coupon_not_for_payment_method` | |
| 503 | `currency_unavailable` | |
| 404 | `package_not_found` | |
| 422 | `days_required` | |
| 422 | `validation_failed` | |

**`cliq_daily_limit` carries today's open order** (2026-12-24), so the customer isn't left at the message with nothing to do. `data` always has both keys:

```json
{ "order_id": 1201, "status": "awaiting_payment" }
```

- `order_id` is the customer's **most recent CliQ order of today that is still open**: app status `awaiting_payment` or `processing` (§2.4, the same "open" as §5.4). `status` is that app status. The app opens the order (`GET /esims/{id}`, §6.5): the CliQ payment screen for `awaiting_payment`, the order screen for `processing`.
- Both are `null` when there's nothing to open: every order of today was cancelled, failed or is already delivered, or was placed by a deleted account on the same phone number (§5.4), which this account can't see. The app then shows the message only.
- An open order from an earlier day is never returned, because the limit doesn't count it.
- `GET /checkout/options` (§6.1) gives the same two values in `methods[].open_order` when its `unavailable_reason` is `cliq_daily_limit`, so the app usually knows the order before "Pay now". Both come from one class (`CliqDailyLimitOrder`).

**If the response is lost:** when the request times out, the app calls `GET /esims?status=awaiting_payment` before trying again. If an order created in the last few minutes is there, the app opens that order instead of creating another one. If the app posts again anyway, the rules above return the same order: for 10 minutes without a key, for 24 hours with the same `Idempotency-Key`.

### 6.3 CliQ order lifecycle (no expiry)

✅ **Decided:** CliQ stays as simple as on the base branch.
- **A daily limit of CliQ orders per customer** (Asia/Amman day), set by the admin: "CliQ orders per customer per day" in Admin → Settings → Contact & Payment (setting `cliq.daily_order_limit`, 1–100, **default 2**, 2026-12-25). The website and the app share it. `CliqCheckoutService::hasReachedDailyLimit()` counts every CliQ order created that day, including cancelled ones, and `POST /orders` returns 429 `cliq_daily_limit` once the limit is reached. The app isn't told the number, so its texts shouldn't name one. It counts by account **and by phone number** (`orders.phone_normalized`), so an account deleted and registered again on the same number shares the same day's limit.
- **No expiry:** no payment window, no `expires_at`, no countdown and no scheduled job. No new column is needed.
- A CliQ order stays `pending` (app status `awaiting_payment`) until an admin, by hand:
  - **approves** it (`CliqOrderService::approve()`): the eSIM is ordered from the provider, and the app status moves to `processing` and then `ready`;
  - or **cancels** it (`CliqOrderService::reject()`): the app status becomes `cancelled` with `cancel_reason = rejected`.
- `CliqOrderService::markPaid()` records when the transfer arrived (`paid_at`). It doesn't change the app status.

### 6.4 `GET /esims` 🔒

My orders / شرائحي (11.1). Also used to recover a lost response in 6.2.

**Query:** `page` and `per_page` (§1.5), and an optional `status` (one of the `Order.status` values).

**200:** `{ "items": [ /* Order */ ], "pagination": { … } }`, newest first.

Returns all of the user's orders (by `customer_user_id`) **except** unpaid card checkouts (`Order::scopeExcludingUnpaidCardCheckouts`), so abandoned card payments never appear.

### 6.5 `GET /esims/{id}` 🔒

Used by Order details (11.1.1a, b and c), Pending (06) and Success (06a).

**200:** `{ "order": { /* Order */ } }`

**Polling on 06:**
- While `status` is `awaiting_payment` or `processing`, the app polls this endpoint, at most every 15 seconds.
- When `status` becomes `ready` or `active`, the app moves to 06a.
- When `status` becomes `cancelled` or `failed`, the app shows the failure state.

**Polling for install data on 06a and 11.1.1b:** an order can be `ready` before its profile is delivered (`esim.install.available = false`; Roamify can deliver late, §2.4). While the order is `ready` and `install.available` is `false`, the app keeps polling this endpoint every 15 seconds, only while the screen is visible, and stops once `install.available` is `true` or the status changes.

The "Complete payment" button on 11.1.1a needs no extra call, because the `cliq` block is already part of the order.

**Errors:** 404 `order_not_found`, which is also returned when the order belongs to another user.

### 6.6 Push notifications

Sent through the FCM HTTP v1 API (Firebase project `jawroam-5a426`) to every push token of the order's customer (§5.5), from queued jobs. Sending never blocks or changes an admin action, a provider webhook or the checkout: if FCM is down, those behave exactly as before. **No marketing pushes.** The existing SMS and WhatsApp messages are unchanged.

**Rules for every event:**
- Only when `features.push_notifications` is `true` (§3.1).
- Only for orders that `GET /esims` lists for the user (§6.4): app orders, website orders and agent orders linked to the customer.
- Never to a user who is suspended or deleted.
- **Once per event per order** (`data_low`: once per top-up cycle; `topup_ready`: once per top-up). A device that registers later doesn't get pushes for events that were already sent.
- **Stale guard:** a push that can't be sent within 3 hours of being planned (FCM errors, a stopped worker) is dropped, never sent late.
- Before sending, the server checks again that the event still holds. For example, a reminder isn't sent once the order has been approved.
- The text is in the device's `locale` from §5.5. `:destination` is the order's destination name in that language (`package.destination.name`, §2.4), or the package name when there's no destination. `:remaining` is the data left when the push was planned, formatted like the app: one decimal from 1 GB up (`1.2 GB`, `2 GB`), whole megabytes below (`512 MB`), base 1024, Western digits. The `data_low` text gives no percentage, because the first reading the server sees may already be past 80 %. `:volume` is the data a top-up added, in the same format. `:days` is a worded day count: Arabic agrees with the number (1 = يوم واحد, 2 = يومين, 3–10 = `N أيام`, 11 and up = `N يوم`), English says `1 day` / `N days` (`OrderPushMessage::days()`). Every Arabic push that prints days uses that rule.

**Events:**

| `event` | When it's sent | Not sent when |
|---|---|---|
| `esim_ready` | The order **becomes `orders.status = success`** (`Order::markSuccess()`; app status `ready`) and its LPA is stored (`install.available = true`). If the LPA arrives after the status (Roamify can deliver late, §2.4), the push waits for it. CliQ orders use the "approved" text, other orders the normal one. | At admin approval or while `processing`. Never before `success`. |
| `payment_reminder` | CliQ only. The order is still `awaiting_payment` **1 hour** after it was created (checked every 5 minutes). | The order has moved on (approved, rejected or cancelled). There's no customer "I've sent the transfer" step to wait for. |
| `order_rejected` | An admin rejected the CliQ order (`cancelled`, `cancel_reason = rejected`). | |
| `order_cancelled` | The order became `cancelled` for any other reason (`cancel_reason = cancelled`). | |
| `order_failed` | The order is still `failed` **10 minutes** after it failed. | An admin retried it in the meantime. |
| `data_low` | **80 %** of a data plan is used. Checked by the usage webhooks of both providers and by both 3-hourly usage syncs (§8), with one shared guard, so it's sent once whichever sees it first. It's allowed again after a successful top-up, by any path (agent portal, website card, reconciler). **Which text:** decided in the send job, just before the first send, and stored with the push so retries and every device get the same one (`TopUpEligibility::forPush()`): **rechargeable** when Roamify's `with_top_up` is `true`, or eSIM Access lists top-up packages for the ICCID (`POST /open/package/list`, `type TOPUP`; the answer is cached 6 hours); **not rechargeable** when `with_top_up` is `false`, the plan is daily-limit (`data_type` 2 or 3, no provider call), or eSIM Access lists none; **neutral** (no top-up advice) when the provider can't answer, or Roamify's `with_top_up` was never stored and Roamify can't be reached. | Unlimited plans (`usage.unlimited = true`), and eSIMs that aren't activated. |
| `topup_ready` | A top-up is **delivered** to the eSIM (`order_topups.status` becomes `success`), whichever path delivered it: the agent portal (the team's top-up after a WhatsApp request), a website card top-up, the Roamify top-up job or the reconciler. All of them end in `TopUpService::succeed()`, which queues it once, for the caller that made the transition. The text uses the top-up package's own data and days (`order_topups.package_snapshot`), not the eSIM's new total, which Roamify doesn't return. | The top-up isn't `success` any more when sending, the eSIM has no customer account (an agent's own customer), or it was delivered more than 3 hours before the push could be planned. Never changes the top-up, the wallet charge or a refund. |

**Texts:**

| `event` | Arabic title | Arabic body | English title | English body |
|---|---|---|---|---|
| `esim_ready` (CliQ) | شريحتك جاهزة | تمت الموافقة على طلبك ✅ وشريحتك جاهزة للتثبيت | Your eSIM is ready | Your order is approved ✅ and your eSIM is ready to install |
| `esim_ready` (other) | شريحتك جاهزة | شريحة :destination جاهزة للتثبيت. افتح التطبيق وثبّتها قبل ما تسافر. | Your eSIM is ready | Your :destination eSIM is ready to install. Open the app and install it before you travel. |
| `payment_reminder` | بانتظار تحويلك | طلبك لسه بانتظار تحويل CliQ، حوّل عشان نجهّزلك الشريحة | We’re waiting for your transfer | Your order is still waiting for your CliQ transfer. Send it so we can prepare your eSIM. |
| `order_rejected` | ما وصلنا تحويلك | لغينا طلب :destination لأنه ما وصلنا تحويل CliQ. تأكّد من التحويل، وإذا حوّلت تواصل معنا على واتساب. | We didn’t receive your transfer | We cancelled your :destination order because your CliQ transfer didn’t reach us. Check your transfer, and if you sent it, contact us on WhatsApp. |
| `order_cancelled` | انلغى طلبك | طلب شريحة :destination انلغى. إذا عندك أي سؤال، تواصل معنا على واتساب. | Your order was cancelled | Your :destination eSIM order was cancelled. If you have any questions, contact us on WhatsApp. |
| `order_failed` | في مشكلة بطلبك | صارت مشكلة واحنا بنجهّز شريحة :destination. فريقنا بيتابعها، وبتقدر تحكي معنا على واتساب. | There’s a problem with your order | Something went wrong while preparing your :destination eSIM. Our team is following it up, and you can reach us on WhatsApp. |
| `data_low` (rechargeable) | باقتك قرّبت تخلص | ضايلك :remaining بس من باقة :destination. بتقدر تشحن نفس الشريحة بدون تثبيت جديد، راسلنا على واتساب ومنساعدك. | Your data is running low | Only :remaining left on your :destination plan. You can top up the same eSIM with no new install. Message us on WhatsApp and we’ll help. |
| `data_low` (not rechargeable) | باقتك قرّبت تخلص | ضايلك :remaining بس من باقة :destination. هاي الباقة ما بتنشحن، فاشتري باقة جديدة من التطبيق قبل ما تخلص. | Your data is running low | Only :remaining left on your :destination plan. This plan can’t be topped up, so get a new plan in the app before it runs out. |
| `data_low` (neutral) | باقتك قرّبت تخلص | ضايلك :remaining بس من باقة :destination، فانتبه لاستهلاكك. | Your data is running low | Only :remaining left on your :destination plan, so keep an eye on your usage. |
| `topup_ready` (data and days) | تم شحن شريحتك ✅ | انضافلك :volume على باقة :destination، وصالحة :days. ما بدك تثبّت إشي جديد. | Your eSIM is topped up ✅ | :volume added to your :destination plan, valid for :days. No new install needed. |
| `topup_ready` (no days) | تم شحن شريحتك ✅ | انضافلك :volume على باقة :destination. ما بدك تثبّت إشي جديد. | Your eSIM is topped up ✅ | :volume added to your :destination plan. No new install needed. |
| `topup_ready` (unlimited) | تم شحن شريحتك ✅ | انضافلك :days إنترنت غير محدود على باقة :destination. ما بدك تثبّت إشي جديد. | Your eSIM is topped up ✅ | :days of unlimited data added to your :destination plan. No new install needed. |
| `topup_ready` (unlimited, no days) | تم شحن شريحتك ✅ | انضافلك إنترنت غير محدود على باقة :destination. ما بدك تثبّت إشي جديد. | Your eSIM is topped up ✅ | Unlimited data added to your :destination plan. No new install needed. |
| `topup_ready` (data unknown) | تم شحن شريحتك ✅ | انضاف الشحن على باقة :destination. ما بدك تثبّت إشي جديد. | Your eSIM is topped up ✅ | Your top-up was added to your :destination plan. No new install needed. |

Examples of `:days`: "وصالحة يوم واحد", "وصالحة يومين", "وصالحة 7 أيام", "وصالحة 30 يوم"; "valid for 1 day", "valid for 30 days". `topup_ready` (unlimited) is used when the top-up package is unlimited, and "no days" when its duration isn't in days or is missing.

**Message** (one per device):

```json
{
  "message": {
    "token": "<FCM token>",
    "notification": { "title": "شريحتك جاهزة", "body": "تمت الموافقة على طلبك ✅ وشريحتك جاهزة للتثبيت" },
    "data": { "type": "order", "event": "esim_ready", "order_id": "1201" },
    "android": {
      "priority": "HIGH",
      "notification": { "channel_id": "orders", "tag": "order-1201" }
    },
    "apns": {
      "headers": { "apns-priority": "10", "apns-collapse-id": "order-1201" },
      "payload": { "aps": { "sound": "default" } }
    }
  }
}
```

- Every `data` value is a **string** (FCM requires it). `order_id` is the id that `GET /esims/{id}` takes: the order and its eSIM share it, so there's no separate eSIM id.
- On a tap, the app opens Order details (11.1.1) for `order_id` and loads it with `GET /esims/{id}`. It never builds the screen from the push alone.
- `topup_ready` carries the same `data` (`type: order`, `event`, `order_id`), so a tap opens the eSIM.
- Android channels: `orders` for every order event and `topup_ready`, `usage` for `data_low`. The same `tag` / `apns-collapse-id` for one order means a newer push replaces the older one in the tray.
- An FCM token that FCM rejects as no longer valid (`UNREGISTERED`, `SENDER_ID_MISMATCH`, or an invalid token argument) is deleted on the server. The app sends a fresh one through §5.5 on its next launch.
- iOS needs the APNs key in Firebase. Until it's uploaded, iOS sends fail and are logged, and the tokens are kept.

---

## 7. Database changes

Checked against `origin/getroamify-integration`. **Nine changes are needed** (M9 was added on 2026-12-25 for repeated `POST /orders` requests; M7 and M8 were added on 2026-12-24 with the pre-production fixes; M3 was added on 2026-12-20 for the device check, M4 and M5 on 2026-12-21 for push notifications, M6 on 2026-12-22 for the inbox). Every other part of the contract uses existing tables and columns. They only add something and don't change what the website does.

- Tokens use the existing `personal_access_tokens` table through Sanctum (§1.6), so there's **no `customer_tokens` table**. Adding the Sanctum package is a Composer change, not a migration.
- CliQ orders have no expiry (§6.3), so there's **no `orders.cliq_expires_at`**.

| # | Change | Why | Used by |
|---|---|---|---|
| M1 | **`users.deleted_at`** (nullable timestamp). There are no soft deletes on the base branch. | Account deletion with anonymisation (§5.4). `users.status` is only `active` or `suspended`. `email` and `phone` are already nullable. | 5.4, `auth.mobile`, login |
| M2 | **`orders.source`** (nullable string(10)): `mobile` for an order placed through §6.2, `null` for the website and every earlier order (the same values as `users.signup_source`). Set by `CliqCheckoutService::start()`, which the website calls without it. Not returned to the app. | Keeps app orders out of the website's purchase conversions: `PurchaseConversionService::isWebsiteStoreOrder()` requires `source` to be `null`, so app orders are never sent to GA4 or Meta as website purchases. No other existing column tells app and website orders apart. | 6.2 |
| M3 | **`device_check_misses`** (new table): `platform` string(10), `manufacturer` string(100) default `''`, `model` string(100), `count` unsigned int, `first_seen_at`, `last_seen_at`; unique on (`platform`, `manufacturer`, `model`). | The model codes `GET /devices/check` couldn't match, for a later admin report of codes to add. Not returned to the app. | 3.7 |
| M4 | **`push_tokens`** (new table): `user_id` (FK, cascade), `personal_access_token_id` (FK, **unique**, cascade on delete), `user_device_id` (nullable FK to `user_devices`, null on delete: the latest login sighting, for display only), `token` text, `token_hash` char(64) **unique**, `platform`, `locale`, `app_version`, `last_registered_at`. | One push token per signed-in device. `user_devices` can't hold it: it's a log of logins, pruned after 180 days, not one row per device. The cascade removes the push token whenever its mobile token is deleted (§1.6). | 5.5, 5.6, 6.6 |
| M5 | **`push_deliveries`** (new table): `user_id`, `order_id`, `push_token_id` (nullable FK, null on delete), `event`, `dedupe_key`, `params` (json, for example `remaining_bytes`), `status` (`queued` / `sent` / `invalid_token` / `failed` / `skipped`), `attempts`, `error_code`, `fcm_message_id`, `sent_at`; unique on (`dedupe_key`, `push_token_id`). Rows are deleted after 90 days. | The once-per-event guard and a send log (§6.6). Not returned to the app. | 6.6 |
| M6 | **`notifications`** (new table): Laravel's standard database-notifications table (`id` uuid, `type`, `notifiable_type` / `notifiable_id`, `data` json text, `read_at`, timestamps), plus an index on `created_at`. Inbox rows have `type = mobile.inbox`; nothing on the base branch used the table or database notifications before, and every inbox query is limited to that type. `data` holds the event and its values (`event`, `order_id`, `cliq`, `destination` `{ar, en}`, `params`), never rendered text. The `id` is a UUID v5 of the user and the push dedupe key, so an event is written once. Rows are deleted after 90 days and with the account. | The inbox (§5.7–5.9). | 4.7, 5.4, 5.7–5.9 |
| M7 | **`cliq_disabled_phones`** (new table): `phone_normalized` string(20), unique, and `created_at`. One row per phone whose last deleted account had `users.cliq_enabled = false`. Written at account deletion, read at registration (website and app, `CustomerRegistrationService`), removed when a later account on the phone is deleted with CliQ on. | CliQ switched off by an admin isn't undone by deleting the account and registering again. | 5.4, 6.2 |
| M8 | **`orders`**: index `orders_status_method_created_idx` on (`status`, `payment_method`, `created_at`). No column changes. | The CliQ payment-reminder query (`push:payment-reminders`, every 5 minutes) reads pending wallet orders of the last hours through it. | 6.6 |
| M9 | **`order_idempotency_keys`** (new table): `user_id` (FK, cascade), `key_hash` char(64) (SHA-256 of the key), `order_id` (FK, cascade), `created_at`; unique on (`user_id`, `key_hash`). A customer's expired rows are deleted when they next use a key, and all of them with the account. | The `Idempotency-Key` of `POST /orders`. | 5.4, 6.2 |

**Columns the base branch already added that this contract uses:**

| Table | Columns |
|---|---|
| `esim_packages` | `provider` (`esim_access` / `roamify`), `is_unlimited`, `fup_threshold`, `requires_travel_date`, `with_top_up` |
| `countries` | `supplier` (the location's chosen provider, read through `fromSelectedSupplier()`) |
| `orders` | `provider`, `locale`, `android_quick_install`, `install_token`, `with_top_up`, `provider_expired_at` |
| `user_devices` | `device_model`, `os_version` |
| `personal_access_tokens` | The whole table (Laravel skeleton migration from the initial commit), used through Sanctum |
| `coupons`, `coupon_targets`, `coupon_redemptions` | The whole tables (PR #146), used through `CouponService` |
| `orders` | `coupon_id` (PR #146), set by `CliqCheckoutService::start()` when a coupon applied |

**Deliberately not added,** because only Post-MVP features need them:
- `users.currency_code`: the MVP uses JOD only.
- A `registration_pending_at` column or any pending-registration table: the account is created only after the code is verified (§4.3), so the server keeps nothing between §4.1 and §4.3.
- Saved-card tables.

**Supported-devices data (no migration):** the live JSON file (`config('devices.path')`, `storage/data/supported-devices.json`) is **not in git**, because admins edit it on each server; a fresh install copies the committed seed `database/data/supported-devices.seed.json` there once, when the file is missing, and an existing file is never overwritten. Model codes ship as `database/data/device-identifiers.seed.json` and are applied with `php artisan devices:merge-identifiers <file> [--refresh] [--dry-run]` (DEPLOY.md, step 10), which only fills devices that have no codes and backs up the file first; `--refresh` rewrites the file's codes on the devices it lists (an admin's other codes are kept). A code only maps a phone to its device: the device's `esim_supported` and `regional_variations` decide, and the seed overrides `esim` only for codes that are a known different variant (the China/Hong Kong codes ending in 0 of the 2020 Samsung models and later, and the US `U*` and Korean `N` codes of the 2020 models, the S21 and the S22). The file gains two optional keys per device: `popular` (boolean, default `false`) and `identifiers` (list of `{platform, value, esim, note_key}`, default `[]`), edited in Admin → Supported devices. Files without them still read and import. The website's `/api/v1/devices` payloads don't include them.

**Config (no migration):** a new `config/mobile.php` with `min_app_version.*`, `latest_app_version.*`, `store_urls.*`, `features.card_payment`, `features.saved_cards`, `features.push_notifications`, `features.notifications_inbox`, `push.credentials` (env `MOBILE_FCM_CREDENTIALS`: the absolute path of the Firebase service account JSON, kept on the server outside git and the web root) and `push.project_id` (env `MOBILE_FCM_PROJECT_ID`). The values come from env. **The env file isn't part of this contract**; whoever deploys sets it.

---

## 8. Provider-dependent data (needs provider check)

The base branch talks to two providers:
- **eSIM Access:** `EsimAccessService`, the `ESIM_STATUS` and data-usage webhooks, `esim:sync-usage` (every 3 hours) and `QueryEsim`.
- **Roamify:** `RoamifyService`, `POST /webhooks/roamify` (`ProcessRoamifyWebhook`), `roamify:sync-usage` (every 3 hours), and the provisioning, top-up and refund jobs.

This section says what the code shows each provider supports. "Live test" means the code handles it, but it still needs checking with real eSIMs before the app relies on it.

### 8.1 What Roamify supports (from the integration code)

| Topic | Roamify API used | What the backend stores | Status |
|---|---|---|---|
| **eSIM status and activation** | Webhook `esim.status` with `ACTIVATED`, `EXPIRED`, `REVOKED`, `DELETED`, plus `NEW`, `INSTALLED`, `INACTIVE` and `UNKNOWN` (only logged). `GET /api/esim?esimId=` / `?iccid=` returns `status`. | `ACTIVATED` sets `orders.activated_at` from the event's `start` (once). `EXPIRED` sets `provider_expired_at`. `REVOKED` / `DELETED` flag the order for an admin. `INSTALLED` isn't stored. | ✅ Supported. The app can show `ready` vs `active`, but not "installed, not used yet". |
| **Usage** | `GET /api/esim/usage?iccid=` (one call per eSIM, no batch), returning `allowedData` and `remainingData` **in MB**, plus `startedAt`, `expiredAt` and `status`. Webhook `esim.usage` arrives about every 4 hours per active eSIM. | `data_usage_bytes`, `total_data_bytes`, `usage_last_update_time`, `usage_synced_at`, a `data_usage_logs` row, and `activated_at` from `startedAt`. Unlimited eSIMs report `allowedData` = 9007199254740991, stored as `total_data_bytes = null`. Low-data and used-up SMS are sent once each. | ✅ Supported, **used in the MVP** (`esim.usage`). Unlimited plans give "used X" only, with no total. ✅ **Confirmed (B-8.1):** every package reports usage, including those without `withUsageCheck` (which isn't stored and isn't needed). |
| **Expiry** | `esim.status` `EXPIRED`. `expiredAt` in the usage and eSIM responses is read but **not stored** (the eSIM DTO notes it's the profile's own expiry, not the plan's). | `provider_expired_at`. `Order::expiresAt()` = activation + `duration`, extended by top-ups, never later than `provider_expired_at`. | ✅ Supported. The app shows expiry only after activation (§2.4). |
| **Top-up** | `GET /api/esim/topup/packages?iccid=`, `POST /api/esim/order/topup`. Allowed only when the eSIM's `withTopUp` is true. | `orders.with_top_up`, `esim_packages.with_top_up`, `order_topups.provider_order_no` / `provider_sent_at`. `RoamifyTopUpService` reshapes options like eSIM Access top-ups so pricing is the same. | ✅ Supported (Post-MVP). |
| **QR and install data** | The instant order (`POST /api/esim/order/instant`) or `GET /api/esim` returns `esim.lpaCode`, `qrCodeUrl`, `iosQuickInstall` and `androidQuickInstall`. If the profile isn't generated yet, the backend calls `POST /api/esim/apply` and polls. | `ac` (LPA), `qr_code`, `activation_url` (= iOS quick install), `android_quick_install`, `iccid`, `esim_tran_no` (= Roamify eSIM id), and `install_token` for the `/i/` page. | ✅ Supported. Delivery can lag behind approval (`install.available = false` meanwhile). |
| **Operators and network** | `signals[]` on each product: `networks` (for example `4G`, `5G`) and `carriers`. | Only `signals[0]` is used: `operators` = its carriers, `speed` = its networks joined with `/`. | ✅ Supported. Products with several signals lose all but the first. |
| **Daily cap / fair use** | `throttle.throttleThreshold` (+ unit) and `throttle.throttleSpeed` (+ unit) on unlimited packages. | `fup_threshold` (for example `"1GB"`) and `fup_policy` (for example `"384 Kbps"`). | ✅ **Confirmed (B-8.1):** the threshold is per day, renewed every day of the plan; after it the speed drops to `fup_policy`. `daily_cap.period = "day"`. |
| **Travel date** | `requirements.travelDate` on some packages; `POST /api/esim/apply` would need `startDate`. | `requires_travel_date`. Nothing sends a start date. | ⚠️ Leave these packages out (§2.3) until the backend sends a start date. |
| **Refunds** | `POST /api/refund`, `GET /api/refund`, webhooks `refund.refunded` / `refund.rejected`. | `provider_refund_*` columns. Admin only. | Not used by the app. |

### 8.2 eSIM Access (as before the Roamify integration)

| Topic | Status |
|---|---|
| **Activation** | ✅ The `ESIM_STATUS` webhook sets `activated_at` on `IN_USE` (when `smdpStatus = ENABLED`); `QueryEsim` can also backfill it. (The earlier version of this document said only `QueryEsim` filled it; that was wrong.) |
| **Usage** | ✅ Batched usage query (`esim:sync-usage`, every 3 hours) and the data-usage webhook. |
| **Expiry, QR, install data, operators** | ✅ As in §2.4. `operatorNames()` reads `operatorList[].operatorName`. |
| **Daily cap** | ✅ **Confirmed (B-8.1):** `volume` for `dataType 2` is per day, renewed every day of the chosen period; after it the speed drops to `fupPolicy`, shown as stored. |
| **Top-up** | ✅ **Checked 2026-12-21** from recorded `/open/package/list` responses (about 540,000 package items) and `/open/esim/query` responses (321 eSIMs): the key is `supportTopUpType`, on packages and on each eSIM. `1` = no top-up (data and daily plans), `2` = top-up (data plans only; all 47 eSIMs we've topped up have it), `3` = daily plans only, which we never top up. The package sync reads that key (it read `supportTopupType` before, so the column was empty). |

### 8.3 Still to test with real eSIMs

1. ✅ Roamify unlimited: is `throttleThreshold` per day or per plan? **Per day** (B-8.1, 2026-12-17), so `daily_cap.period = "day"`.
2. ✅ eSIM Access `dataType 2`: is `volume` per day? **Yes**, renewed every day; after it the speed drops to `fupPolicy`, which `after_cap` shows as stored.
3. ✅ Roamify packages with `withUsageCheck = false`: do they ever send usage? **Yes**, Roamify reports usage for every package.
4. eSIM Access unlimited (`dataType 2`): is `total_data_bytes` the daily allowance or the whole plan? This affects the usage bar for those eSIMs. **Still open:** the only local active unlimited order (eSIM Access, `period_num 1`, 500 MB cap, total 500 MB, no resets in its history) is a 1-day plan, so it can't tell daily from whole-plan. Verify with a multi-day unlimited order (3+ days) over 2 days, then fill `usage.daily` (§2.4) from the provider's numbers if it resets daily.
5. How long after approval each provider takes to deliver the LPA and QR (affects the 06 polling and the "being prepared" state).

---

## 9. Out of scope (Post-MVP)

These aren't part of this contract. Each one needs its own design later; PLAN §7 lists them by phase.

- **Card payment** (04c, 04d):
  - `card` in checkout options.
  - `POST /orders` with `payment_method: card` and the HyperPay mSDK.
  - `POST /orders/{id}/verify`.
  - These would use `payments`, `GatewayPaymentStatus` and `HyperPayConfig` from the base branch.
- **Saved cards** (11.5): `/payment-methods`.
- **Top-up in the app** (11.1.2): mobile top-up options and checkout, using `TopUpService`, `TopUpPricingService` and `order_topups`. Both providers support it (Roamify through `RoamifyTopUpService` when the eSIM's `with_top_up` is true). ✅ **Decided 2026-12-21 for v1:** no top-up in the app and no CliQ top-up. The customer asks on WhatsApp and the team tops up from the agent portal. The app only gets `esim.can_top_up` (§2.4), and the `data_low` and `topup_ready` pushes (§6.6).
- **Expiry before activation**: showing how long an unused eSIM stays valid (the backend's 6 months vs `unused_valid_time`).
- **CliQ payment window**: an expiry and countdown, if it's ever wanted.
- **Notifications inbox beyond v1** (§5.7–5.9 is v1): deleting entries, per-kind settings, entries that aren't about an order, promotions (never in v1).
- **Other items:**
  - Order cancellation by the customer.
  - Invoices (`InvoiceService`).
  - Apple Pay and Google Pay.
  - Coupons on card payments and top-ups (the MVP applies them to CliQ orders only).
  - FAQ content from the API.
  - Multiple currencies.

---

## 10. Screen → endpoint map

| Screen | Endpoints |
|---|---|
| 00 Splash | `GET /app-config`, then `GET /auth/me` if a token is stored. A 426 response, or an app version below `min_app_version`, leads to the update screen. With a session and `features.push_notifications`, `POST /push-tokens`. |
| 01 / 01a Store | `GET /home`, and `GET /destinations?type=` for each tab |
| 01.1 All destinations | `GET /destinations?type=&search=` |
| 02 / 03 Packages, covered-countries sheet | `GET /destinations/{slug}` |
| 04 Checkout, 04a, promo-code row | `GET /checkout/options` (with `coupon_code` once a code is applied) |
| 04b CliQ | `POST /orders` (with `coupon_code` when applied), which returns `order.cliq` (alias and amount; `payment_ref` is not for display, §2.4) |
| 06a Success | `GET /esims/{id}` (polling while `ready` and `install.available = false`) |
| 06 Pending → 06a Success | `GET /esims/{id}` (polling) |
| 09 Device check | `GET /devices` (list, chips; kept on the phone, revalidated with `If-None-Match`) and `GET /devices/check` (the "your phone" card). The app no longer opens `links.devices_url`. |
| 01 / 02 / 03 / 04a compat banners | `GET /devices/check` (cached on the phone) |
| 10 Login | `POST /auth/login` |
| 10.1 Sign up | `POST /auth/register` |
| 10.1.1 / 10.1.1b OTP sheet | `POST /auth/otp/send` with `purpose=register` |
| 10.1.2 Verify | `POST /auth/otp/verify`, and `POST /auth/otp/send` to resend |
| 10.2 Forgot | `POST /auth/otp/send` with `purpose=reset` |
| 10.3 New password | `POST /auth/reset-password` |
| 10.4 Legal | URLs from `GET /app-config` |
| 11 Profile | `GET /auth/me` (with `notifications.unread_count` for the badge), `DELETE /push-tokens` then `POST /auth/logout`, `POST /account/delete` |
| 11.7 Notifications (with `features.notifications_inbox`) | `GET /notifications` (All; `unread=1` for Unread), `POST /notifications/{id}/read` on opening an entry, `POST /notifications/read-all`; an entry with `order_id` opens Order details via `GET /esims/{order_id}` |
| 10 Login, 10.1.2 Verify, 10.3 New password, 11.3 Language | `POST /push-tokens` after the call succeeds, when `features.push_notifications` is `true` |
| A tapped push | `GET /esims/{order_id}` (§6.6), then Order details (11.1.1) |
| 11.1 / 11.1a Orders | `GET /esims` |
| 11.1.1a/b/c Details | `GET /esims/{id}` (11.1.1b polls while `install.available = false`), `GET /tutorials?stage=install` |
| 11.2 Edit | `PATCH /profile` |
| 11.3 Language | `PATCH /settings` |
| 11.4 Password | `PUT /profile/password` |
| 11.6 Help | `GET /app-config` (support), `GET /tutorials` |

---

## 11. Build order for Laravel

Work on branch **`mobile-v1`**, created from the latest `origin/getroamify-integration` (pinned commit in the header). Each group ends with its feature tests passing, and can be merged, deployed and used by the app on its own. Each group depends only on the groups before it. **Before starting each group,** compare the base branch tip with the pinned commit and re-check the services the group reuses (see "Sources" at the top).

Where the code goes:
- Controllers in `app/Http/Controllers/Api/V1/Mobile/`
- Form requests in `app/Http/Requests/Mobile/`
- Resources in `app/Http/Resources/Mobile/`
- Routes in `routes/api/mobile.php`, mounted at `/api/v1/mobile`

Existing services such as `OtpService`, `CliqCheckoutService` and `PackagePriceService` are **reused, not copied**.

### Group 1: Foundation and config

**Build:**
- `routes/api/mobile.php`, its prefix, and the `mobile` rate limiters (§1.8).
- A `MobileClient` middleware that:
  - checks `X-Platform` and `X-App-Version`, and returns 422 `invalid_client` when they're missing or invalid;
  - returns 426 `update_required` when the version is below `min_app_version`;
  - sets the locale from `Accept-Language`.
- The envelope:
  - a `MobileResponse` helper for success responses;
  - an exception renderer for the `/api/v1/mobile/*` prefix, so that **every** error (validation, 404, 429, 500 and maintenance) has the shape `{status:false, message, error_code, errors?, data?}`.
- A `Money` resource helper (§1.3).
- `config/mobile.php` and `GET /app-config` (including `links.devices_url`).

**Tests:**
- The envelope for a success and for each common error code.
- Missing headers give 422.
- An old app version gives 426, except on `/app-config`.
- The feature flags default to `false`.
- The legal URLs and `links.devices_url` follow the request's language and carry `?embed=1`.

**What it enables in the app:** Phase 0 networking and 00 Splash.

### Group 2: Catalogue (public, read-only)

**Build:**
- The `Destination` and `Package` resources.
- The purchasable-package query: `fromSelectedSupplier()`, active, priced, never `data_type 3`, and no `requires_travel_date` packages.
- Expansion of eSIM Access unlimited packages (`data_type 2`) using `UNLIMITED_DAYS`. Roamify unlimited packages (`is_unlimited`) stay as one offer.
- Parsing of `data_volume` and `fup_threshold`.
- The endpoints `GET /home`, `GET /destinations`, `GET /destinations/{slug}` and `GET /tutorials`.

**Tests:**
- Daily packages never appear.
- A destination with only daily packages is hidden.
- An eSIM Access unlimited package gives 4 offers, each priced at the daily price `× days`.
- A Roamify unlimited package gives 1 offer at its own price, with `daily_cap` from `fup_threshold` / `fup_policy` and `period = "day"`.
- Switching a country's `supplier` swaps which provider's packages appear; a package from the other provider is never listed.
- `operators` are plain names for both providers.
- `best_value` and `popular` follow `badge`.
- `"500MB"` gives `data_mb 500`.
- Regions list `covered_countries`, and countries list `covering_regions`.
- Names are correct in Arabic and in English.
- Prices match the website's JOD price for the same package.

**What it enables in the app:** Phase 1 (01, 01.1, 02, 03).

### Group 3: Mobile tokens and login

**Build:**
- `composer require laravel/sanctum:^3.3`, `HasApiTokens` on `User`, and `config/sanctum.php` with `expiration = null`. Don't publish Sanctum's migration: `personal_access_tokens` is already in the repo. Leave `EnsureFrontendRequestsAreStateful` commented out. Update the Auth line in `~/esim/CLAUDE.md` ("no Sanctum") in the same change: the website keeps its custom token auth, and the mobile API uses Sanctum.
- Move the website's password check into `CustomerLoginService`, used by both the website and mobile login. The website tests must pass unchanged.
- The `auth.mobile` middleware (the Sanctum guard plus the customer checks in §1.6).
- Creating tokens with `createToken($deviceName)`, pruning down to the 5 most recently used, and revoking them.
- `POST /auth/login` with the lockout.
- `POST /auth/logout` and `GET /auth/me`.
- The `User` resource.
- **`MobileOrderStatus`** (§2.4), the order status mapping, with its unit tests. `GET /auth/me` needs it for the `esims` counts, so it's built here, before Group 5 (account deletion) and Group 6 (orders) reuse it.

**Tests:**
- Login works with an E.164 phone and with local digits.
- A wrong password returns `invalid_credentials`; an unknown phone returns 404 `account_not_found`. Over the limits per device and per IP (§1.8) it returns the same `invalid_credentials`, and a registered phone still logs in.
- The 6th failure from one IP gives `too_many_attempts`, and so does the 11th failure for one phone spread over several IPs.
- Phone verification isn't checked at login (the website doesn't check it either).
- A suspended user gets 403 `account_suspended`, at login and with an existing token on a 🔒 endpoint.
- A user linked to an agent is rejected.
- A 6th token deletes the least recently used one.
- A Sanctum token issued to a non-customer user (for example an agent) is rejected by `auth.mobile`.
- Logout revokes only the current token.
- A website `api_token` still works on the website and isn't accepted by the mobile API.
- `MobileOrderStatus::of()` and `scopeTo()` agree for every status in §2.4, including `cancel_reason`.
- `GET /auth/me` counts `esims.total` and `esims.awaiting_payment` correctly.

To use this group before Group 4 exists, seed a verified test user.

**What it enables in the app:** 10 Login, the 11 Profile header, and the auth guard.

### Group 4: Registration and OTP

**Build:**
- Move the website's customer creation (`CustomerAuthController::createCustomer` and its checks) into `CustomerRegistrationService`, and its reset-token steps into `CustomerPasswordResetService`. The website tests must pass unchanged.
- `POST /auth/register` (checks only), `POST /auth/otp/send`, `POST /auth/otp/verify` (both purposes; `register` creates the user) and `POST /auth/reset-password`.
- Mapping of `OtpService` results to the error tables in §4.2 and §4.3.
- Checking the reset token against `phone_otps.reset_token_hash`.

**Tests:** fake the SMS and WhatsApp jobs.
- Register writes nothing. An existing phone gives `phone_taken`, an existing email gives `email_taken`.
- Without an email (left out, `null` or blank), register and verify succeed and `users.email` is `null`, also when other accounts have none.
- `otp/send` with `purpose=register` for a registered phone gives `phone_taken`.
- Sending again within 60 seconds gives `otp_cooldown` (with `resend_cooldown` counting down), never a generic `too_many_requests`, and after 4 sends gives `otp_blocked` with `blocked_until`.
- A wrong code returns `attempts_remaining`.
- Verifying for `register` creates the user with `phone_verified_at`, the verification method, the terms and privacy versions and `signup_source = mobile`; links unlinked agent orders for the same phone; and returns a token.
- A taken email at verify gives `email_taken` only with the right code, and the code stays usable; with a wrong code it's `otp_invalid`. A phone registered in between gives `phone_taken`.
- A reset request for an unknown phone returns 404 `account_not_found` (200 over the limits of §1.8) and sends nothing; for a suspended, staff or agent-linked account it returns 200 and sends nothing.
- A reset token works once, expires after 15 minutes, revokes all tokens and clears `users.api_token`.

**What it enables in the app:** Phase 2 (10.1, 10.1.1, 10.1.2, 10.2, 10.3).

### Group 5: Account

**Build:**
- Migration **M1** (`users.deleted_at`).
- `PATCH /profile`, `PUT /profile/password`, `PATCH /settings` and `POST /account/delete`.
- One wrong-password limiter shared by these endpoints.
- The open-orders check for deletion **reuses `MobileOrderStatus::scopeTo()`** from Group 3; it doesn't define its own rules.

**Tests:**
- Changing, adding or removing the email requires `current_password`; changing only the name doesn't.
- An email used by any other user, verified or not, gives `email_taken`.
- A password change keeps the current token, revokes the others and clears `users.api_token`.
- `password_unchanged` is returned when the new password equals the current one.
- Deletion:
  - anonymises the user;
  - revokes the mobile tokens and the website token;
  - frees the phone for a new sign-up;
  - keeps the orders;
  - is refused with 409 `account_has_open_orders`, the localised message and `data.open_orders` while an order is `awaiting_payment` or `processing`.

**What it enables in the app:** Phase 5 (11, 11.2, 11.3, 11.4).

### Group 6: Orders, read side

**Build:**
- The `Order` resource (§2.4):
  - `status` and `cancel_reason` from **`MobileOrderStatus`** (built in Group 3), not a second copy of the rules;
  - `package` from `package_snapshot`;
  - the `cliq` and `esim` blocks.
- `GET /esims` and `GET /esims/{id}`.

**Tests:** these use factories, so no checkout is needed.
- Each `status` value comes from the right combination of columns.
- `price` comes from `display_price`, never from `orders.price`.
- `discount` is `null` for an undiscounted order; for an order with a coupon it has `coupon_code` and the amounts from `discount_snapshot`, and `original` minus the three discounts equals `price`. An order created before coupons existed gives `coupon_discount = 0`.
- `cliq` appears only on CliQ orders.
- `esim` is `null` until `success`.
- `esim.expires_at` is `null` before activation and set after it.
- `esim.usage` is `null` before the first reading; a data eSIM gives used/total/remaining; an unlimited eSIM gives `unlimited = true` with `total_bytes` and `remaining_bytes` `null`, even when `total_data_bytes` is set. Test with orders from both providers (`orders.provider`).
- `ready` vs `active` follows `activated_at`.
- The `install` URLs come from `installUrls()`.
- Another user's order gives 404.
- Unpaid card checkouts are hidden.
- The `status` filter (through `MobileOrderStatus::scopeTo()`) and pagination work.

**What it enables in the app:** Phase 4 (11.1 and 11.1.1a/b/c, including the usage bar), using orders created on the website or by admins.

### Group 7: CliQ checkout

**Build:**
- Move the website's quote logic (`Customer\CheckoutController@quote`, including its coupon handling) into `CheckoutQuoteService`. The website tests must pass unchanged.
- `GET /checkout/options` with the optional `coupon_code`.
- `POST /orders` for CliQ, which calls `CliqCheckoutService::start()` with the request language and the coupon code. No migration, no scheduled job.

**Tests:**
- Each `unavailable_reason` is returned in its case:
  - a phone outside Jordan;
  - `cliq_enabled = false`;
  - an order past the daily limit (Asia/Amman day, §6.3);
  - a missing alias.
- A Jordan package is available for CliQ and can be ordered.
- A daily package gives 404 `package_not_found` on both endpoints (it never reaches `unavailableReason()`).
- `total` in the options equals the stored `display_price`, with and without a coupon.
- Coupons:
  - a valid code that beats the package discount: `coupon.applied = true`, `coupon_discount` filled, `package_discount = 0`;
  - a code beaten by the package discount: 200 with `coupon_package_offer_better`, and the order is created without the coupon;
  - each `CouponService` reason in the options (200) and on `POST /orders` (422 with that code);
  - an applied coupon creates one `coupon_redemptions` row and sets `orders.coupon_id`;
  - two parallel orders for a coupon with one use left: one succeeds, the other gets `coupon_used_up` and no order is left behind.
- An eSIM Access unlimited package requires `days`; a Roamify unlimited package ignores it.
- The order gets `orders.locale` from `Accept-Language`.
- A package from the location's other provider gives 404 `package_not_found`.
- A repeated submit (§6.2 "Repeated requests") returns the first order with 200: same offer within 10 minutes, same `Idempotency-Key` within 24 hours, and simultaneous requests.
- Two simultaneous submits for different packages with one order left in the daily limit create only one order.
- A pending CliQ order stays `awaiting_payment` with no time limit.
- After admin approval the order reads `processing`, then `ready`; after admin rejection it reads `cancelled` with `cancel_reason = rejected`.
- A rejected order still counts toward the daily limit.

**What it enables in the app:** Phase 3 (04, 04b, then 06 → 06a). This completes the MVP.

### Group 8: Provider checks (no code the app calls)

Run the checks in §8.3 with real eSIMs from both providers (test accounts where they exist), and fix the resource mappings if the real data is different. The main outputs are `daily_cap.period` for each provider, and what `total_data_bytes` means for eSIM Access unlimited eSIMs. This group only reads data, so it can run at the same time as Group 2.

### Group 9: Push notifications (after the MVP)

Two migrations (`push_tokens`, `push_deliveries`, §7 M4–M5) and `google/auth` for the FCM OAuth token (`kreait/laravel-firebase` no longer supports Laravel 10). Then the switch in `/app-config`, `POST` and `DELETE /push-tokens`, removal with the mobile token, the FCM client, the message texts, the once-per-event planner and the send job with retries and the 3-hour stale guard, and the event hooks: order status, the CliQ payment reminder (a scheduled command every 5 minutes) and `data_low` on all four usage paths. Details and tests are in BACKEND_TASKS.md Group 9. The switch stays `false` until a test phone has received each event.

Added 2026-12-21 (B-9.12 to B-9.15): the eSIM Access top-up flag fix in the package sync, `esim.can_top_up`, the three `data_low` texts (rechargeable on WhatsApp, not rechargeable, neutral), and `topup_ready` on every top-up path.

**What it enables in the app:** push notifications on Android, and on iOS once the APNs key is in Firebase.

### Group 10: Notifications inbox (v1)

One migration (`notifications`, §7 M6, Laravel's standard table) and no new package. The switch `features.notifications_inbox` in `/app-config`, one entry per push event written by the push planner even without a push token or with push off, `GET /notifications`, `POST /notifications/{id}/read`, `POST /notifications/read-all`, `notifications.unread_count` in `/auth/me`, the 90-day prune and removal on account deletion. Details and tests are in BACKEND_TASKS.md Group 10.

**What it enables in the app:** the inbox (11.7), the bell on 01a and the badge on 11.
