# Jawroam Mobile API Reference (`/api/v1/mobile`)

Taken from the Laravel code at `~/esim`, branch **`mobile-api`** (local commit `9dc1d90`, 2026-11-02). Sources: `routes/api.php`, `app/Http/Controllers/Api/Mobile/*`, `app/Http/Resources/Mobile/*`, `app/Http/Middleware/{ResolveMobileDevice,AuthenticateCustomer,ThrottleOtpSends}.php`, `app/Traits/HandlesOtpErrors.php`, `app/Services/OtpService.php` and `config/mobile.php`. Validation is inline (`$request->validate`) in the controllers; there are no FormRequest classes for these routes.

> ⚠️ **Branch status.** None of this is on the backend's current branch (`whatsapp-delivery-ui`), and `mobile-api` isn't merged into `main`. The orders, checkout and destination-packages endpoints exist **only in the local commit `9dc1d90`, which isn't pushed** (`origin/mobile-api` is one commit behind). A server deployed from `origin` doesn't have them.

---

## 1. Conventions

### 1.1 Headers (every `/mobile/*` request, checked by `ResolveMobileDevice`)

| Header | Rule | Notes |
|---|---|---|
| `X-Platform` | **required**, `android` \| `ios` | Missing or invalid → 422 (validation envelope, key `X-Platform`) |
| `X-App-Version` | **required**, semver, max 50 | e.g. `1.0.0`, `1.2.0-beta.1`, `1.2.0+42` |
| `X-Device-Model` | optional, max 100 | e.g. `SM-S918B`, `iPhone15,2` |
| `X-Device-Manufacturer` | optional, max 100 | Android only (ignored on iOS). Picks brand-specific install videos |
| `X-Device-Locale` | optional, max 35 | The phone's **system** language (`ar_JO`, `en-US`). Picks install videos. Falls back to `Accept-Language` |
| `Accept-Language` | optional | `ar` \| `en`. Default and fallback `ar`. The **only** language source on `/mobile` |
| `Authorization` | `Bearer <token>` | Required where marked 🔒. Optional on `/home` and `GET /settings`, where it personalises the response and a bad token counts as a guest |
| `X-Currency` | optional | Only read by `GET /settings` |

### 1.2 Envelopes

```jsonc
// success (most endpoints)
{ "status": true, "message": "…", "data": { … } }
// handled error
{ "status": false, "message": "…", "error_code": "…", "data": { … } }      // data only on some errors
// validation (422)
{ "status": false, "message": "Please check the submitted data", "errors": { "field": ["…"] } }
// generic (no error_code): 404 not found, 429 from a plain throttle, 500
{ "status": false, "message": "…" }
```

⚠️ **`GET /home`, `GET /destinations`, `GET /destinations/{slug}/packages` and `GET /tutorial` return `{ "data": …, "meta": … }` with no `status` or `message`.** The client must parse both envelope shapes.

`message` is already translated: show it as is. Branch on `error_code`, never on `message`.

### 1.3 Auth errors (any 🔒 endpoint, from `AuthenticateCustomer`)

| HTTP | `error_code` | When |
|---|---|---|
| 401 | `UNAUTHENTICATED` | No bearer token |
| 401 | `SESSION_EXPIRED` | Token unknown, signed out, password reset elsewhere, or account deleted or suspended |
| 401 | `SESSION_EXPIRED_OTHER_DEVICE` | Signed out because a 6th device signed in (**max 5 app devices**). The website doesn't count |

On any of these, clear the token and go to Login.

### 1.4 Rate limits

| Limiter | Applies to | Limit | 429 body |
|---|---|---|---|
| `mobile-auth` | all `/auth/*`, `/profile/*`, `PATCH /settings` | 20 / min / IP | `error_code: too_many_requests`, `data.retry_after` |
| `mobile-register` | `POST /auth/register` | 5 / hour / IP | same |
| `throttle.otp` | `verify-phone/send`, `forgot-password` | 1 / min / phone | `error_code: otp_cooldown`, `data.retry_after` |
| login lockout | `POST /auth/login` | 5 failures / phone → 15 min | `error_code: too_many_attempts`, `data.retry_after` |
| current-password lockout | `PUT /profile`, `PUT /profile/password`, `POST /auth/delete-account` | 5 failures / user → 15 min | `error_code: too_many_attempts`, `data.retry_after` |
| `throttle:60,1` | `GET /checkout/options`, `GET /orders/{id}/cliq` | 60 / min | generic, **no `error_code`** |
| `customer-checkout` | `POST /orders` | 10 / min / token | generic, **no `error_code`** |
| `customer-payment-verify` | `POST /orders/{id}/verify` | 30 / min / token | generic, **no `error_code`** |

### 1.5 Shared shapes

```jsonc
// Price (PriceResource): /home, /destinations/{slug}/packages
{ "amount": "9.5000", "formatted": "JD9.50" }          // formatted is always symbol + number, in every language
// Destination-list price (DestinationListItemResource): /destinations
{ "amount": "9.5000", "formatted": "9.50 د.أ" }        // localised: Arabic "9.50 د.أ", English "JD9.50"
// Badge (destination level)
{ "type": "popular" | "best_value" | "new", "label": "…translated…" }   // or null
// Package feature tag
{ "key": "fast_coverage" | "whatsapp_support" | "quick_qr", "label": "…", "style": "primary" | "secondary" }
// Currency (meta.currency)
{ "code": "JOD", "symbol": "JD", "name": "Jordanian Dinar" }
// Settings currency (adds is_default)
{ "code": "JOD", "symbol": "JD", "name": "…", "is_default": true }
```

`amount` values are decimal **strings**: never parse them to `double`.

**User** (`User::customerPayload()`, returned by verify-phone, login, reset-password and profile updates):

```json
{
  "id": 1, "name": "…", "email": "…", "phone": "+962791234567", "role": "customer",
  "locale": "ar", "currency": "JOD",
  "phone_verified": true, "phone_verification_method": "whatsapp", "phone_verified_at": "2026-11-02T10:00:00+00:00"
}
```

**eSIM list item** (`EsimResource`):

```json
{
  "id": 1002, "country_code": "TR", "package_name": "تركيا • 5 GB • 15 يوم",
  "order_number": "ORD-…", "purchased_at": "2026-11-02T10:00:00+00:00",
  "status": "pending | processing | completed | active | expired | failed",
  "status_label": "…translated…",
  "is_active": true, "awaiting_payment": false,
  "expires_at": "…ISO8601… | null",
  "amount_paid": "9.15", "amount_formatted": "9.15 د.أ",
  "currency": { "code": "JOD", "symbol": "JD" }
}
```

What each status means:
- `pending` / `processing`: the order is being prepared, or the eSIM hasn't been delivered yet.
- `completed`: delivered but not installed.
- `active`: installed and within its validity.
- `expired`: past its validity (top-ups included).
- `failed`: failed or cancelled.

`is_active` is true for `completed` and `active`. `awaiting_payment` is true for a CliQ order that still waits for the transfer.

---

## 2. Public endpoints

### `GET /app-config`
Auth: none. Query: none.
```json
{ "status": true, "message": "…", "data": {
  "support": { "whatsapp_number": "+9627…|null", "whatsapp_url": "https://wa.me/9627…|null", "hours": "متاح 24/7" },
  "legal":   { "privacy_url": "https://…/ar/privacy", "terms_url": "https://…/ar/terms" },
  "min_app_version": { "ios": "1.0.0", "android": "1.0.0" }
} }
```
There is **no `features` block** (see §6).

### `GET /home`
Auth: optional bearer token. Logged-in customers with a Jordanian phone get the CliQ promo card.

| Query | Rule |
|---|---|
| `currency` | nullable, active currency code (case-insensitive) |

```jsonc
{ "data": {
  "hero_banners": [ { "id": 1, "title": "…", "image_url": "…|null",
                      "link": { "type": "url|package|country|region|none", "value": "…|int|slug|null" } } ],
  "quick_actions": { "tutorial": { "id": 1, "slug": "…", "title": "…", "youtube_id": "…", "thumbnail_url": "…" } },  // tutorial can be null
  "popular_destinations": [ { "code": "TR", "name": "تركيا", "name_en": "Turkey", "slug": "…",
                              "from_price": Price|null, "badge": Badge|null } ],
  "payment_promo": { "method": "cliq", "enabled": false }
                // or { "method": "cliq", "enabled": true, "logo_url": "…",
                //      "text": { "badge": "…", "title": "…", "subtitle": "…", "button": "…", "note": "…" } }
  "regional_packages": [ { "id": 5, "name": "أوروبا", "slug": "…", "countries_count": 34,
                           "countries": ["…up to 6 names…"], "price_from": Price,
                           "package": { "id": 99, "data_volume": "5GB", "duration_days": 30,
                                        "price": Price, "features": [Feature] } } ],
  "inspire_trips": { "title": "…", "items": [ { "id": 1, "title": "…", "subtitle": "…", "image_url": "…",
                     "country_code": "TR", "slug": "…",
                     "package": { "id": 1, "data_volume": "…", "duration_days": 7, "is_unlimited": false,
                                  "price": Price, "price_unit": "package|day", "features": [Feature] } } ] },
  "why_us": { "title": "…", "items": [ { "icon": "activation|price|support", "title": "…", "description": "…" } ] }
}, "meta": { "currency": Currency, "lang": "ar" } }
```
Errors: 422 for an invalid `currency`. `data_volume` here is the **raw stored value**, for example `"5GB"` or a bare number of MB.

### `GET /destinations`
Auth: none.

| Query | Rule |
|---|---|
| `type` | nullable, `country` \| `regional` \| `global` (default `country`) |
| `search` | nullable, string, max 100. Matches Arabic and English names with Arabic spelling folding |
| `currency` | nullable, active currency code |

```jsonc
{ "data": {
  "type": "country", "search": null, "total": 120,
  "popular": [ Item ],          // admin-featured, admin order; always [] while searching
  "destinations": [ Item ]      // alphabetical
}, "meta": { "currency": Currency, "lang": "ar" } }
// Item
{ "id": 12, "type": "country|regional|global", "code": "JO|null", "name": "…", "name_ar": "…", "name_en": "…",
  "slug": "…", "countries_count": 1, "from_price": { "amount": "3.7600", "formatted": "3.76 د.أ" }, "badge": Badge|null }
```
Errors: 422 for an invalid `type` or `currency`. `code` is null for regional and global items. Navigate by `slug`, never by `code`.

### `GET /destinations/{slug}/packages`
Auth: none. `{slug}` is `slug` or `slug_ar`.

| Query | Rule |
|---|---|
| `currency` | nullable, active currency code |

No `type`, `duration` or pagination: **every** package is returned, and the app builds its own tabs and duration chips.

```jsonc
{ "data": {
  "destination": {
    "id": 7, "type": "country|regional|global", "code": "TR|null", "flag": "🇹🇷|null",
    "name": "…", "name_ar": "…", "name_en": "…", "slug": "…", "countries_count": 1, "badge": Badge|null,
    "banner_url": "https://…", "banner_source": "country|region|default",
    "covered_countries": null      // regions: [ { "code": "FR", "name_ar": "…", "name_en": "…", "slug": "…|null" } ]
  },
  "packages": [ {
    "id": 123, "package_code": "…", "name": "Turkey 5GB 15Days", "is_premium": false,
    "network_operators": ["Turkcell", "…"] | null,
    "data_volume": "5GB", "is_unlimited": false, "duration_days": 15,
    "price": Price, "price_unit": "package|day", "currency": "JOD",
    "speed": "4G/5G|null", "badge": null, "features": [Feature] | null,
    "period_prices": [],            // unlimited only: [ { "days": 3|7|14|30, "price": "…",
                                    //   "original_price": "…", "discount": { "percentage": "10", "ends_at": "…" } } ]
                                    //   (original_price and discount only when discounted)
    "country_codes": ["TR"]
  } ],
  "regions": [ {                     // regions that include this country; [] for a region
    "id": 5, "type": "regional|global", "name": "…", "name_ar": "…", "name_en": "…", "slug": "…",
    "countries_count": 34, "country_codes": ["TR","FR","DE","IT"], "packages_count": 12, "from_price": Price|null
  } ]
}, "meta": { "currency": Currency, "lang": "ar" } }
```

Ordering and other notes:
- Packages are sorted fixed-GB first, then per-day ones, then by price, then by validity.
- Packages with `price_unit: "day"` (unlimited and daily) are priced **per day**.
- Package `badge` is **always `null`**.

Errors: 404 `{status:false, message}` (no `error_code`) for an unknown slug; 422 for an invalid currency.

### `GET /tutorial`
Auth: none. Uses the device headers to pick the install guide for this phone.
```jsonc
{ "data": {
  "tutorial": { "id": 1, "slug": "…", "title": "…", "description": "…markdown…", "platform": "ios|android",
                "brand": { "slug": "samsung", "name": "…" } | null, "phone_language": "ar|en",
                "video": { "youtube_id": "…", "watch_url": "…", "thumbnail_url": "…" } } | null,
  "alternatives": [ { "id": 2, "slug": "…", "title": "…", "youtube_id": "…", "thumbnail_url": "…" } ]
}, "meta": { "lang": "ar", "platform": "ios", "brand": "samsung|null", "phone_lang": "ar" } }
```

### `GET /settings`
Auth: optional bearer token. Header `X-Currency` is optional.
```jsonc
{ "status": true, "message": "…", "data": {
  "options": { "languages": [ { "code": "ar", "name": "العربية" }, { "code": "en", "name": "English" } ],
               "currencies": [ SettingsCurrency ] },          // default currency first
  "current": { "language": "ar", "saved_language": "ar|null", "currency": SettingsCurrency, "default_currency": "JOD" }
} }
```

---

## 3. Auth (`/auth/*`, limiter `mobile-auth`)

**Phone rules** (`phoneRules`), used by register, verify-phone/send, verify-phone, forgot-password, forgot-password/verify and reset-password:
- `phone`: required, string, max 32, `ValidPhoneFormat`. Local (`079…`), `+962…`, `00962…` and other countries are accepted.
- `country_code`: nullable, 2 letters. Only used for numbers written without `+` or `00`. Default `JO`.
- Responses always return the phone in E.164 (`+962791234567`).

**OTP rules** (`OtpService`): 6 digits, valid **300 s**. Resend cooldown **60 s**. At most **4 sends per cycle**, after which the phone is blocked for **1 hour**. **5** wrong guesses cancel the code. WhatsApp falls back to SMS when it isn't available.

**OTP errors** (`HandlesOtpErrors`):

| HTTP | `error_code` | `data` |
|---|---|---|
| 429 | `otp_blocked` | `blocked_until` |
| 429 | `otp_cooldown` | `retry_after` |
| 422 | `otp_expired` | |
| 422 | `otp_max_attempts` | |
| 422 | `otp_invalid` | `attempts_remaining` |
| 404 | `otp_not_found` | |

### `POST /auth/register` (also limited by `mobile-register`, 5/hour/IP)

| Field | Rule |
|---|---|
| `phone`, `country_code` | phone rules |
| `name` | required, string, max 255 |
| `email` | required, email, max 255 |
| `password` | required, string, min 8, `confirmed` |
| `password_confirmation` | required (by `confirmed`) |
| `terms_accepted` | required, accepted |
| `privacy_accepted` | required, accepted |

**201**:
```json
{ "status": true, "message": "…", "data": { "next": "verify_phone", "phone": "+962…", "whatsapp_available": true, "user": User } }
```

The account is created **unverified** and no code is sent yet. Errors:
- 422 `phone_taken` (also `errors.phone`)
- 422 `email_taken` (also `errors.email`)
- 422 validation

### `POST /auth/verify-phone/send` (also `throttle.otp`)

| Field | Rule |
|---|---|
| phone rules | |
| `channel` | required, `sms` \| `whatsapp` |

**200**:
```json
{ "data": { "phone": "+962…", "channel": "sms|whatsapp", "expires_in": 300, "resend_cooldown": 60, "sends_remaining": 3 } }
```

`channel` is the channel actually used. Errors:
- 404 `phone_not_registered`
- 409 `already_verified`
- OTP errors
- 429 `otp_cooldown` from the route throttle

### `POST /auth/verify-phone`

| Field | Rule |
|---|---|
| phone rules | |
| `code` | required, string, `digits:6` |
| `device_name` | nullable, string, max 100 |

**200**: `{ "data": { "token": "…", "user": User } }`. This signs the user in and links any earlier orders for this phone to the account. Errors: 409 `already_verified`, and OTP errors (`otp_not_found` also covers an unknown phone).

### `POST /auth/login`

| Field | Rule |
|---|---|
| `phone` | required, string, max 32 (no format check: a malformed phone counts as wrong credentials) |
| `country_code` | nullable, size 2 |
| `password` | required, string |
| `device_name` | nullable, string, max 100 |

**200**: `{ "data": { "token": "…", "user": User } }`.

Errors:
- 401 `invalid_credentials` (same answer for a wrong phone or a wrong password).
- 403 `phone_not_verified`, with `data: { phone, whatsapp_available }`. Open the OTP method sheet.
- 429 `too_many_attempts`, with `data.retry_after`.

Login **never** sends an OTP.

### `POST /auth/forgot-password` (also `throttle.otp`)

| Field | Rule |
|---|---|
| phone rules | |
| `channel` | required, `sms` \| `whatsapp` |

**200** every time, whether or not the phone exists and whether or not a code went out:
```json
{ "data": { "phone": "+962…", "expires_in": 300, "resend_cooldown": 60 } }
```
There's **no `channel` or `sends_remaining`**, and cooldown or block refusals inside the service are hidden. The only visible error is 429 `otp_cooldown` from the route throttle.

### `POST /auth/forgot-password/verify`

| Field | Rule |
|---|---|
| phone rules | |
| `code` | required, string, `digits:6` |

**200**: `{ "data": { "reset_token": "…60 chars…", "expires_in": 900 } }`. Errors: OTP errors.

### `POST /auth/reset-password`

| Field | Rule |
|---|---|
| phone rules | |
| `reset_token` | required, string |
| `password` | required, string, min 8, `confirmed` |
| `password_confirmation` | required |
| `device_name` | nullable, string, max 100 |

**200**: `{ "data": { "token": "…", "user": User } }`.
- **This signs the user in** and signs out every other session.
- It also marks the phone verified.

Errors: 422 `invalid_reset_token` (wrong token, older than 15 minutes, or already used).

### `POST /auth/logout` 🔒
No body. **200** `{ "status": true, "message": "…", "data": null }`. Signs out this device only.

### `GET /auth/me` 🔒

| Query | Rule |
|---|---|
| `currency` | optional; used only when the account has no saved currency |

```jsonc
{ "status": true, "message": "…", "data": {
  "user": { …User, "full_name": "…", "phone": "+962…", "phone_country": "JO", "initials": "طا" },
  "settings": { "language": "ar", "saved_language": "ar", "currency": SettingsCurrency, "default_currency": "JOD" },
  "esims": { "total_count": 3, "current": EsimListItem | null },
  "support": { "whatsapp_number": "…|null", "whatsapp_url": "…|null", "hours": "…" },
  "legal": { "security_url": "…|null", "privacy_url": "…", "terms_url": "…" },
  "app": { "version": "1.0.0", "min_version": "1.0.0", "update_required": false, "licensing_text": "…",
           "ios_store_url": "…", "android_store_url": "…" }     // store URLs are omitted while not set
} }
```

### `POST /auth/delete-account` 🔒

| Field | Rule |
|---|---|
| `current_password` | required, string |

**200** `data: null`. The account is marked deleted and every session ends. Errors:
- 422 `wrong_password` (also `errors.current_password`)
- 429 `too_many_attempts`

---

## 4. Account

### `PATCH /settings` 🔒 (limiter `mobile-auth`)

| Field | Rule |
|---|---|
| `language` | `required_without:currency`, `ar` \| `en` |
| `currency` | `required_without:language`, an active currency code (uppercased) |

**200**: `data` is the `current` settings block (same shape as in `GET /settings`), in the **new** language. Errors: 422 validation.

### `PUT /profile` 🔒 (limiter `mobile-auth`)

| Field | Rule |
|---|---|
| `name` | `required_without:email`, string, max 255 |
| `email` | `required_without:name`, email, max 255, unique (ignoring self) |
| `current_password` | nullable. **Required when the email changes** |

**200**: `{ "data": { "user": User } }`. When the email changes, the old address gets a notice and `email_verified_at` is reset.

Errors:
- 422 `current_password` validation (missing when the email changes)
- 422 `wrong_password`
- 429 `too_many_attempts`
- 422 `email_taken`

### `PUT /profile/password` 🔒 (limiter `mobile-auth`)

| Field | Rule |
|---|---|
| `current_password` | required, string |
| `password` | required, string, min 8, `confirmed` |
| `password_confirmation` | required |

**200**: `{ "data": { "user": User } }`.
- **No new token is returned.** The current token stays valid, and every other session (other devices and the website) is signed out.

Errors:
- 422 `wrong_password`
- 422 `password_unchanged`
- 429 `too_many_attempts`

---

## 5. eSIMs and orders 🔒

### `GET /esims`

| Query | Rule |
|---|---|
| `page` | nullable, integer, min 1 |
| `per_page` | nullable, integer, 1–50 (default 20) |

```jsonc
{ "status": true, "message": "…", "data": {
  "items": [ EsimListItem ],      // newest first; unpaid card checkouts are excluded
  "pagination": { "current_page": 1, "last_page": 1, "per_page": 20, "total": 2, "has_more": false }
} }
```

### `GET /esims/{id}`
`{id}` is numeric. **200**: an `EsimListItem` plus these fields:
```json
{ "data_volume": "5 GB", "activated_at": "…|null",
  "install": { "available": true, "ios_install_url": "https://esimsetup.apple.com/…|null",
               "android_install_url": "https://esimsetup.android.com/…|null", "qr_image_url": "https://…|null" } }
```

`install.*` is only filled while `is_active` is true. The raw LPA code is never returned. Errors: 404 `{status:false, message}` (no `error_code`) for an unknown id or someone else's order.

### `GET /checkout/options` (60/min)

| Query | Rule |
|---|---|
| `package_id` | required, integer, min 1 |
| `days` | nullable, integer. **Required for unlimited** packages, and must be one of 3, 7, 14, 30 |

**200**:
```json
{ "data": { "methods": [ {
  "method": "card|cliq", "base_price": "10.65", "package_discount": "1.05", "payment_discount": "0.45",
  "discount_percent": "5", "final_price": "9.15", "currency": "JOD",
  "available": true, "unavailable_reason": null
} ] } }
```
- Both methods are always listed.
- Card is in HyperPay's currency; CliQ is always JOD.
- Price fields are null only when the method's currency or the package's price is missing.

`unavailable_reason` values:

| Value | Method |
|---|---|
| `card_payments_disabled` | card (HyperPay off, **or `MOBILE_HYPERPAY_SHOPPER_RESULT_URL` empty**) |
| `cliq_unavailable` | cliq |
| `cliq_jordan_only` | cliq |
| `cliq_jordan_package` | cliq |
| `cliq_disabled` | cliq |
| `cliq_daily_limit` | cliq |
| `package_not_supported` | both |
| `currency_unavailable` | both |

Errors:
- 404 `package_not_found`
- 409 `package_not_supported` (also for **daily packages, `data_type` 3**)
- 422 `days_required`
- 409 `store_unavailable`

### `POST /orders` (10/min)

| Field | Rule |
|---|---|
| `package_id` | required, integer, min 1 |
| `days` | nullable, integer. Unlimited only: 3, 7, 14, 30 |
| `payment_method` | required, `card` \| `cliq` |

**201**:
```jsonc
{ "status": true, "message": "…", "data": {
  "order_id": 1001, "order_number": "ORD-…", "status": "pending", "amount": "9.60", "currency": "JOD",
  "payment_method": "card|cliq",
  "card": { "payment_id": 9, "checkout_id": "…", "brands": "VISA MASTER", "mode": "test|live",
            "expires_at": "…ISO8601…", "shopper_result_url": "com.jawroam.app.payments://result" } | null,
  "cliq": { "payment_ref": "483920", "alias": "JAWROAM", "amount": "9.15", "currency": "JOD" } | null
} }
```
`shopper_result_url` comes from `MOBILE_HYPERPAY_SHOPPER_RESULT_URL`. Card is refused while that is empty.

Errors:

| HTTP | `error_code` |
|---|---|
| 404 | `package_not_found` |
| 422 | `days_required` |
| 403 | `cliq_disabled` |
| 403 | `cliq_jordan_only` |
| 429 | `cliq_daily_limit` |
| 409 | `cliq_jordan_package` |
| 409 (any other reason) | `card_payments_disabled`, `gateway_unavailable`, `store_unavailable`, `package_not_supported`, `currency_unavailable`, `cliq_unavailable` |

### `GET /orders/{id}/cliq` (60/min)
**200**:
```json
{ "data": { "order_id": 1002, "order_number": "ORD-…", "status": "pending",
  "cliq": { "payment_ref": "…", "alias": "…", "amount": "…", "currency": "JOD" } } }
```
Errors:
- 404 `order_not_found`
- 409 `not_cliq_order`
- 409 `cliq_not_pending`
- 409 `cliq_unavailable`

### `POST /orders/{id}/verify` (30/min)
No body. **200**:
```json
{ "data": { "order_id": 1001, "order_number": "ORD-…",
  "status": "pending|processing|success|failed|cancelled|force_cancelled",
  "payment_status": "unpaid|paid|refunded|cancelled",
  "payment": { "status": "initiated|pending|succeeded|failed|cancelled|expired|review|refunded" } } }
```
- The server checks HyperPay at most once every 30 s, and returns the last state unchanged inside that window.
- `payment_status == "paid"` means success.

Errors:
- 404 `order_not_found`
- 409 `not_card_order`
- 409 `payment_not_found`

---

## 6. Related endpoints outside `/mobile` (website API, same customer token)

These routes use the same `auth.customer` middleware or are public. They are **not** behind `mobile.device`, and their shapes were made for the website.

| Endpoint | Auth | Notes |
|---|---|---|
| `GET /api/v1/devices?search=&brand=&esim=supported\|unsupported\|regional&page=&per_page=` | public | Device catalogue. Items: `id, brand, brand_name, brand_name_ar, model, model_ar, esim_supported, regional_variations, note, note_ar, enabled`, plus `pagination` |
| `GET /api/v1/devices/brands` | public | `[ { id, name, name_ar, enabled, devices_count } ]` |
| `GET /api/v1/devices/check?model=` | public | `model` required, 1–100. Returns `{ found, device, matches[≤5] }`. Matches **by model name**, not by the OS model code |
| `GET /api/v1/devices/{id}` | public | One device |
| `GET /api/v1/customer/orders/{order}/topup/packages` | customer | Top-up options for an order (website flow) |
| `POST /api/v1/customer/orders/{order}/topup/checkout` | customer | **Card (HyperPay web) only.** Not adapted to the native SDK or CliQ |

---

## 7. Not in the API (needed by the designs)

- **Feature flags:** no `features.card_payment` or `features.saved_cards` on `/app-config`.
- **eSIM usage:** used, total and remaining data, and a last-updated time. Nowhere in the customer API.
- **Order details for a single order:** price breakdown (base, discounts, promo, total), payment method and card brand/last4, and the WhatsApp delivery number on `/esims/{id}`.
- **Cancel a pending order:** admin only.
- **Invoice download.**
- **Promo codes in checkout:** a `promo-code` backend branch exists, but nothing on `/mobile`.
- **Apple Pay / Google Pay.**
- **Saved cards:** list, delete, set default, register.
- **Notifications inbox:** list, read, read-all, unread count.
- **FAQ content.**
- **A mobile top-up flow** (native card or CliQ).
- **A per-package "best value" badge:** `badge` is always `null`.
- **Hotspot and instant-activation flags** per destination or package.
- **Per-country operators or network** in a region's `covered_countries`.
- **A minimum OS version per device brand.**

---

## 8. Design vs API mismatches

| # | Screen | Design | API reality | Suggested handling |
|---|---|---|---|---|
| 1 | 01, 02, 03, 04 | Prices always as `"6.50 د.أ"` | `/destinations` localises (`"9.50 د.أ"`), but `/home` and `/packages` `Price.formatted` is always `"JD9.50"` | Ask the backend to use `formatLocalized` in `PriceResource`, or format on the client from `amount` and `meta.currency` for display only |
| 2 | Envelopes | n/a | `/home`, `/destinations`, `/packages` and `/tutorial` return `{data, meta}` without `status` or `message` | Parse both envelope shapes |
| 3 | 01 hero carousel | Text slides with title, subtitle, promo code and 3 colour variants | `hero_banners` are images: `{id, title, image_url, link}` | Show image banners and route by `link.type` |
| 4 | 01 tabs | Countries / Regions / Global on Home, "+190 countries" | Home has `popular_destinations` (countries) and `regional_packages`, and no global list | Use `GET /destinations?type=` for the tabs and `total` for the count |
| 5 | 01.1 | `type` for regions | The value is `regional`, not `region` | Use `country \| regional \| global` |
| 6 | 02 / 03 hero | Destination-level operators and chips: instant activation, 4G/5G, Hotspot | `banner_url` only. `network_operators` and `speed` are per package; `features` keys are `fast_coverage`, `whatsapp_support`, `quick_qr`. No hotspot or instant flag | Merge operators and speed from the packages and drop the Hotspot chip, or ask the backend for destination-level fields |
| 7 | 02 / 03 | Duration chips with counts, Data / Unlimited tabs | No filters: the full list | Build the tabs from `is_unlimited` and the chips from `duration_days` on the client |
| 8 | 02 / 03 unlimited | Cards per period, with a daily cap ("2GB/day, 5G") | `price_unit: "day"` and `period_prices` for 3/7/14/30 days; `data_volume` is the daily amount | Show one card per `period_prices` entry, and send `days` to checkout and orders |
| 9 | 02 / 03 | Daily packages | `data_type` 3 (daily, `price_unit: "day"`, `is_unlimited: false`) → checkout **409 `package_not_supported`** | Hide them (detect `price_unit == "day" && !is_unlimited`) or ask the backend to filter them out |
| 10 | 02 / 03 | "أفضل قيمة" (best value) badge per package | Package `badge` is always `null`; only the destination has a badge | Backend change, or a client rule |
| 11 | 03 sheet | Covered countries with operators and a 5G badge | `covered_countries`: `code, name_ar, name_en, slug` only | Show flag and names only |
| 12 | 02 / 03 / home | `data_volume` like "5 GB" | Raw stored value ("5GB" or a number of MB) on `/home` and `/packages`; formatted only on `/esims/{id}` | Ask the backend to use `DataVolume::format` everywhere, or normalise on the client |
| 13 | 01 compat banner, 04 device row | Device supported / unknown / not supported | No `/mobile` endpoint. `/api/v1/devices/check?model=` matches **by model name**, while the app knows the OS model code (`SM-S918B`, `iPhone15,2`) | Needs a model-code lookup on the backend, or map the code to a model name on the client. Until then, show "unknown" |
| 14 | 09 | Brand rows with a minimum OS version ("iOS 12.1+") and per-model status | `/api/v1/devices` gives `esim_supported` and `regional_variations` (→ supported / not supported / varies), plus notes. No minimum OS | The native 09 can be built on `/api/v1/devices` (outside `/mobile`). Drop the minimum-OS label |
| 15 | 10.1 | One checkbox "I agree to the Terms and the Privacy Policy" | Two required fields: `terms_accepted` **and** `privacy_accepted` | Send both `true` from the one checkbox |
| 16 | 10.1 / 10.3 / 11.4 | Password rule "8 characters **including numbers**" (10.3), "8 characters" (11.4) | Server: `min:8` only | Align with the design owner; if the client requires a digit, the server still accepts passwords without one |
| 17 | 10.1.1 | WhatsApp always offered and recommended | `register` and login's 403 return `whatsapp_available`; the server silently falls back to SMS | Hide or disable WhatsApp when it's `false`, and label the channel from the `channel` in the response |
| 18 | 10.1.1b | "Try again in 5 minutes" | `otp_cooldown` (60 s, `retry_after`) or `otp_blocked` (1 hour, `blocked_until`) | Show a live countdown from those values |
| 19 | 10.1.2 | 45 s resend countdown | `resend_cooldown` is 60 s | Use the server value |
| 20 | 10.2 → 10.1.2 | "Code sent by WhatsApp" | `forgot-password` doesn't return `channel` | Label it from the channel the user picked |
| 21 | 10.3 | After a successful save, go to Login | `reset-password` returns a **token**, so the user is signed in | Sign in directly and skip Login |
| 22 | 10 Login | "Remember me" | Tokens are per device with no expiry option | Client only: when unchecked, don't keep the token |
| 23 | 10 / 10.1 | Country picker (+962 ▾) | Any country is accepted (`country_code`, or `+`/`00` numbers) | Keep +962 by default; the picker is optional |
| 24 | 04 | Promo code, Apple Pay, "save card" | Not supported | Hidden (Post-MVP) |
| 25 | 04b | 30-minute payment countdown | The CliQ block has **no expiry**, and orders stay pending until approved or rejected | Drop the countdown, or ask the backend for `expires_at` |
| 26 | 04 | Payment discount badges ("الأسرع", "-5%") | `discount_percent` per method ✓ | ✓ |
| 27 | 06a, 11.1, 11.1.1 | Payment method ("Visa •••• 4417", "CliQ"), price breakdown, promo discount line | `/esims` has only `amount_paid` and `amount_formatted`; no method, breakdown or card details | Show the total only; a backend change is needed for the rest |
| 28 | 11.1 | Status chips: paid / awaiting payment / cancelled | `status` (`pending … failed`), `status_label` and `awaiting_payment` | Map `awaiting_payment` to "awaiting payment", `failed` to "cancelled", and anything else to `status_label` |
| 29 | 11.1.1b/c | Separate GB and days chips | `data_volume` (details only) and `package_name` ("تركيا • 5 GB • 15 يوم") | Use `data_volume`; days only appear inside `package_name` (or use `expires_at`) |
| 30 | 11.1.1c | Usage bar, "used X of Y", "Z left", "last updated" | No usage data | Hide the usage UI, and show only days left from `expires_at` |
| 31 | 11.1.1c, 11.1.2 | Top up | Website top-up is card-only and web-based | Post-MVP; needs a mobile top-up endpoint |
| 32 | 11.1.1a | Cancel order | Not available | Hide |
| 33 | 11.1, 11.1.1 | View or download invoice | Not available | Hide |
| 34 | 11.1.1b | "Sent on WhatsApp to +962…" | Not on the eSIM | Use the user's phone from `/auth/me` |
| 35 | 11.1.1b | "Install steps" | `GET /tutorial` ✓ | Use the tutorial endpoint |
| 36 | 11.2 | Edit name and email with no password field | Changing the **email requires `current_password`** | Ask for the current password in a dialog when the email changes |
| 37 | 11.4 | Save, then "Back to account" | Other devices and the website get signed out; the current token stays | Mention the sign-out in the success dialog |
| 38 | 11, 01a | Notifications badge or bell | No notifications API | Hidden (Post-MVP) |
| 39 | 11.5 | Saved cards | No API | Hidden behind `saved_cards` (Post-MVP) |
| 40 | 11.6 | FAQ groups and iPhone/Android guide tiles | No FAQ API; guides via `GET /tutorial` (this device's platform only) | FAQ as static ARB text; guides via `/tutorial` |
| 41 | 00 / §0.1 | `features.card_payment` / `features.saved_cards` | Not in `/app-config`. Card is already switched off server-side when `MOBILE_HYPERPAY_SHOPPER_RESULT_URL` is empty (`card_payments_disabled`) | Keep the app flags (default `false`); the backend adds the `features` block |
| 42 | Currency | JOD everywhere | Multi-currency: `?currency=`, the account's saved currency, `GET /settings`. CliQ always charges JOD; card charges HyperPay's currency | MVP: send `currency=JOD` (or the saved one) and show the checkout prices per method as returned |
| 43 | Deployment | n/a | `mobile-api` isn't merged, and the commit with orders, checkout and packages isn't pushed | Push and deploy before app integration |
