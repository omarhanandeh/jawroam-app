# Jawroam Mobile API v1: Backend MVP Tasks (Laravel)

This file breaks the backend MVP from [API.md](API.md) §11 into small tasks, done in order. Each task is one endpoint, middleware, resource or service, small enough to finish and test in one session.

- **Repository:** `~/esim`
- **Branch:** `mobile-v1`, created from the latest `origin/getroamify-integration`.
- **Contract:** [API.md](API.md). The app-side tasks are in [TASKS.md](TASKS.md).

Everything here was checked against `origin/getroamify-integration` at **`2c9e708`** (2026-12-17, after PR #151, WhatsApp `esim_delivery` sending, and the guides image zoom, which only changes `frontend/`; the order statuses, `CliqOrderService`, the checkout and coupon services and the tutorials data are unchanged), by reading only. This pinned commit is recorded in API.md "Sources"; **before starting each group, re-check the services it reuses against the branch tip and update the pin** (see "Setup").

---

## Contract decisions (C1–C4, approved 2026-12-11)

Reading the website's customer auth code turned up four points where the first draft of API.md didn't fit the existing code. All four fixes below were approved, and API.md §1.6, §4.1–4.5, §5.2 and §11, TASKS.md and PLAN.md were updated to match. Tasks that carry out a decision are marked with its ID.

| ID | What the code does | Problem with the first draft | Approved fix | Tasks affected |
|---|---|---|---|---|
| **C1** | The website creates a customer **only after** the OTP is verified (`CustomerAuthController::verifyOtp` → `createCustomer`). That step also links agent orders already placed for that phone (`CustomerOrderLinker`, `buyer_type = agent` only). The website login (`/customer/auth/start`) **doesn't check `phone_verified_at`**. | API.md §4.1 creates an **unverified** user at `POST /auth/register`. The website would then let anyone sign in with a phone number they never verified, just by registering it from the app first. | Follow the website. `POST /auth/register` only validates the fields and checks that the phone and email are free; it writes nothing and returns 200. `otp/send` with `purpose=register` needs a phone that **isn't** registered. `otp/verify` with `purpose=register` receives the registration fields again (name, email, password, password_confirmation, accept_terms) and creates the user through the shared service. This removes "registering again over an unverified row", and `phone_not_registered` / `already_verified` become `phone_taken`. | B-4.1, B-4.4, B-4.5, B-4.6 |
| **C2** | The website doesn't block a customer whose phone isn't verified from logging in. Its password reset marks the phone as verified for older accounts. | API.md §4.4 returns 403 `phone_not_verified`. With C1, the app never creates unverified users, so this would only affect older accounts, which the website lets in anyway. | Drop `phone_not_verified` from mobile login, to match the website. | B-3.6 |
| **C3** | A website password reset clears `users.api_token`. A website password change rotates it. Either way, the website session ends. | API.md §4.5 and §5.2 only revoke mobile tokens, so a website session started by an attacker would survive a password reset done in the app. | A mobile password reset or change **also clears `users.api_token`**, the same as account deletion already does. | B-4.8, B-5.5 |
| **C4** | `~/esim/CLAUDE.md` says "Custom token auth — no Sanctum". | Adding Sanctum (API.md §1.6) changes a documented architecture rule. | Update the Auth line in CLAUDE.md in the same task that adds Sanctum. | B-3.1 |

## Review decisions (approved 2026-12-14)

A review of the four plan files led to these changes. API.md, PLAN.md and TASKS.md were updated to match.

| ID | Decision | Tasks affected |
|---|---|---|
| **R1** | The branch is **`mobile-v1`**, from the latest `origin/getroamify-integration`, pinned at `2c9e708` (was `80125e3`, first `e6769f2`). The pin is re-checked before each group. | Setup |
| **R2** | **Promo codes are in the MVP.** `GET /checkout/options` and `POST /orders` take an optional `coupon_code`, using the coupons from PR #146 (`CouponService`, `DiscountService::forQuote(..., $coupon)`, `CliqCheckoutService::start(..., $couponCode)`). | B-7.1, B-7.2, B-7.3, B-7.4 |
| **R3** | No per-phone `mobile-otp` limiter, so `otp_cooldown` always reaches the app. | B-1.1, B-4.5 |
| **R4** | A suspended user gets **403 `account_suspended`** everywhere, including on 🔒 endpoints with a valid token. | B-3.3 |
| **R5** | A daily package gives 404 `package_not_found` on both checkout endpoints. `days` is optional and ignored except for `data_type 2`; the app always sends it. | B-7.2, B-7.3 |
| **R6** | `/app-config` returns `links.devices_url`. | B-1.7 |
| **R7** | Checkout `contact` has the phone only, no email. | B-7.2 |
| **R8** | `PATCH /profile` uses the sign-up email check: the email must not belong to any other user. | B-5.4 |
| **R9** | Dependencies only point backward: B-1.5 (config) now comes before B-1.6 (`MobileClient`), the message files are created in B-1.3, and the `deleted_at` check is added only in B-5.1. | B-1.3, B-1.5, B-1.6, B-3.3, B-5.1 |

---

## Shared rules (apply to every task)

### Setup

1. In `~/esim`, run `git fetch`, then `git switch -C mobile-v1 origin/getroamify-integration` (or `git switch mobile-v1` if it already points at the tip). Always branch from `origin`, never from a local branch that may be behind.
2. **Before each group:** run `git fetch` and `git log <pinned>..origin/getroamify-integration`. If the base moved, re-read the services and controllers the group reuses (named in its tasks), merge the base into `mobile-v1`, fix the contract if anything changed, and update the pinned commit in API.md "Sources".
3. Tests use MySQL `laravel_test`, as described in `~/esim/CLAUDE.md`.
   To run the suite inside Docker on PHP 8.2.31, the same version as production, run this from `~/esim` with the compose stack up:
   ```bash
   docker compose exec app vendor/bin/phpunit -c phpunit.docker.xml
   ```
   `phpunit.docker.xml` connects to the `mysql` service's `laravel_test` database. It doesn't set `DB_USERNAME` or `DB_PASSWORD`: they come from the container's environment, and that user needs rights on `laravel_test`.
   The Docker image lacks GD JPEG and `intl`, but production has both (DEPLOY.md "Server prerequisites"). So the 9 admin image tests fail in Docker only, and that's accepted. Don't use `intl` for sorting: destination names are compared by Unicode code point (`DestinationCatalog::sorted`), so Docker and production give the same order.
4. **Never read or copy `.env`.** Config values are named in the deploy checklists only.

### Definition of done

A task is done when all of these are true, in addition to its own "Done when" items:

1. Its feature and unit tests pass with `php artisan test`.
2. **Response shapes match API.md exactly:**
   - the envelope `{status, message, data}`, and `{status:false, message, error_code, errors?, data?}` for errors;
   - field names as written in API.md;
   - keys present with `null` values, never left out;
   - prices as `{amount, currency}`.
3. **`error_code` values match API.md**, along with the HTTP status for each.
4. **Messages are in Arabic and English**, chosen by `Accept-Language`. Each test checks at least one message in both languages.
5. **The whole existing test suite still passes unchanged.** No website test is edited to make it pass (one approved exception: `EndpointSweepTest` skips `api/v1/mobile/*`, see 6), and no website route, response or behaviour changes. The mobile API only adds.
6. **The mobile route sweep passes.** `tests/Feature/Mobile/Security/MobileEndpointSweepTest` walks every `api/v1/mobile/*` route (the website's `EndpointSweepTest` skips them). A task that adds a 🔓 endpoint adds it to its `PUBLIC` list with a reason; a task that adds a login, register, OTP or reset endpoint adds it to `MUST_BE_THROTTLED`. A 🔒 route counts as protected when it has `auth.mobile` (`AUTH_MIDDLEWARE`, set in B-3.3). `auth:sanctum` alone doesn't count, because it skips the customer rules.

### Where the code goes

| What | Where |
|---|---|
| Controllers | `app/Http/Controllers/Api/V1/Mobile/` |
| Form requests | `app/Http/Requests/Mobile/` |
| API resources | `app/Http/Resources/Mobile/` |
| Mobile-only support classes | `app/Support/Mobile/` |
| Routes | `routes/api/mobile.php`, registered in `RouteServiceProvider` as **its own route group** (see B-1.1) |
| Messages | `lang/ar/mobile.php`, `lang/en/mobile.php` (new files, so the website's `messages.php` isn't touched) |
| Tests | `tests/Feature/Mobile/<Group>/` and `tests/Unit/Mobile/` |

### Conventions (from `~/esim/CLAUDE.md`)

- Laravel 10, PHP 8.1. Use PHPUnit 10 attributes (`#[Test]`, `#[DataProvider]`) with `RefreshDatabase` on MySQL `laravel_test`.
- **PHP version:** Production and the Docker container run PHP 8.2.31. Tests run on the host PHP (8.5) for now, so never use PHP 8.3+ features (typed class constants, `#[\Override]`, `json_validate()`, dynamic class constant fetch, etc.). Before any deploy, run the full suite inside Docker once.
- **Arabic messages:** every Arabic text in `lang/ar/mobile.php` is in Jordanian Arabic, in the same friendly tone as the app: short, informal, second person (for example "سجّل دخولك عشان تكمّل.", "ما لقينا اللي بتدوّر عليه.", "محاولات كثيرة. استنى شوي وجرّب مرة ثانية."). No formal Modern Standard phrasing such as "يرجى". When a message asks the user to contact us, say how where it's known (for example "تواصل معنا على واتساب").
- **Money:** use bcmath only, never floats. Floats appear only where the JSON `amount` is written.
- **Providers:** `EsimAccessService` and `RoamifyService` are always mocked. No real HTTP calls.
- **Test data:** seed it with Eloquent. Only `UserFactory` exists, and the mobile test helpers (B-1.2) add builders.
- **Settings:** read them with `Setting::getValue()`. Read provider and HyperPay settings through their config classes.
- **Validation messages:** every mobile form request extends `App\Http\Requests\Mobile\MobileFormRequest`, never `FormRequest` directly. The base class takes `messages()` and `attributes()` from the `validation` section of `lang/{ar,en}/mobile.php` (`validation.messages`, `validation.attributes`), so field errors never fall back to the website's formal `lang/ar/validation.php`.
  - **Adding a field or rule:** the task that adds it puts its message and its field name in **both** lang files: in Jordanian Arabic as in "Arabic messages" above, and in plain English. Field names are what the customer reads (for example `type` → "النوع" / "destination type"). Size rules (`max`, `min`) give a message for each type: `string`, `numeric`, `array` and `file`. Word the Arabic so the verb and adjective don't agree with the field name ("لازم تعبّي :attribute.", "اللي اخترته في :attribute مش موجود."), so masculine and feminine names (كلمة السر) both read right.
  - **A message for one field only:** merge it into `parent::messages()`; don't replace the shared ones.
  - **Guard test:** `tests/Unit/Mobile/MobileValidationMessagesTest` fails when a mobile request doesn't extend the base class, when a rule or field it uses has no Arabic or English text, when the two languages have different keys, or when the Arabic uses formal phrasing ("يرجى", "يجب أن", "حقل"). Custom rule objects carry their own message and also use the app's tone.
  - **Tests:** each endpoint test checks at least one field error in both languages (for example "لازم تعبّي النوع." / "The destination type is missing.").
- **Endpoint error messages:** the task that adds one of these codes puts this wording in `lang/{ar,en}/mobile.php` under `errors.<code>`. The Flutter mock fixtures (`tool/gen_mock_fixtures.py`) use the same Arabic. The common codes (API.md §1.7) are already in the lang files (B-1.3, B-1.4).

  | Code | Arabic | English |
  |---|---|---|
  | `destination_not_found` | ما لقينا هالوجهة. | We couldn’t find this destination. |
  | `phone_taken` | هالرقم مسجّل عنا من قبل. سجّل دخولك بدل ما تعمل حساب جديد. | This number is already registered. Sign in instead. |
  | `email_taken` | هالإيميل مستخدم بحساب ثاني. | This email is used by another account. |
  | `otp_send_failed` | ما قدرنا نبعتلك الرمز. جرّب مرة ثانية. | We couldn’t send the code. Please try again. |
  | `otp_expired` | الرمز خلصت صلاحيته. اطلب رمز جديد. | The code has expired. Request a new one. |
  | `otp_max_attempts` | جرّبت الرمز كثير. اطلب رمز جديد. | Too many wrong codes. Request a new one. |
  | `otp_not_found` | ما في رمز لهالرقم. اطلب رمز جديد. | There’s no code for this number. Request a new one. |
  | `otp_cooldown` | استنى شوي قبل ما تطلب رمز جديد. | Wait a moment before requesting a new code. |
  | `otp_blocked` | وقفنا إرسال الرموز لهالرقم مؤقتًا. جرّب بعدين. | We’ve paused codes for this number for now. Try again later. |
  | `otp_invalid` | الرمز غلط. | The code is incorrect. |
  | `invalid_credentials` | الرقم أو كلمة السر غلط. | The phone number or password is incorrect. |
  | `too_many_attempts` | محاولات كثيرة. جرّب بعد ربع ساعة. | Too many attempts. Try again in 15 minutes. |
  | `invalid_reset_token` | طلب تغيير كلمة السر خلص وقته. ابدأ من جديد. | Your password reset has expired. Please start again. |
  | `wrong_password` | كلمة السر الحالية غلط. | Your current password is incorrect. |
  | `password_unchanged` | كلمة السر الجديدة نفس القديمة. اختار وحدة ثانية. | The new password is the same as the current one. Choose another. |
  | `account_has_open_orders` | ما بتقدر تحذف حسابك وعندك طلب لسا ما خلص دفعه أو تجهيزه. استنى لحد ما يخلص أو يتلغى، أو تواصل معنا على واتساب. | You can’t delete your account while an order is awaiting payment or being prepared. Wait until it’s done or cancelled, or contact us on WhatsApp. |
  | `package_not_found` | هالباقة مش متوفرة هلأ. | This package isn’t available right now. |
  | `days_required` | اختار عدد أيام الباقة. | Choose the number of days. |
  | `cliq_unavailable` | الدفع بـ CliQ مش متاح هلأ. | CliQ payment isn’t available right now. |
  | `cliq_jordan_only` | الدفع بـ CliQ بس للأرقام الأردنية. | CliQ payment is for Jordanian numbers only. |
  | `cliq_jordan_package` | الدفع بـ CliQ مش متاح لباقات الأردن. | CliQ payment isn’t available for Jordan packages. |
  | `package_not_supported` | هالباقة ما بتنفع تندفع بـ CliQ. | This package can’t be paid with CliQ. |
  | `cliq_disabled` | الدفع بـ CliQ مش مفعّل على حسابك. تواصل معنا على واتساب. | CliQ payment isn’t enabled on your account. Contact us on WhatsApp. |
  | `cliq_daily_limit` | بتقدر تعمل طلب CliQ واحد باليوم. جرّب بكرا أو تواصل معنا على واتساب. | You can place one CliQ order a day. Try again tomorrow or contact us on WhatsApp. |
  | `currency_unavailable` | الأسعار مش متاحة هلأ. جرّب بعد شوي. | Prices aren’t available right now. Try again shortly. |
  | `coupon_invalid` | كود الخصم مش صحيح. | This promo code isn’t valid. |
  | `coupon_expired` | كود الخصم خلصت صلاحيته. | This promo code has expired. |
  | `coupon_used_up` | كود الخصم خلص. | This promo code has been used up. |
  | `coupon_customer_limit` | استخدمت هالكود قبل. | You’ve already used this promo code. |
  | `coupon_not_for_package` | كود الخصم ما بيشمل هالباقة. | This promo code doesn’t cover this package. |
  | `coupon_not_for_payment_method` | كود الخصم ما بينفع مع الدفع بـ CliQ. | This promo code can’t be used with CliQ. |
  | `order_not_found` | ما لقينا هالطلب. | We couldn’t find this order. |

### Reuse rules

- **Reuse existing services; never duplicate business logic.** This includes `OtpService`, `PhoneNumberService`, `CliqCheckoutService`, `CliqOrderService`, `PackagePriceService`, `DiscountService`, `UserDeviceRecorder`, `CustomerOrderLinker`, `LegalConsent`, `LocationSuppliers` / `EsimPackage::fromSelectedSupplier()`, and the `Order` helpers.
- **If the logic lives only in a website controller,** move it into a service first in a **behaviour-preserving refactor task**: the website controller calls the new service, and the website tests pass unchanged. Then the mobile endpoint uses the same service. These tasks are marked 🔁.
- **One task = one endpoint, middleware, resource, service or refactor.**

### Deploy checklists

Every group ends with a deploy checklist and a staging smoke test. The curl examples use these shell variables:

```bash
BASE="https://<staging-host>/api/v1/mobile"
H=(-H "Accept: application/json" -H "X-Platform: android" -H "X-App-Version: 1.0.0" -H "Accept-Language: ar")
# After login:  AUTH=(-H "Authorization: Bearer $TOKEN")
```

---

## Group 1: Foundation and config

- [x] **B-1.1: Mobile route group and rate limiters**
  - **Files:** `routes/api/mobile.php`; `app/Providers/RouteServiceProvider.php` (register the file with prefix `api/v1/mobile` and the new `mobile` middleware group, plus the limiters `mobile`, `mobile-auth`, `mobile-register` and `mobile-checkout`; there's deliberately **no** per-phone `mobile-otp` limiter, see API.md §1.8); `app/Http/Kernel.php` (the `mobile` middleware group).
  - **Why a separate group:** routes inside `routes/api.php` get `throttle:api` (60/min). Its `tokenPrincipal()` only knows `api_token` values, so every Sanctum token would fall into a shared per-IP bucket. The mobile group uses `SubstituteBindings`, `SetLocale` (reused) and `throttle:mobile`.
  - Each limiter returns the mobile error envelope itself, with `error_code: too_many_requests` and `data.retry_after`. This is needed because `Handler` passes `HttpResponseException` responses through unchanged.
  - **API:** §1.8. **Migration / Composer:** none. **Depends on:** none.
  - **Done when:**
    - A test route in the group responds.
    - The 121st request in a minute gets 429 `too_many_requests` with `retry_after`.
    - The `/api/v1/*` website routes and their limits are unchanged (the existing suite passes).

- [x] **B-1.2: Mobile test helpers**
  - **Files:**
    - `tests/Feature/Mobile/MobileTestCase.php`: default mobile headers, `actingAsMobile($user)` (later Sanctum), and envelope assertions such as `assertMobileOk` and `assertMobileError($code, $status)`.
    - `tests/Concerns/BuildsMobileData.php`: builders for countries (country, region, global; with `supplier`), packages (eSIM Access data / `data_type 2` / `data_type 3`; Roamify data / `is_unlimited` / `requires_travel_date`), customers, and orders in every state from API.md §2.4, for both providers.
  - **API:** none. **Depends on:** B-1.1.
  - **Done when:** a smoke test uses each builder, and nothing outside `tests/` changes.

- [x] **B-1.3: Envelope helpers and the Money resource**
  - **Files:** `app/Support/Mobile/MobileResponse.php` (`ok`, `created` and `error($code, $status, $messageKey, $data = null, $errors = null)`), `app/Support/Mobile/MobileException.php` (carries `error_code`, HTTP status, message key and `data`), `app/Http/Resources/Mobile/MoneyResource.php`, and the message files `lang/ar/mobile.php` and `lang/en/mobile.php` (new files, so the website's `messages.php` isn't touched). They start with the messages for the common error codes in API.md §1.7; every later task adds its own keys.
  - **What they do:**
    - `data` is always an object; an empty result is `{}`, never `[]` or `null`.
    - `MoneyResource` turns a `PriceQuote` or a bcmath string into `{amount: float, currency}`.
  - **API:** §1.2, §1.3. **Depends on:** B-1.1.
  - **Done when:** unit tests cover the success and error envelopes, `data: {}` on empty results, and money with 0, 3 decimals and rounding as `PriceQuote::amount()` does.

- [x] **B-1.4: Mobile exception renderer**
  - **Files:** `app/Exceptions/Handler.php` (one branch at the top for `api/v1/mobile/*`, before the existing `api/*` branch), `app/Support/Mobile/MobileExceptionRenderer.php`.
  - **How each exception maps:**

    | Exception | Result |
    |---|---|
    | `MobileException` | Its own code |
    | `ValidationException` | 422 `validation_failed` with `errors` |
    | `AuthenticationException` | 401 `unauthenticated` |
    | Model or route not found | 404 `not_found` |
    | `ThrottleRequestsException` | 429 `too_many_requests` with `retry_after` |
    | Maintenance | 503 `maintenance` |
    | Anything else | 500 `server_error`, with no exception message, even in debug |

  - `HttpResponseException` still passes through unchanged.
  - **API:** §1.2, §1.7. **Depends on:** B-1.3.
  - **Done when:**
    - Each row has a test in ar and en.
    - The website's `api/*` error shapes are unchanged (the existing tests pass).

- [x] **B-1.5: Mobile config**
  - **Files:** `config/mobile.php` (`min_app_version.{ios,android}`, `latest_app_version.*`, `store_urls.*`, `features.card_payment`, `features.saved_cards`, all read from env with safe defaults: flags `false`, versions `1.0.0`).
  - **API:** §3.1, §7 (config). **Depends on:** none.
  - **Done when:** a config test confirms the defaults with no env set, and the flags come out as real booleans.

- [x] **B-1.6: `MobileClient` middleware**
  - **Files:** `app/Http/Middleware/MobileClient.php`; `app/Http/Kernel.php` (add it to the `mobile` group).
  - **What it does:**
    - Requires `X-Platform` to be `ios` or `android`, and `X-App-Version` to be valid semver; otherwise 422 `invalid_client`.
    - Returns 426 `update_required` when the version is below `config('mobile.min_app_version.<platform>')`.
    - **`GET /app-config` is exempt from both checks**, by route name: missing or invalid client headers don't give 422, and an old version doesn't give 426. The app needs it to learn `min_app_version` and the store URLs, and the B-1.7 smoke test calls it without client headers. Any headers that are present and valid are still stored (next point).
    - Stores the platform, version and `X-Device-Model` in request attributes, for B-3.3 and `UserDeviceRecorder`.
  - **API:** §1.1, §1.7. **Depends on:** B-1.4, B-1.5.
  - **Done when:** there are tests for a missing header, a bad version, equal / lower / higher versions, and `/app-config` being exempt from both checks: one with an old version (200, no 426) and **one with no client headers at all (200, no 422)**.

- [x] **B-1.7: `GET /app-config`**
  - **Files:** `app/Http/Controllers/Api/V1/Mobile/AppConfigController.php`, `app/Http/Resources/Mobile/AppConfigResource.php`, a route.
  - **What it returns:**
    - Versions, store URLs and features from `config/mobile.php`.
    - `legal` URLs from `config('app.frontend_url')` and the request language; the versions from `config/legal.php`.
    - `links.devices_url`: `{frontend_url}/{lang}/devices`, the website's device page, in the request language.
    - `support` from `Setting::getValue('contact.whatsapp_number')` and `contact.support_email`, with `whatsapp_url` built as `https://wa.me/{digits}`.
  - **Endpoint:** `GET /app-config` 🔓, API.md §3.1. **Depends on:** B-1.5, B-1.6.
  - **Done when:**
    - The shape matches §3.1.
    - Both flags are `false` by default and `true` when configured.
    - The legal URLs and `links.devices_url` follow `Accept-Language`.
    - It works without a token and with an old app version (no 426).
    - A missing WhatsApp setting gives `null` values, not an error.

**Flutter tasks that can switch to the real API after Group 1:** T-0.7 (interceptors: headers, 426), T-0.13 (app config, including `links.devices_url`), T-1.3 (Splash and update-required), T-1.13 (device-check web view).

**Deploy checklist, Group 1:**
- **Migrations:** none.
- **Composer:** `composer install --no-dev` (no new packages).
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Maintenance:** Use plain `php artisan down` (no `--render`), so the app receives the maintenance envelope.
- **Env keys** (names only):
  - `MOBILE_MIN_APP_VERSION_IOS`, `MOBILE_MIN_APP_VERSION_ANDROID`
  - `MOBILE_LATEST_APP_VERSION_IOS`, `MOBILE_LATEST_APP_VERSION_ANDROID`
  - `MOBILE_STORE_URL_IOS`, `MOBILE_STORE_URL_ANDROID`
  - `MOBILE_FEATURE_CARD_PAYMENT`, `MOBILE_FEATURE_SAVED_CARDS` (leave them unset or `false`)
- **Smoke test:**
  ```bash
  curl -s "${H[@]}" "$BASE/app-config"                                   # 200, features false
  curl -s -H "Accept: application/json" "$BASE/app-config"               # 200 (no client headers needed here)
  curl -s -H "Accept: application/json" "$BASE/home"                     # 422 invalid_client
  curl -s "${H[@]/1.0.0/0.0.1}" "$BASE/home"                             # 426 update_required (if min is above 0.0.1)
  curl -s "${H[@]}" "$BASE/nope"                                         # 404 not_found, mobile envelope
  ```

---

## Group 2: Catalogue (public, read-only)

- [x] **B-2.1: Purchasable-package query**
  - **Files:** `app/Support/Mobile/PurchasablePackages.php`.
  - **What it does:**
    - Applies one set of rules used by every catalogue and checkout task: `EsimPackage::fromSelectedSupplier()`, `is_active`, `data_type` not equal to 3, and `requires_travel_date = false`.
    - Prices the packages in bulk with `PackagePriceService::b2cList(store, ids, 'JOD')`, where the store is `CliqCheckoutService::store()` (the main store), and drops packages without a price.
    - Contains no pricing logic of its own.
  - **API:** §2.3 (purchasable rules). **Depends on:** B-1.2.
  - **Done when:** tests cover a daily package, an inactive one, one from the other supplier, a travel-date one and an unpriced one (all excluded); and that switching `countries.supplier` swaps the result.

- [x] **B-2.2: Package offers and value parsing**
  - **Files:** `app/Support/Mobile/PackageOffers.php` (expansion), `app/Support/Mobile/DataVolume.php` (parsing).
  - **What it does:**
    - Expands eSIM Access `data_type 2` packages into `StoreCheckoutService::UNLIMITED_DAYS` offers, each priced with `b2c()->times(days)`.
    - Keeps Roamify `is_unlimited` packages as one offer.
    - Parses `data_volume` and `fup_threshold` (`"5GB"`, `"500MB"`, `"1.5GB"`, `"Unlimited"`, `"-"`) into MB with base 1024.
    - Builds `daily_cap` with `period`: `"day"` for `data_type 2`, `null` for Roamify.
    - Maps `validity_starts` from `active_type`.
  - **API:** §2.3. **Depends on:** B-2.1.
  - **Done when:**
    - Unit tests cover each volume format, the 4 offers and their prices, the single Roamify offer, and `daily_cap` for both providers and for "no cap".
    - The parser is checked against `EsimPackageData::formatVolume` and `RoamifyPackageSyncService::formatMb` output.

- [x] **B-2.3: `PackageResource`**
  - **Files:** `app/Http/Resources/Mobile/PackageResource.php`.
  - **What it outputs:**
    - Every field in API.md §2.3: `offer_id`, `type`, `days`, `data_gb` / `data_mb`, `daily_cap`, `price`, `original_price`, `best_value` / `popular` (from `badge`), `speed`, `operators` (`operatorNames()`), `topup_supported`, `validity_starts` and `covered_countries_count`.
    - `original_price` comes from the same `DiscountService` call the price uses; it isn't recalculated.
  - **API:** §2.3. **Depends on:** B-2.2, B-1.3.
  - **Done when:** a snapshot-style test checks every key for a data, an eSIM Access unlimited and a Roamify unlimited offer, with `null`s present.

- [x] **B-2.4: Destinations and `DestinationResource`**
  - **Files:** `app/Support/Mobile/DestinationCatalog.php` (destinations of a type with at least one purchasable package, and their `from_price`), `app/Http/Resources/Mobile/DestinationResource.php`.
  - **Rules:**
    - `type`: `REGION` → `region`; a region is `global` when its `code` is in `config('mobile.global_region_codes')` (default `GL-139`; changed 2026-12-20, it no longer reads `esim_packages.region`); anything else is `country`.
    - `name` comes from `name_ar` / `name`.
    - `name_alt` is the name in the other language: `name` (English) for an `ar` request, `name_ar` for `en`; `null` when that column is empty. It's on every `DestinationResource`, wherever it's used (lists, `home.popular`, the 02/03 header, `covering_regions`). The app shows it as the second line of the 01.1 rows.
    - `flag_url` is built from `code` for countries.
    - `image_url` comes from `banner_image`.
    - `countries_count` is the size of `sub_locations`.
    - `is_popular` comes from `is_featured`.
    - Only countries whose `status` is active are included.
    - Package-to-location matching uses `Country::matchesPackage()`.
    - Caching is optional. If used, clear it on the same events as `LocationSuppliers::forget()`.
  - **API:** §2.2. **Depends on:** B-2.3.
  - **Done when:** tests cover each type, hiding a destination with only daily packages, `from_price` being the lowest offer, and the ar/en names (`name` and `name_alt` swap with the language).

- [x] **B-2.5: `GET /destinations`**
  - **Files:** `Mobile/DestinationController@index`, `Requests/Mobile/DestinationIndexRequest.php`, a route.
  - **Endpoint:** `GET /destinations?type=&search=` 🔓, API.md §3.3. **Depends on:** B-2.4.
  - **Done when:**
    - There are tests for each `type`.
    - `search` matches `name`, `name_ar` and `code`, case-insensitive.
    - A missing or invalid `type` gives 422 `validation_failed`.
    - `total` matches the item count.
    - The ordering is `sort`, then the localised name.

- [x] **B-2.6: `GET /destinations/{slug}`** 🔁
  - **Files:** `Mobile/DestinationController@show`, a route.
  - **Refactor first, if needed:** the "regions covering a country" logic lives in `PublicStoreController` (`buildCoveringGroups` / `packageCoversCountry`). If it can't be reused as it is, move it into `app/Support/CoveringRegions.php` and have `PublicStoreController` call it, with the website tests unchanged.
  - **What it returns:** `destination`, `covered_countries` (from `sub_locations`, names from `countries`), `packages` (the purchasable offers ordered by type, days and price), and `covering_regions`.
  - **Endpoint:** `GET /destinations/{slug}` 🔓, API.md §3.4. **Depends on:** B-2.5.
  - **Done when:** tests cover a country with `covering_regions`, a region with `covered_countries`, global, an unknown slug (404 `destination_not_found`), a hidden country (404), and that the prices equal the website quote for the same package in JOD.

- [x] **B-2.7: `GET /home`**
  - **Files:** `Mobile/HomeController`, `Resources/Mobile/BannerResource.php`, a route.
  - **What it returns:**
    - `banners`: `position = 'home'`, active, within their date window, ordered by `sort_order`. `image_url` is `mobile_image`, or `desktop_image` when that's empty.
    - Each banner's `link`: `{type, value, destination}`. For `package` links, the destination comes from the package's location. A package banner whose package isn't purchasable, or has no destination, is left out.
    - `popular`: featured countries, at most 10.
    - `tabs.*.count`.
  - **Endpoint:** `GET /home` 🔓, API.md §3.2. **Depends on:** B-2.4.
  - **Done when:** tests cover each `link_type` (including a valid package link and a dropped one), the date window, the popular limit and the tab counts.

- [x] **B-2.8: `GET /tutorials`**
  - **Files:** `Mobile/TutorialController`, `Resources/Mobile/TutorialResource.php`, a route.
  - **What it returns:**
    - Published tutorials for `platform` (from the query, defaulting to `X-Platform`) or `all`, for `stage` (default `install`), ordered by `sort_order`.
    - `title` and `body` in the request language.
    - When both phone languages exist, the one matching `phone_language`.
    - `youtube_id` may be `null`; the base branch made it nullable.
  - **Endpoint:** `GET /tutorials` 🔓, API.md §3.5. **Depends on:** B-1.7.
  - **Done when:** tests cover the platform default, `all`, an invalid `stage` (422), an unpublished tutorial (hidden), and the language choice.

**Flutter tasks that can switch to the real API after Group 2:** T-1.2 (catalogue repository), then T-1.7, T-1.8, T-1.11, T-1.12; T-1.5 (banner links); T-4.4 (tutorials repository).

**Deploy checklist, Group 2:**
- **Migrations:** none.
- **Composer:** `composer install --no-dev`.
- **Caches:** `php artisan config:cache`, `php artisan route:cache`. If B-2.4 adds caching, also run `php artisan cache:clear`.
- **Maintenance:** Use plain `php artisan down` (no `--render`), so the app receives the maintenance envelope.
- **Env keys:** none new.
- **Smoke test:**
  ```bash
  curl -s "${H[@]}" "$BASE/home"
  curl -s "${H[@]}" "$BASE/destinations?type=country&search=tur"
  curl -s "${H[@]}" "$BASE/destinations/turkey"            # packages: no data_type 3, prices {amount,currency}
  curl -s "${H[@]}" "$BASE/destinations/europe"            # covered_countries
  curl -s "${H[@]}" "$BASE/tutorials?stage=install"
  ```
  Compare one package price with the website's JOD price for the same package.

---

## Group 3: Mobile tokens and login

- [x] **B-3.1: Install Sanctum (token mode only)** *(C4)*
  - **Files:** `composer.json` / `composer.lock` (`laravel/sanctum:^3.3`); `config/sanctum.php` (published; `expiration = null`; `stateful` left as it is but unused); `app/Models/User.php` (`HasApiTokens`); `~/esim/CLAUDE.md` (update the Auth line: website auth stays custom, and the mobile API uses Sanctum personal access tokens).
  - **Don't:**
    - publish or run Sanctum's migration (`personal_access_tokens` is already in `database/migrations/` from the initial commit);
    - enable `EnsureFrontendRequestsAreStateful`.
  - **Composer:** adds `laravel/sanctum`. **Migration:** none new; confirm `personal_access_tokens` exists with `php artisan migrate:status`. **Depends on:** B-1.1.
  - **Done when:**
    - The whole existing suite passes.
    - A test shows that a Sanctum token is **not** accepted by `auth.customer`, `auth.agent` or `auth.admin`.
    - A website `api_token` isn't accepted by `auth:sanctum`.

- [x] **B-3.2: Extract the customer credential check** 🔁 *(C2)*
  - **Files:** `app/Services/Customer/CustomerLoginService.php` (new; `attempt(phone, countryCode, password): User|string` returning the user or a reason), `app/Http/Controllers/Api/V1/Auth/CustomerAuthController.php` (its login branch calls the service).
  - **What moves:** the existing rules: phone normalisation with `PhoneNumberService`, a non-customer or agent-linked phone → `phone_taken`, a wrong password or a non-active user → `invalid_credentials`. **No phone-verification check** (C2).
  - **One new reason, `suspended`:** a user with `status = suspended` **and the right password** gets `suspended`, not `invalid_credentials`. A wrong password gives `invalid_credentials` whatever the status, so the reason never reveals a suspended account to someone who doesn't know its password. Other non-active statuses stay `invalid_credentials`.
  - **Callers:**
    - The website controller maps `suspended` to the same response it gives today (`invalid_credentials` with the password field error), so **the website's behaviour doesn't change**.
    - The mobile login (B-3.6) maps it to 403 `account_suspended`.
  - **Depends on:** B-1.2.
  - **Done when:**
    - `tests/Feature/Auth/CustomerAuthStartTest.php` and the other `Customer*` auth tests pass unchanged, including the suspended case on the website.
    - The service has its own unit tests, covering: success, wrong password, unknown phone, non-customer or agent-linked phone (`phone_taken`), **a suspended user with the right password (`suspended`)**, a suspended user with a wrong password (`invalid_credentials`), and another non-active status (`invalid_credentials`).

- [x] **B-3.3: `auth.mobile` middleware and token service**
  - **Files:**
    - `app/Http/Middleware/AuthenticateMobileCustomer.php` (alias `auth.mobile`): runs the Sanctum guard, then requires `role = customer` and no linked agent, otherwise 401 `unauthenticated`. A user with `status = suspended` gives **403 `account_suspended`** (API.md §1.6, the same code as login), and any other non-active status gives 401. The `deleted_at` check isn't here yet: B-5.1 adds the column and the check together.
    - `app/Support/Mobile/MobileTokens.php`: `issue(user, deviceName, platform)` creates the token and prunes to the 5 most recently used; plus `revokeCurrent`, `revokeOthers` and `revokeAll`.
    - Register the middleware with the same priority as the other auth middleware, before `SubstituteBindings`, as CLAUDE.md requires.
  - **API:** §1.6. **Depends on:** B-3.1.
  - **Done when:** tests cover a missing, invalid or revoked token (401), a suspended user (403), an agent-linked user (401), the 6th token pruning the least recently used, and the revoke variants.

- [x] **B-3.4: `MobileOrderStatus`**
  - **Files:** `app/Support/Mobile/MobileOrderStatus.php`, `tests/Unit/Mobile/MobileOrderStatusTest.php`.
  - **What it does:** `of(Order)`, `cancelReason(Order)` and `scopeTo(Builder, array $statuses)`, exactly as in API.md §2.4: the rule order, `cancelled` / `failed` / `awaiting_payment` / `processing` / `expired` / `active` / `ready`, with `isExpired()` including `provider_expired_at`.
  - **API:** §2.4. **Depends on:** B-1.2.
  - **Done when:**
    - A data provider covers every combination of columns, for both providers.
    - For each case, `of()` and `scopeTo()` agree: the order is found by `scopeTo([of(order)])` and by no other status.
    - Built here because `GET /auth/me` needs it; Groups 5 and 6 reuse it.

- [x] **B-3.5: `UserResource`**
  - **Files:** `app/Http/Resources/Mobile/UserResource.php`.
  - **What it outputs:** `id`, `name`, `initials` (the first letters of the first and last name parts, upper case: `عبد` + the next word is one part and a leading `ال` is skipped, as in API.md §2.1; changed 2026-12-16), `email` (may be `null`), `phone`, `phone_verified`, `locale`, `created_at`.
  - **API:** §2.1. **Depends on:** B-1.3.
  - **Done when:** tests cover Latin and Arabic names, a one-word name, and a `null` email.

- [x] **B-3.6: `POST /auth/login`** *(C2)*
  - **Files:** `Mobile/Auth/LoginController`, `Requests/Mobile/LoginRequest.php`, a route with `throttle:mobile-auth`.
  - **What it does:**
    - Uses `CustomerLoginService` (B-3.2), and maps its reasons: `suspended` → 403 `account_suspended`; `invalid_credentials` and `phone_taken` → `invalid_credentials` (see below). A `suspended` result doesn't issue a token and doesn't count as a lockout failure.
    - Applies a lockout of 5 failures per phone + IP for 15 minutes, giving 429 `too_many_attempts` with `data.retry_after`. It can reuse the website's `customer-login` limiter key format.
    - **Also caps failures per phone across all IPs** (approved 2026-12-16): 10 failures per phone in 15 minutes, same 429 `too_many_attempts` with `retry_after` (the later of the two locks). A success clears both counts.
    - On success: issues a token with `MobileTokens::issue`, records the device with `UserDeviceRecorder` (`EVENT_LOGIN`), and fills `locale` if it's empty.
    - **Doesn't** touch `users.api_token`, so the website session is unaffected.
  - **Endpoint:** `POST /auth/login`, API.md §4.4. **Depends on:** B-3.2, B-3.3, B-3.5.
  - **Done when:**
    - Tests cover login with E.164 and with local digits.
    - A wrong password and an unknown phone give the same `invalid_credentials`.
    - An agent-linked phone gives `invalid_credentials`. It doesn't return `phone_taken`, because that would reveal the account.
    - A suspended user with the right password gets 403 `account_suspended` and no token; with a wrong password, `invalid_credentials`.
    - The 6th failure gives `too_many_attempts`; so does the 11th failure for one phone spread over several IPs.
    - 422 for missing fields.
    - The website token still works afterwards.

- [x] **B-3.7: `POST /auth/logout` and `GET /auth/me`**
  - **Files:** `Mobile/Auth/SessionController` (`logout`, `me`), routes behind `auth.mobile`.
  - **What it does:**
    - `logout` revokes the current token only.
    - `me` returns `user` and `esims.{total, awaiting_payment}`, counted with `MobileOrderStatus::scopeTo()` over the same orders as `GET /esims` (excluding unpaid card checkouts).
  - **Endpoints:** `POST /auth/logout`, `GET /auth/me` 🔒, API.md §4.6, §4.7. **Depends on:** B-3.4, B-3.6.
  - **Done when:** tests cover guest → 401, logout invalidating only that token, and the counts with orders in several states.

**Flutter tasks that can switch to the real API after Group 3:** T-0.11 (session), T-2.2 (the `login`, `logout` and `me` methods only), T-2.3 (session restore), T-2.5 (Login), T-2.13 (01a header), T-5.2 (Profile header and logout), and the 403 `account_suspended` sign-out (T-0.7, T-0.11).

**Deploy checklist, Group 3:**
- **Migrations:** run `php artisan migrate:status` and confirm `2019_12_14_000001_create_personal_access_tokens_table` has run. If it hasn't, `php artisan migrate` creates the table; no other migration is pending in this group.
- **Composer:** `composer install --no-dev` (installs `laravel/sanctum`).
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Maintenance:** Use plain `php artisan down` (no `--render`), so the app receives the maintenance envelope.
- **Env keys:** none needed. `SANCTUM_STATEFUL_DOMAINS` isn't used.
- **Smoke test** (with a verified test customer):
  ```bash
  TOKEN=$(curl -s "${H[@]}" -X POST "$BASE/auth/login" \
    -d phone=7XXXXXXXX -d country_code=JO -d password='<test-password>' -d device_name=smoke | jq -r .data.token)
  AUTH=(-H "Authorization: Bearer $TOKEN")
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/auth/me"                 # 200, user + esims
  curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/auth/logout"     # 200
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/auth/me"                 # 401 unauthenticated
  ```
  Log in on the website with the same customer, and confirm it still works.

---

## Group 4: Registration and OTP *(follows C1 and C3)*

- [x] **B-4.1: Extract customer creation** 🔁 *(C1)*
  - **Files:** `app/Services/Customer/CustomerRegistrationService.php` (new; `availability(phone, email)` and `create(data, phone, region, otpChannel, source)`), `CustomerAuthController` (its `verifyOtp` / `createCustomer` / email-taken checks call the service).
  - **What moves, unchanged:**
    - the email-taken and phone-taken checks, including agent-linked phones;
    - `User::create` with `LegalConsent::acceptanceAttributes()`;
    - `markPhoneVerified($channel)`;
    - deleting the `phone_otps` row;
    - `CustomerOrderLinker::linkExistingOrders()`, which links unlinked agent orders (`buyer_type = agent`, `customer_user_id` null) with the same `phone_normalized`;
    - the unique-constraint backstop.
  - **What stays in each caller:** token handling. The website keeps setting `api_token`; mobile issues a Sanctum token. The new `source` parameter sets `signup_source` (`mobile` from the app; the website value is whatever it sets today).
  - **Depends on:** B-3.2.
  - **Done when:** every `tests/Feature/Auth/Customer*` test passes unchanged, and the service has unit tests, including agent-order linking (an unlinked agent order for the phone is linked; an order that already has a customer, a B2C order, and an order for another phone are not).

- [x] **B-4.2: Extract the reset-token steps** 🔁
  - **Files:** `app/Services/Customer/CustomerPasswordResetService.php` (new; `issueToken(phone)` after a successful OTP verify, and `consume(phone, token, newPassword)`), `CustomerPasswordController` (calls the service).
  - **What moves, unchanged:** the 60-character token hashed with `Hash::make` into `phone_otps.reset_token_hash`, the `RESET_TOKEN_TTL_MINUTES` check, setting the password, clearing `api_token`, `markPhoneVerified`, and deleting the OTP row.
  - **Depends on:** B-1.2.
  - **Done when:** `CustomerForgotPasswordTest` and the related tests pass unchanged, and the service has unit tests (an expired token, a reused token).

- [x] **B-4.3: OTP result mapping**
  - **Files:** `app/Support/Mobile/MobileOtpErrors.php`.
  - **What it does:**
    - Turns `OtpService` results into `MobileException`s: `otp_cooldown` (429, `data.resend_cooldown` from `retry_after`, `blocked_until: null`), `otp_blocked` (429, `data.resend_cooldown: null`, `blocked_until`), `otp_invalid` (422, `attempts_remaining`), `otp_expired` (422), `otp_max_attempts` (429), `otp_not_found` (404).
    - Builds the success payload `{phone, channel, expires_in, resend_cooldown, sends_remaining, blocked_until: null}`.
  - It doesn't reuse `HandlesOtpErrors` directly, because the mobile field names and statuses differ. It only maps; the rules stay in `OtpService`.
  - **API:** §4.2, §4.3. **Depends on:** B-1.3.
  - **Done when:** unit tests cover each code in both languages.

- [x] **B-4.4: `POST /auth/register`** *(C1)*
  - **Files:** `Mobile/Auth/RegisterController`, `Requests/Mobile/RegisterRequest.php` (rules from API.md §4.1 plus `LegalConsent::rules()` adapted to the single `accept_terms`), a route with `throttle:mobile-auth` and `throttle:mobile-register`.
  - **What it does:** validates the fields and calls `CustomerRegistrationService::availability()`. **It writes nothing.** It returns 200 with `{phone, whatsapp_available}`.
  - **Endpoint:** `POST /auth/register`, API.md §4.1 (as changed by C1). **Depends on:** B-4.1, B-4.3.
  - **Done when:** tests cover 200 with no user row created, `phone_taken`, `email_taken`, an agent-linked phone (`phone_taken`), 422 for each field rule, and the 6th call in an hour giving 429.

- [x] **B-4.5: `POST /auth/otp/send`** *(C1)*
  - **Files:** `Mobile/Auth/OtpController@send`, `Requests/Mobile/OtpSendRequest.php`, a route with `throttle:mobile-auth` only. No per-phone limiter: `OtpService`'s cooldown and block are the only per-phone rules, so the app always gets `otp_cooldown` / `otp_blocked` with their timings (API.md §1.8).
  - **What it does:**
    - `purpose=register`: the phone must **not** belong to any user, otherwise `phone_taken`.
    - `purpose=reset`: the phone must belong to an active, verified-or-legacy customer with no linked agent. **An unknown phone gets 200 with the same body, and nothing is sent.**
    - Calls `OtpService::sendInitial()` with `channel` (WhatsApp falls back to SMS inside the service).
    - Maps the result through B-4.3.
  - **Endpoint:** `POST /auth/otp/send`, API.md §4.2. **Depends on:** B-4.3, B-4.4.
  - **Done when:**
    - Tests use `Queue::fake()` / `Bus::fake()` for the SMS and WhatsApp jobs.
    - They cover a send for each purpose, a second send within 60 seconds giving `otp_cooldown` with `resend_cooldown` (not a generic `too_many_requests`), the block after 4 sends with `blocked_until`, an unknown phone for reset (200 and no job dispatched), a registered phone for register (`phone_taken`), and WhatsApp unavailable (`channel = sms`).

- [x] **B-4.6: `POST /auth/otp/verify`, purpose `register`** *(C1)*
  - **Files:** `Mobile/Auth/OtpController@verify`, `Requests/Mobile/OtpVerifyRequest.php` (for `register`, the request also carries `name`, `email`, `password`, `password_confirmation` and `accept_terms`, validated as in B-4.4).
  - **What it does:**
    - Checks the email before the code, so a taken email doesn't use up an attempt (the same order as the website).
    - Runs `OtpService::verify()`, then `CustomerRegistrationService::create(..., source: 'mobile')`.
    - Issues a token and records the device.
    - Returns 201 `{token, user}`.
  - **Endpoint:** `POST /auth/otp/verify`, API.md §4.3. **Depends on:** B-4.5, B-3.3.
  - **Done when:**
    - Tests cover a user created as verified with `signup_source = mobile` and the terms and privacy versions.
    - An unlinked agent order for that phone is linked to the new account.
    - Errors: `otp_invalid` with `attempts_remaining`, `otp_expired`, `otp_max_attempts`, `otp_not_found`, `email_taken`, and the phone taken in between (`phone_taken`).

- [x] **B-4.7: `POST /auth/otp/verify`, purpose `reset`**
  - **Files:** `Mobile/Auth/OtpController@verify` (the reset branch).
  - **What it does:** runs `OtpService::verify()`, then `CustomerPasswordResetService::issueToken()`, and returns `{reset_token, expires_in}`. `expires_in` is the service's TTL in seconds.
  - **Endpoint:** `POST /auth/otp/verify`, API.md §4.3. **Depends on:** B-4.2, B-4.6.
  - **Done when:** tests cover a valid code (token returned), a wrong code, and that there's no reset token for a phone with no account.

- [x] **B-4.8: `POST /auth/reset-password`** *(C3)*
  - **Files:** `Mobile/Auth/ResetPasswordController`, `Requests/Mobile/ResetPasswordRequest.php`, a route with `throttle:mobile-auth`.
  - **What it does:**
    - Calls `CustomerPasswordResetService::consume()`, which already clears `users.api_token` (C3).
    - Then calls `MobileTokens::revokeAll()`, issues a new token, and returns `{token, user}`.
  - **Endpoint:** `POST /auth/reset-password`, API.md §4.5. **Depends on:** B-4.7.
  - **Done when:** tests cover a new password that works, the old one failing, every earlier mobile token being revoked, the website `api_token` being cleared, `invalid_reset_token` for wrong / used / expired tokens, and 422 rules.

**Flutter tasks that can switch to the real API after Group 4:** T-2.2 (all methods), T-2.6 (Sign up), T-2.8 (OTP sheet), T-2.9 (Verify), T-2.10 (Forgot), T-2.11 (New password).

**Deploy checklist, Group 4:**
- **Migrations:** none.
- **Composer:** `composer install --no-dev`.
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Maintenance:** Use plain `php artisan down` (no `--render`), so the app receives the maintenance envelope.
- **Env keys:** none new. The SMS and WhatsApp credentials are already in `settings`.
- **Queue:** the queue workers (Supervisor) must be running, because the OTP SMS and WhatsApp messages are queued jobs. Run `php artisan queue:restart` after deploying.
- **Smoke test** (use a staging phone you control):
  ```bash
  curl -s "${H[@]}" -X POST "$BASE/auth/register" -d name='Smoke Test' -d email=smoke@example.com \
    -d phone=7XXXXXXXX -d password='<pw>' -d password_confirmation='<pw>' -d accept_terms=1     # 200, no user yet
  curl -s "${H[@]}" -X POST "$BASE/auth/otp/send" -d phone=7XXXXXXXX -d purpose=register -d channel=sms
  curl -s "${H[@]}" -X POST "$BASE/auth/otp/send" -d phone=7XXXXXXXX -d purpose=register -d channel=sms   # 429 otp_cooldown
  curl -s "${H[@]}" -X POST "$BASE/auth/otp/verify" -d phone=7XXXXXXXX -d purpose=register -d code=<code> \
    -d name='Smoke Test' -d email=smoke@example.com -d password='<pw>' -d password_confirmation='<pw>' -d accept_terms=1   # 201 token
  curl -s "${H[@]}" -X POST "$BASE/auth/otp/send" -d phone=790000001 -d purpose=reset -d channel=sms     # 200 (unknown phone, nothing sent)
  ```

---

## Group 5: Account

- [x] **B-5.1: Migration `users.deleted_at`**
  - **Files:** `database/migrations/<date>_add_deleted_at_to_users_table.php`; `app/Models/User.php` (cast only); `AuthenticateMobileCustomer` (add the `deleted_at` check left out of B-3.3: a deleted user gives 401). Login needs no change, because deletion clears the phone, so a deleted user can't be found.
  - **Don't add the `SoftDeletes` trait.** It would change every `User` query on the website, such as the admin lists. The column is checked explicitly by `auth.mobile` and the login service. On the website, a deleted user can't sign in anyway, because their `api_token` and phone are cleared.
  - **Migration:** adds `users.deleted_at` (nullable timestamp, indexed). It can be rolled back. **Depends on:** B-3.3.
  - **Done when:** the migration runs up and down on `laravel_test`, the existing suite passes, and a user with `deleted_at` set gets 401 on mobile.

- [x] **B-5.2: Extract the password change** 🔁
  - **Files:** `app/Services/Customer/CustomerPasswordService.php` (new; `change(user, current, new)` checks the current password and sets the new one, throwing or returning `wrong_password`), `Customer/ProfileController@changePassword` (calls the service and keeps rotating `api_token` as it does today).
  - **Depends on:** B-1.2.
  - **Done when:** `CustomerChangePasswordTest` passes unchanged, and the service has unit tests.

- [x] **B-5.3: Wrong-password limiter**
  - **Files:** `RouteServiceProvider` (a `mobile-password` limiter: 5 wrong passwords per user per 15 minutes, giving 429 `too_many_attempts` with `retry_after`), `app/Support/Mobile/PasswordAttempts.php` (counts only **wrong** attempts, with `RateLimiter::hit`; a correct password clears it).
  - **API:** §5.1, §5.2, §5.4 (shared limit). **Depends on:** B-3.3.
  - **Done when:** tests show that wrong attempts from profile, password change and delete all share one counter, the 6th gives 429, and a correct password clears it.

- [x] **B-5.4: `PATCH /profile`**
  - **Files:** `Mobile/Account/ProfileController@update`, `Requests/Mobile/UpdateProfileRequest.php`.
  - **What it does:** updates `name` and `email`. `current_password` is required **only when `email` changes**, checked through `PasswordAttempts`. The email must not belong to **any other user**, verified or not: the same check as sign-up, through `CustomerRegistrationService::availability()` (B-4.1). The phone can't be changed. Returns `{user}`.
  - **Endpoint:** `PATCH /profile` 🔒, API.md §5.1. **Depends on:** B-5.3, B-3.5, B-4.1.
  - **Done when:** tests cover a name-only change (no password needed), an email change without a password (422), a wrong password (403 `wrong_password`), `email_taken` (409) for an email held by a verified and by an unverified user, keeping the user's own email (no error), a guest (401), and 429 after 5 wrong attempts.

- [x] **B-5.5: `PUT /profile/password`** *(C3)*
  - **Files:** `Mobile/Account/PasswordController`, `Requests/Mobile/ChangePasswordRequest.php`.
  - **What it does:** calls `CustomerPasswordService::change()`. A new password equal to the current one gives 422 `password_unchanged`. Then `MobileTokens::revokeOthers()` runs, and `users.api_token` is set to `null` so website sessions end (C3).
  - **Endpoint:** `PUT /profile/password` 🔒, API.md §5.2. **Depends on:** B-5.2, B-5.3.
  - **Done when:** tests cover the current token still working, other tokens revoked, the website token cleared, `wrong_password`, `password_unchanged`, 422 rules, and 401 for a guest.

- [x] **B-5.6: `PATCH /settings`**
  - **Files:** `Mobile/Account/SettingsController`, `Requests/Mobile/UpdateSettingsRequest.php`.
  - **What it does:** sets `users.locale` (`ar` or `en`) and returns `{user}`.
  - **Endpoint:** `PATCH /settings` 🔒, API.md §5.3. **Depends on:** B-3.5.
  - **Done when:** tests cover both locales, an invalid value (422) and a guest (401).

- [x] **B-5.7: `POST /account/delete`**
  - **Files:** `app/Services/Customer/CustomerAccountDeletion.php` (new), `Mobile/Account/DeleteAccountController`, `Requests/Mobile/DeleteAccountRequest.php`.
  - **What it does, in order:**
    1. Checks the password, through `PasswordAttempts`.
    2. Checks for open orders with **`MobileOrderStatus::scopeTo(['awaiting_payment', 'processing'])`**. If there are any, returns 409 `account_has_open_orders` with the ar/en message from API.md §5.4 and `data.open_orders` (`id`, `order_number`, `status`).
    3. In one transaction:
       - revokes all Sanctum tokens;
       - sets `api_token = null`;
       - anonymises the user: `name = 'Deleted user'`, `email`, `phone` and `phone_normalized` set to `null`, a random password, and `deleted_at = now()`;
       - deletes the `phone_otps` row.
    4. Orders are kept untouched.
  - **Endpoint:** `POST /account/delete` 🔒, API.md §5.4. **Depends on:** B-5.1, B-5.3, B-3.4.
  - **Done when:** tests cover:
    - a wrong password checked first (403);
    - open orders: 409 with the list, in ar and en;
    - a successful deletion: tokens gone, the website token cleared, the row anonymised, orders unchanged;
    - the same phone and email able to register again (Group 4 flow);
    - 401 afterwards with the old token.

**Flutter tasks that can switch to the real API after Group 5:** T-5.1 (account repository), then T-5.3 (Delete account), T-5.4 (Language), T-5.5 (Edit account), T-5.6 (Change password).

**Deploy checklist, Group 5:**
- **Back up the database first.** This group has a migration.
- **Migrations:** `php artisan migrate`, which adds `users.deleted_at`.
- **Composer:** `composer install --no-dev`.
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Maintenance:** Use plain `php artisan down` (no `--render`), so the app receives the maintenance envelope.
- **Env keys:** none new.
- **Smoke test** (with `$TOKEN` from a test customer):
  ```bash
  curl -s "${H[@]}" "${AUTH[@]}" -X PATCH "$BASE/profile" -d name='Smoke Renamed'
  curl -s "${H[@]}" "${AUTH[@]}" -X PATCH "$BASE/settings" -d locale=en
  curl -s "${H[@]}" "${AUTH[@]}" -X PUT "$BASE/profile/password" -d current_password='<pw>' -d password='<pw>' -d password_confirmation='<pw>'   # 422 password_unchanged
  curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/account/delete" -d current_password='<pw>'   # use a throwaway customer
  ```

---

## Group 6: Orders, read side

- [x] **B-6.1: Order package and destination**
  - **Files:** `app/Support/Mobile/OrderPackage.php`.
  - **What it does:**
    - Builds the order's `package` block from `orders.package_snapshot`, falling back to `esimPackage`.
    - `days` is `period_num` for `data_type 2`, and `duration` for everything else, including Roamify unlimited.
    - Reuses B-2.2 for data and `daily_cap`.
    - Finds the destination from the snapshot's `country` / `location_code` with `Country::matchesPackage()`.
  - **API:** §2.4 (`package`). **Depends on:** B-2.2, B-2.4.
  - **Done when:** tests cover snapshots from both providers, a missing snapshot, and a region order.

- [x] **B-6.2: `EsimResource` (install and usage)**
  - **Files:** `app/Http/Resources/Mobile/EsimResource.php`.
  - **What it outputs:**
    - `iccid`, `activated_at`.
    - `expires_at`: **`null` before activation**, `Order::expiresAt()` after.
    - `install`: `lpa` (`lpaActivationCode()`), the iOS and Android URLs (`installUrls()`, which already handles Roamify one-tap links), `qr_image_url` (`qr_code_url`), `share_url` (`installLink()`), and `available`.
    - `usage`: `null` until `data_usage_bytes` is set; otherwise `used_bytes`, `total_bytes`, `remaining_bytes`, `unlimited` (the same rule as `usage_unlimited` in `Customer/OrderController`, extended to `data_type 2`), and `updated_at`.
  - **API:** §2.4 (`esim`). **Depends on:** B-1.3.
  - **Done when:**
    - Tests cover eSIM Access and Roamify orders.
    - Roamify one-tap links are used only when both are https.
    - `install.available` is `false` without an LPA.
    - Usage is tested for data, unlimited (`total_bytes = null`) and no reading.
    - `expires_at` is `null` before activation.

- [x] **B-6.3: `OrderResource`**
  - **Files:** `app/Http/Resources/Mobile/OrderResource.php`.
  - **What it outputs:**
    - `status` and `cancel_reason` from **`MobileOrderStatus`** (B-3.4), never re-implemented.
    - `payment_method`: `cliq` when `isCliq()`.
    - `price` from `display_price` / `display_currency`, never `orders.price`.
    - `discount`: `null` when `discount_snapshot` is `null` or has no `display`; otherwise `coupon_code` (from `orders.coupon_id` → `coupons.code`, falling back to the snapshot's `coupon.code`, else `null`) and `original`, `package_discount`, `coupon_discount` (`0` when the key is missing) and `payment_discount` from `discount_snapshot.display`, as `{amount, currency}` with the snapshot's `currency` (API.md §2.4). Load the `coupon` relation eagerly in B-6.4.
    - `paid_at`.
    - `package` from B-6.1.
    - `cliq`: `payment_ref`, `alias` (`CliqCheckoutService::alias()`), `amount`, `status`; `null` for non-CliQ orders.
    - `esim` from B-6.2 when `status = success`, otherwise `null`.
  - **API:** §2.4. **Depends on:** B-3.4, B-6.1, B-6.2.
  - **Done when:**
    - A key-by-key test passes for each status fixture from B-1.2, and `orders.price` (USD) never appears.
    - `discount` is tested for: an undiscounted order (`null`); an order with a package discount only (`coupon_code = null`); an order with an applied coupon (`coupon_code` set, `package_discount = 0`); a snapshot without `coupon_discount` (gives `0`); and a deleted coupon row (code from the snapshot). In each discounted case, `original` minus the three discounts equals `price`.
    - The order builders in B-1.2 can create orders with a `discount_snapshot` and `coupon_id`, the way `CliqCheckoutService::start()` writes them.

- [x] **B-6.4: `GET /esims`**
  - **Files:** `Mobile/EsimController@index`, `Requests/Mobile/EsimIndexRequest.php`.
  - **What it does:** returns orders where `customer_user_id` is the current user, using `Order::scopeExcludingUnpaidCardCheckouts`, with an optional `status` filter through `MobileOrderStatus::scopeTo()`, newest first, paginated (`per_page` up to 50, with `has_more`). It loads relations eagerly to avoid N+1 queries.
  - **Endpoint:** `GET /esims` 🔒, API.md §6.4. **Depends on:** B-6.3.
  - **Done when:** tests cover pagination, each `status` filter, another user's orders being hidden, unpaid card checkouts being hidden, an invalid `status` (422), a guest (401), and the query count staying flat as orders grow (including orders with coupons).

- [x] **B-6.5: `GET /esims/{id}`**
  - **Files:** `Mobile/EsimController@show`.
  - **What it does:** returns `{order}`. It gives 404 `order_not_found` for an unknown id or another user's order. Auth runs before route-model binding, as CLAUDE.md requires.
  - **Endpoint:** `GET /esims/{id}` 🔒, API.md §6.5. **Depends on:** B-6.4.
  - **Done when:** tests cover the owner (200), another user (404), unknown (404), a guest (401, not 404), and one order in each state.

**Flutter tasks that can switch to the real API after Group 6:** T-3.3 (orders repository), then T-4.2 (orders list), T-4.3, T-4.5, T-4.6 (details including usage), T-3.9 (polling on 06, using orders created by the website or admins), and T-3.10.

**Deploy checklist, Group 6:**
- **Migrations:** none.
- **Composer:** `composer install --no-dev`.
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Maintenance:** Use plain `php artisan down` (no `--render`), so the app receives the maintenance envelope.
- **Env keys:** none new. Check that `APP_FRONTEND_URL` (or whatever key `config('app.frontend_url')` reads) is set, because `share_url` and the legal URLs use it.
- **Smoke test** (with a customer who has a delivered order, from both providers if possible):
  ```bash
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/esims?per_page=5"
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/esims?status=active"
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/esims/<id>"                 # esim.install + usage
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/esims/<other-user-id>"      # 404 order_not_found
  ```

---

## Group 7: CliQ checkout

- [x] **B-7.1: Extract the checkout quote, with coupons** 🔁
  - **Re-checked against `43d52b4`:** after PR #146, the quote logic lives inline in `Customer\CheckoutController@quote` and now handles coupons: `Coupon::normalizeCode()`, `CouponService::validate()` per method, then `DiscountService::forQuote($agent, $package, $quote, $days, $method, $coupon)`, whose `display` block has `original`, `package_discount`, `payment_discount`, `coupon_discount` and `final`, plus a `coupon` block (`applied`, `reason`, `reduced_by_floor`, `percentage`). The main store comes from `CustomerCheckoutService::mainStore()`. There's no service to reuse yet, so the extraction is still needed, and it must now include the coupon part.
  - **Files:** `app/Services/Payments/CheckoutQuoteService.php` (new; `forMethod(User $customer, EsimPackage $package, ?int $days, string $method, string $currencyCode, ?string $couponCode): array` returns the priced `PriceQuote`, the `display` breakdown, the payment-discount info and the coupon state `{applied, reason, reduced_by_floor, percentage}` or `null` when no code was given), `Customer/CheckoutController@quote` (calls the service once per method; its response stays byte-for-byte the same).
  - **What moves, unchanged:** `PackagePriceService::b2c()->times(days)`, coupon validation (`validate()` returning a reason string or a `Coupon`), `DiscountService::forQuote()` with the coupon, `coupon_discount = 0.00` when the code isn't usable, and the `payment_discount_info` block.
  - **Depends on:** B-1.2.
  - **Done when:** the website quote, checkout, discount and coupon tests pass unchanged (`CheckoutQuotePackageTest`, `CheckoutQuoteTopUpFlagTest`, `CustomerCheckoutTest`, `CustomerOrderDiscountTest`, `B2cDiscountTest`, `B2cDiscountQaTest`, `CouponCheckoutTest`, `CouponTest`), and the service has unit tests for no code, an applied coupon, a coupon beaten by the package discount, and each `CouponService` reason.

- [x] **B-7.2: `GET /checkout/options`**
  - **Files:** `Mobile/CheckoutController@options`, `Requests/Mobile/CheckoutOptionsRequest.php` (`package_id`, `days` optional `in:3,7,14,30`, `coupon_code` optional string max 50), `Resources/Mobile/CheckoutOptionsResource.php`.
  - **What it does:**
    - Finds the package through `PurchasablePackages` (B-2.1). Anything else gives 404 `package_not_found`, including daily, travel-date and other-supplier packages.
    - Uses `days` only for `data_type 2`, where a missing or invalid value gives 422 `days_required`; ignores it for every other package (the app always sends it).
    - Lists only `cliq` in `methods`: `available` / `unavailable_reason` from `CliqCheckoutService::unavailableReason()`; `original`, `package_discount`, `coupon_discount`, `payment_discount`, `payment_discount_percent`, `total` and `coupon` from `CheckoutQuoteService::forMethod(..., 'cliq', 'JOD', $couponCode)`, as `{amount, currency}`.
    - An unusable or non-winning coupon never fails the request: 200 with `coupon.applied = false` and the reason (API.md §6.1).
    - Adds the `package` offer, the top-level `coupon: {code}` (or `null`), and `contact: {phone}`. **No email.**
    - **The response must include `destination: {slug, type, name, name_alt, flag_url}`** (API.md §6.1): the package's `countries` row with the same values as the §2.2 `Destination` fields, `name` in the request's language. The app's order summary reads the name and flag from it; without it the app can only fall back to its `slug` query parameter or the package name.
    - Adds ar/en messages for every coupon reason to `lang/*/mobile.php`, including the three non-error ones (`coupon_package_offer_better`, `coupon_no_saving`, `coupon_below_minimum_price`) that the website has no message for.
  - **Endpoint:** `GET /checkout/options` 🔒, API.md §6.1. **Depends on:** B-7.1, B-2.3.
  - **Done when:** tests cover:
    - each `unavailable_reason`: a phone outside Jordan, a Jordan package, `cliq_disabled`, the daily limit, a missing alias;
    - `days_required`; a Roamify unlimited package and a data package ignoring `days`;
    - 404 `package_not_found` for a daily, travel-date or other-supplier package;
    - `total` equal to the website quote's CliQ `final` for the same input, with and without a coupon;
    - a coupon that applies, one beaten by the package discount, and each `CouponService` reason, all as 200;
    - no `email` key in `contact`;
    - `destination` present with `slug`, `type`, `name`, `name_alt` and `flag_url` (`null` for a region), `name` following the request language;
    - a guest (401).

- [x] **B-7.3: `POST /orders` (CliQ, with coupon)**
  - **Re-checked against `43d52b4`:** `CliqCheckoutService::start()` now takes `(User $customer, int $packageId, ?int $days, ?string $ip, ?string $locale, ?string $couponCode)`. It validates the coupon with `CouponService::forCheckout()` (throws `CheckoutUnavailableException` with the coupon reason), prices with `forQuote(..., 'cliq', $coupon)`, drops the coupon when it doesn't win, stores `discount_snapshot` and `coupon_id`, and calls `CouponService::reserve()` inside the order transaction. The website's `Customer\CheckoutController@cliq` maps coupon reasons to 422 with `CouponService::isCheckoutReason()`.
  - **Files:** `Mobile/OrderController@store`, `Requests/Mobile/CreateOrderRequest.php` (`package_id`, `days`, `payment_method` `in:cliq`, `coupon_code` optional string max 50), a route with `throttle:mobile-checkout`.
  - **What it does:**
    - Checks the package through `PurchasablePackages`, which gives 404 for daily, travel-date and other-supplier packages before the service is called.
    - Calls `CliqCheckoutService::start($user, $packageId, $days, $ip, $locale, $couponCode)`, with `$locale` from `Accept-Language`.
    - Maps `CheckoutUnavailableException` reasons to the codes and statuses in API.md §6.2: coupon reasons (`CouponService::isCheckoutReason()`) → 422 with the reason as `error_code`; `cliq_daily_limit` → 429; `currency_unavailable` → 503; `package_not_found` → 404; `days_required` → 422; the other CliQ reasons → 409.
    - Returns 201 `{order}` through `OrderResource`.
  - **Endpoint:** `POST /orders` 🔒, API.md §6.2. **Depends on:** B-7.2, B-6.3.
  - **Done when:** tests cover:
    - an order created with `customer_status = pending`, `payment_ref`, `display_price` equal to the options `total`, and `orders.locale` set;
    - with an applied coupon: `display_price` equal to the options `total` for the same code, `orders.coupon_id` set, and one `coupon_redemptions` row;
    - a coupon beaten by the package discount: the order is created without `coupon_id` and with no redemption;
    - each coupon reason giving 422 with that `error_code`, and no order created;
    - a coupon with one use left and two parallel requests from different customers: one order, the other `coupon_used_up`;
    - a second order the same day (Asia/Amman) giving 429;
    - two parallel requests from the same customer creating one order;
    - each CliQ reason code;
    - `payment_method` other than `cliq` (422);
    - a guest (401).
    - The `PurchaseConversionService` call the website makes after a CliQ order is either reused or deliberately skipped, with the choice written in the PR.

- [x] **B-7.4: CliQ lifecycle test**
  - **Files:** `tests/Feature/Mobile/Checkout/CliqLifecycleTest.php` (tests only).
  - **What it covers:** an order created through `POST /orders` reads `awaiting_payment` with no time limit. After `CliqOrderService::approve()` (with the provider mocked) it reads `processing`, then `ready` once the provider delivers. After `reject()` it reads `cancelled` with `cancel_reason = rejected`, still counts toward the daily limit, and gives its coupon use back (`CouponRedemption::counted()` leaves out cancelled orders). `markPaid()` doesn't change the app status.
  - **API:** §6.3. **Depends on:** B-7.3, B-6.5.
  - **Done when:** the test passes for an eSIM Access package and a Roamify package, with and without a coupon.

**Flutter tasks that can switch to the real API after Group 7:** T-3.2 (checkout repository), then T-3.5 (Checkout), T-3.6 (Promo code), T-3.7 (CliQ details), and the full 04 → 04b → 06 → 06a flow (T-3.9, T-3.10). With this group deployed, T-R.7 can be completed.

**Deploy checklist, Group 7:**
- **Migrations:** `php artisan migrate` for `2026_12_16_000001_add_source_to_orders_table` (`orders.source`, API.md §7 M2). It only adds a nullable column; existing orders stay `null` (website).
- **Composer:** `composer install --no-dev`.
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Maintenance:** Use plain `php artisan down` (no `--render`), so the app receives the maintenance envelope.
- **Env keys:** none new. Check in admin settings that `contact.cliq_number` is set, and that the main store exists. Without them, CliQ is `cliq_unavailable`. Create a test coupon (super-admin coupons page) for the smoke test, limited to one use, and switch it off afterwards.
- **Queue:** workers running (provider provisioning after approval is queued).
- **Smoke test** (with a Jordanian test customer and a cheap non-Jordan package):
  ```bash
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/checkout/options?package_id=<id>"
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/checkout/options?package_id=<id>&coupon_code=<test-code>"   # coupon.applied true
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/checkout/options?package_id=<id>&coupon_code=NOPE"         # 200, reason coupon_invalid
  curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/orders" -d package_id=<id> -d payment_method=cliq -d coupon_code=<test-code>   # 201, awaiting_payment
  curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/orders" -d package_id=<id> -d payment_method=cliq   # 429 cliq_daily_limit
  ```
  Then **reject the test order in the admin panel**, and confirm `GET /esims/<id>` reads `cancelled` / `rejected`.

---

## Group 8: Provider checks (no app-facing code)

- [ ] **B-8.1: Live provider checks**
  - **Files:** `docs/` in this repo (record the results in API.md §8.3); code changes only if a mapping turns out wrong.
  - **What to check,** with real or test eSIMs from both providers, the 5 questions in API.md §8.3:
    1. Is the Roamify `throttleThreshold` per day or per plan?
    2. Is the eSIM Access `dataType 2` volume per day, and what format does `fupPolicy` use?
    3. Do Roamify packages without `withUsageCheck` report usage?
    4. What does `total_data_bytes` mean for eSIM Access unlimited eSIMs?
    5. How long after approval do the LPA and QR arrive?
  - **Depends on:** B-2.2 and B-6.2 (to see the mapped output). It can run alongside Groups 3–7.
  - **Done when:** each question has an answer in API.md, and any mapping change (for example `daily_cap.period` for Roamify) has a task with tests.
  - **Progress (2026-12-17):** questions 1–3 answered by the provider and recorded in API.md §2.3 and §8. Both providers' unlimited caps are per day, renewed every day, then the speed drops to `fup_policy`; Roamify reports usage for every package. Mapping change done with tests: Roamify `daily_cap.period = "day"` (`PackageOffers::dailyCapOf`, `~/esim` commit `b5985a2`). Unlimited `usage` always means the whole plan (`~/esim` `d973ba3`), and `usage.daily` is in the contract but sent as `null` for every order (`dca54ca`). **Still open:** 4 (`total_data_bytes` for eSIM Access unlimited): the only local order is a 1-day plan, so it's inconclusive; verify with a multi-day unlimited order (3+ days) over 2 days, then fill `daily` from the provider's numbers if it resets daily. And 5 (LPA and QR delivery time).

---

## Post-MVP (not detailed)

- Card payment (HyperPay mSDK): `card` in checkout options, `POST /orders` with `card`, and `POST /orders/{id}/verify`.
- Saved cards: `/payment-methods`.
- Top-up: options and checkout for both providers.
- Notifications inbox and push (FCM).
- Cancel order by the customer.
- Invoices (`InvoiceService`).
- Device check API (`SupportedDeviceRepository` behind `/devices`).
