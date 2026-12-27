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
  | `account_not_found` | ما لقينا حساب بهالرقم. تأكد من الرقم أو اعمل حساب جديد. | We couldn’t find an account with this number. Check the number or create an account. |
  | `too_many_attempts` | محاولات كثيرة. جرّب بعد ربع ساعة. | Too many attempts. Try again in 15 minutes. |
  | `invalid_reset_token` | طلب تغيير كلمة السر خلص وقته. ابدأ من جديد. | Your password reset has expired. Please start again. |
  | `wrong_password` | كلمة السر الحالية غلط. | Your current password is incorrect. |
  | `password_unchanged` | كلمة السر الجديدة نفس القديمة. اختار وحدة ثانية. | The new password is the same as the current one. Choose another. |
  | `account_has_open_orders` | ما بتقدر تحذف حسابك وعندك طلب لسا ما خلص دفعه أو تجهيزه. استنى لحد ما يخلص أو يتلغى، أو تواصل معنا على واتساب. | You can’t delete your account while an order is awaiting payment or being prepared. Wait until it’s done or cancelled, or contact us on WhatsApp. |
  | `package_not_found` | هالباقة مش متوفرة هلأ. | This package isn’t available right now. |
  | `days_required` | اختار عدد أيام الباقة. | Choose the number of days. |
  | `cliq_unavailable` | الدفع بـ CliQ مش متاح هلأ. | CliQ payment isn’t available right now. |
  | `cliq_jordan_only` | الدفع بـ CliQ بس للأرقام الأردنية. | CliQ payment is for Jordanian numbers only. |
  | `package_not_supported` | هالباقة ما بتنفع تندفع بـ CliQ. | This package can’t be paid with CliQ. |
  | `cliq_disabled` | الدفع بـ CliQ مش مفعّل على حسابك. تواصل معنا على واتساب. | CliQ payment isn’t enabled on your account. Contact us on WhatsApp. |
  | `cliq_daily_limit` | وصلت للحد اليومي لطلبات CliQ. جرّب بكرا أو تواصل معنا على واتساب. | You’ve reached today’s limit of CliQ orders. Try again tomorrow or contact us on WhatsApp. |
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
    - `image_url` is the website's page banner (`LocationBannerResolver`): own `banner_image`, else the covering region's, else the default. Never `null`.
    - `countries_count` is the number of enabled countries in `sub_locations`.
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
  - **What it returns:** `destination`, `covered_countries` (the enabled countries in `sub_locations`, names from `countries`), `packages` (the purchasable offers ordered by type, days and price), and `covering_regions`.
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
    - A wrong password gives `invalid_credentials`; an unknown phone gives 404 `account_not_found` (changed 2026-12-27, API.md §1.8, §4.4).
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
  - **Done when:** tests cover 200 with no user row created, `phone_taken`, `email_taken`, an agent-linked phone (`phone_taken`), 422 for each field rule, and the hourly limit giving 429 (API.md §1.8).

- [x] **B-4.5: `POST /auth/otp/send`** *(C1)*
  - **Files:** `Mobile/Auth/OtpController@send`, `Requests/Mobile/OtpSendRequest.php`, a route with `throttle:mobile-auth` only. No per-phone limiter: `OtpService`'s cooldown and block are the only per-phone rules, so the app always gets `otp_cooldown` / `otp_blocked` with their timings (API.md §1.8).
  - **What it does:**
    - `purpose=register`: the phone must **not** belong to any user, otherwise `phone_taken`.
    - `purpose=reset`: the phone must belong to an active, verified-or-legacy customer with no linked agent. **An unknown phone gets 404 `account_not_found` (changed 2026-12-27), any other ineligible account gets 200 with the same body, and nothing is sent.**
    - Calls `OtpService::sendInitial()` with `channel` (WhatsApp falls back to SMS inside the service).
    - Maps the result through B-4.3.
  - **Endpoint:** `POST /auth/otp/send`, API.md §4.2. **Depends on:** B-4.3, B-4.4.
  - **Done when:**
    - Tests use `Queue::fake()` / `Bus::fake()` for the SMS and WhatsApp jobs.
    - They cover a send for each purpose, a second send within 60 seconds giving `otp_cooldown` with `resend_cooldown` (not a generic `too_many_requests`), the block after 4 sends with `blocked_until`, an unknown phone for reset (404 `account_not_found` and no job dispatched), a registered phone for register (`phone_taken`), and WhatsApp unavailable (`channel = sms`).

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
  curl -s "${H[@]}" -X POST "$BASE/auth/otp/send" -d phone=790000001 -d purpose=reset -d channel=sms     # 404 account_not_found (unknown phone, nothing sent)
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
    - each `unavailable_reason`: a phone outside Jordan, `cliq_disabled`, the daily limit, a missing alias;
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
  curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/orders" -d package_id=<id> -d payment_method=cliq   # past "CliQ orders per customer per day" (default 2): 429 cliq_daily_limit; before that a different package creates another order, and the same one within 10 minutes gives 200 with the first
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

## Group 9: Push notifications (FCM) *(built 2026-12-21 on `mobile-v1`, not committed or deployed)*

This group comes after the MVP. The contract is in API.md §3.1 (`features.push_notifications`), §5.5–5.6 (push tokens) and §6.6 (events, texts and payload).

**Scope (v1):** six kinds of push, all about the user's own orders: eSIM ready, a CliQ payment reminder, order rejected, order cancelled, order failed, and data almost used up (80 %). **No marketing pushes**; the existing SMS stay exactly as they are. Android and iOS, through the FCM HTTP v1 API. Firebase project: `jawroam-5a426`.

**What the base branch already has** (checked on `mobile-v1` at `411fe49`, reading only):

- **A queue worker runs today.** `QUEUE_CONNECTION=database` (`.env.example`), with Supervisor (`docker/supervisor/laravel-worker.conf`): 2 workers on `orders,default` and 2 on `webhooks`, `--tries=3`. `config/queue.php` has `after_commit = true` and `retry_after = 180`. The scheduler runs `queue:retry all` daily at 03:00, so **a failed push job would be retried hours later**; every push therefore has a 3-hour stale guard (B-9.7). No new queue or worker: push jobs use `default`.
- **"Success" has one writer.** `orders.status = 'success'` (`OrderStatus::Success`) is set only by `Order::markSuccess()`, through the compare-and-set `transitionFromNonTerminal()`. Admin approval (`CliqOrderService::approve()`) only starts provisioning: the order is `processing` until the provider delivers. An admin retry of a failed order also ends in `markSuccess()`.
- **Roamify can reach `success` before the LPA arrives** (`RoamifyProvisionOrderJob` polls; `Order::storeActivationCode()` stores it later), as the WhatsApp "eSIM ready" message already handles.
- **There's no "I've sent the transfer" step.** A customer can't mark a CliQ transfer as sent, on the website or in the app. `CliqOrderService::markPaid()` is an admin or agent action, allowed only on **approved** orders, and records `paid_at`. So nothing a customer does can stop the payment reminder; only the order moving on does.
- **Usage is synced automatically**, by four paths:
  - Scheduled pulls, **every 3 hours** each (`app/Console/Kernel.php`): `esim:sync-usage` (writes in `EsimUsageSyncService::store()`) and `roamify:sync-usage` (writes in `RoamifyUsageSyncService::store()`). Neither checks the 80 % rule today.
  - Webhooks: eSIM Access `DATA_USAGE` (`ProcessDataUsageWebhook`, which re-reads the numbers from the provider) and Roamify `esim.usage` (`ProcessRoamifyWebhook::usage()` → `RoamifyUsageSyncService::record()`, about every 4 hours per active eSIM). Both run the 80 % rule for the SMS (`LOW_DATA_THRESHOLD_PERCENT = 80.0`, `SmsOnceGuard`).
- **There's no per-device row.** `user_devices` is a log of sightings: `UserDeviceRecorder` writes a new row on each login or Quick Install, and `model:prune` deletes rows after 180 days. What maps one-to-one to an app install is its **Sanctum token** (one per device, max 5 per user, B-3.3).
- **Status changes don't fire model events.** `Order::mark*()` and `CliqOrderService::reject()` update with the query builder, so an Eloquent observer would miss them. The push hooks are called explicitly next to the existing side effects, like `queueEsimReadyWhatsApp()`.
- **Every Sanctum token deletion is a query-builder delete** (`MobileTokens::revokeCurrent/revokeOthers/revokeAll`, the 6th-token prune), so `ON DELETE CASCADE` from push tokens removes the push token on logout, password change and reset, account deletion and pruning, with no code in those paths.

### Push decisions (approved 2026-12-21)

| ID | Decision | Tasks |
|---|---|---|
| **P1** | A push token belongs to one user and one Sanctum token (`push_tokens.personal_access_token_id`, unique, cascade on delete). `user_device_id` is nullable and only records the latest login sighting, set null when that row is pruned. | B-9.2, B-9.3 |
| **P2** | Library: **`google/auth`** (official Google library, v1.56, PHP `^8.1`, Guzzle `^7.8.2`, which the lock already satisfies at 7.10.0) for the OAuth token, and Laravel's `Http` client for the FCM v1 call. Not `kreait/laravel-firebase`: its last Laravel 10 release is 5.10.0 (2024-11); 6.x and later need Laravel 11+. | B-9.5 |
| **P3** | Switch: `config('mobile.features.push_notifications')`, env `MOBILE_FEATURE_PUSH_NOTIFICATIONS`, default `false`. When it's `false`, the app doesn't ask for permission or register, and the server queues and sends nothing. The two endpoints work either way. | B-9.1, B-9.7 |
| **P4** | Every order that `GET /esims` lists for the user gets pushes (`customer_user_id` = the user, unpaid card checkouts excluded): app orders, website orders and agent orders linked to the customer. | B-9.8 |
| **P5** | `esim_ready` is sent only after the order **becomes `success`**, never at approval or earlier. If the LPA isn't there yet at that moment (Roamify), it waits until `storeActivationCode()` stores it, so the push never arrives before the eSIM can be installed. CliQ orders get the "approved" wording; other orders the normal one. | B-9.6, B-9.8 |
| **P6** | `payment_reminder`: CliQ only, once per order, **1 hour** after the order was created, only if the order is still `awaiting_payment` then. | B-9.9 |
| **P7** | `order_failed` is sent **10 minutes** after the failure, only if the order is still failed then. Its text promises nothing about money. | B-9.6, B-9.8 |
| **P8** | `data_low`: data plans only (never `is_unlimited` or `data_type 2`), checked on all four usage paths (both webhooks and both 3-hourly syncs). One shared guard per top-up cycle, so it's sent once whichever path sees it first. Push only; the SMS code isn't touched. | B-9.10 |
| **P9** | Suspended users get nothing. **Every event has a 3-hour stale guard.** One push per event per order (per top-up cycle for `data_low`). | B-9.7 |
| **P10** | The text is in the locale the app sent with the token (`push_tokens.locale`). The app registers again when the user changes the language. | B-9.3, B-9.6 |
| **P11** | *(2026-12-21)* **Top-up stays on WhatsApp for v1.** No top-up and no CliQ top-up in the app. The customer asks on WhatsApp, and the team tops up from the **agent portal** (Orders → the order → Top Up), signed in as the main store: `POST /api/v1/orders/{order}/topup` (`Agent\TopUpController`), `TopUpService::start()` charges the main store wallet, then `provision()` (eSIM Access) or `RoamifyTopUpJob`. The admin portal has no top-up action; its "top-up requests" are agent wallet funding. | B-9.13, B-9.14 |
| **P12** | `data_low` has three texts: **rechargeable** (top up the same eSIM on WhatsApp), **not rechargeable** (buy a new plan in the app) for Roamify `with_top_up = false` and every daily-limit plan, and **neutral** (no top-up advice) when the provider can't tell. eSIM Access is checked live in the send job (the TOPUP package list for the ICCID, cached 6 hours). | B-9.13 |
| **P13** | `topup_ready` on every delivered top-up, whichever path (agent portal, website card, Roamify job, reconciler): one hook in `TopUpService::succeed()`, once per top-up, wrapped so it can never affect the top-up, the wallet or a refund. Arabic day counts agree with the number (يوم واحد، يومين، 3–10 أيام، 11+ يوم) in every push. | B-9.14 |
| **P14** | The eSIM Access top-up flag is fixed from real data, not guessed: recorded `/open/package/list` responses use **`supportTopUpType`**. `esim.can_top_up` follows the same rules as the push and never calls a provider. | B-9.12, B-9.15 |

### Tasks

- [x] **B-9.1: Config and the `/app-config` switch**
  - **Files:** `config/mobile.php` (`features.push_notifications` from `MOBILE_FEATURE_PUSH_NOTIFICATIONS`, default `false`; `push.credentials` from `MOBILE_FCM_CREDENTIALS`, the absolute path of the service account JSON, default `null`; `push.project_id` from `MOBILE_FCM_PROJECT_ID`, default `null`), `app/Http/Resources/Mobile/AppConfigResource.php` (adds `features.push_notifications`).
  - The config only holds the **path**. Nothing reads the file at config time, and no code, test or log ever prints its contents.
  - **API:** §3.1. **Depends on:** B-1.7.
  - **Done when:** the config test confirms `false` / `null` with no env set and a real boolean when set; the `/app-config` test checks the new key, `false` by default.

- [x] **B-9.2: Migration `push_tokens`**
  - **Files:** `database/migrations/<date>_create_push_tokens_table.php`, `app/Models/PushToken.php`, a `pushTokens()` relation on `User`.
  - **Columns:** `id`; `user_id` (FK `users`, cascade on delete); `personal_access_token_id` (FK `personal_access_tokens`, **unique**, cascade on delete); `user_device_id` (nullable FK `user_devices`, null on delete); `token` (text, the FCM registration token); `token_hash` (char 64, `sha256` of `token`, **unique**); `platform` (string 10); `locale` (string 5); `app_version` (string 20); `last_registered_at`; timestamps.
  - The model hides `token` from arrays and JSON, and never logs it.
  - **Migration:** one new table; rolls back. **Depends on:** B-3.1.
  - **Done when:** it runs up and down on `laravel_test`, and a test deletes a Sanctum token with a query-builder delete and finds the push token gone.

- [x] **B-9.3: `POST /push-tokens` and `DELETE /push-tokens`**
  - **Files:** `Mobile/Account/PushTokenController` (`store`, `destroy`), `Requests/Mobile/RegisterPushTokenRequest.php` (extends `MobileFormRequest`), `app/Support/Mobile/PushTokens.php`, routes behind `auth.mobile`, field names and messages in `lang/{ar,en}/mobile.php`.
  - **What `store` does** (an idempotent upsert, in one transaction):
    - Validates `token` (required string, max 4096), `platform` (`in:ios,android`), `locale` (`in:ar,en`), `app_version` (semver, max 20).
    - Deletes any other row with the same `token_hash` (the phone was signed in to another account, or the token moved to a new Sanctum token), then writes or updates the row for the **current** Sanctum token. One FCM token is never held by two users.
    - Sets `user_device_id` to the user's latest `user_devices` row and `last_registered_at = now()`.
    - Returns 200 with `data: {}`.
  - **What `destroy` does:** deletes the row of the current Sanctum token, if any; 200 with `data: {}` either way. No body.
  - **API:** §5.5, §5.6. **Depends on:** B-9.2, B-3.3.
  - **Done when:** tests cover a first registration; the same call twice (one row); a token refresh (row updated); the same FCM token from a second user (moves to them); a locale change; each field rule in ar and en; `destroy` with and without a row; a guest (401); and the sweep test lists both routes as protected.

- [x] **B-9.4: Removal on logout, password change, reset and account deletion**
  - **Files:** `app/Services/Customer/CustomerAccountDeletion.php` (also deletes the user's `push_tokens` inside its transaction: the cascade already does it, this makes it explicit); tests only for the other paths.
  - **Depends on:** B-9.3, B-5.7.
  - **Done when:** tests show the push token gone after `POST /auth/logout` (only that device's), `PUT /profile/password` (all but the current device's), `POST /auth/reset-password` (all), `POST /account/delete` (all) and the 6th-login prune (that device's).

- [x] **B-9.5: FCM client**
  - **Files:** `composer.json` / `composer.lock` (`google/auth:^1.56`), `app/Support/Mobile/Push/FcmClient.php`, `app/Support/Mobile/Push/FcmResult.php`.
  - **What it does:**
    - Gets an OAuth access token with `Google\Auth\Credentials\ServiceAccountCredentials` for the scope `https://www.googleapis.com/auth/firebase.messaging`, from the file at `config('mobile.push.credentials')`, and caches it in Laravel's cache until 5 minutes before it expires.
    - Sends one message with `Http::timeout(10)->withToken(...)->post("https://fcm.googleapis.com/v1/projects/{project_id}/messages:send", ...)`.
    - Maps the answer to `FcmResult`: `sent` (200, keeps the message name); `invalid_token` (404 `UNREGISTERED`, 403 `SENDER_ID_MISMATCH`, 400 `INVALID_ARGUMENT` when the error names `message.token`); `retry` (429, 500, 503, timeouts, with the `Retry-After` seconds when given); `fatal` (401, including `THIRD_PARTY_AUTH_ERROR` when APNs isn't set up, other 400s, missing credentials or project id). A `fatal` result never deletes the token.
    - Logs only the result, the HTTP status, the FCM error code and the push token's id: never the FCM token, the access token, the message body or the credentials.
  - **Composer:** adds `google/auth` (with `firebase/php-jwt` and `psr/cache`). **Depends on:** B-9.1.
  - **Done when:** unit tests with `Http::fake()` and a fake credentials object cover each result row, `Retry-After`, the access token being fetched once for two sends, and nothing secret in the logs. No test reads a real credentials file or calls Google. The suite also runs inside Docker on PHP 8.2.

- [x] **B-9.6: Push messages**
  - **Files:** `app/Support/Mobile/Push/OrderPushMessage.php`, the `push.*` keys in `lang/{ar,en}/mobile.php`.
  - **What it builds,** for one event, one order and one push token, the FCM v1 `message` from API.md §6.6:
    - `notification.title` and `body` in the token's locale;
    - `data` (`type = order`, `event`, `order_id`, all strings);
    - `android.priority = HIGH`, `android.notification.channel_id` (`usage` for `data_low`, `orders` for the rest) and `tag = order-{id}`;
    - `apns.headers.apns-collapse-id = order-{id}` and `apns.payload.aps.sound = default`.
  - `esim_ready` picks the CliQ text when `Order::isCliq()`, the normal text otherwise (P5).
  - `:destination` is the order's destination name in the token's locale (B-6.1 `OrderPackage`), falling back to the package name. `:remaining` is formatted like the app does (for example `1.2 GB`), with Western digits.
  - **Texts:** exactly the table in API.md §6.6, in Jordanian Arabic and plain English. `data_low` gives no percentage (approved 2026-12-21): the first reading may already be past 80 %.
  - **Depends on:** B-6.1.
  - **Done when:** a key-by-key test for each event in both locales, including both `esim_ready` variants; every `data` value is a string; `push.*` has no formal phrasing ("يرجى", "يجب أن", "حقل") and the same keys in both languages (`OrderPushMessageTest`).

- [x] **B-9.7: Migration `push_deliveries`, the planner and the send job**
  - **Files:** `database/migrations/<date>_create_push_deliveries_table.php`, `app/Models/PushDelivery.php` (`MassPrunable`, 90 days), `app/Support/Mobile/Push/PushPlanner.php`, `app/Jobs/Mobile/SendPushJob.php`, `app/Console/Kernel.php` (prune daily).
  - **Columns:** `id`; `user_id`; `order_id` (nullable); `push_token_id` (nullable FK, null on delete); `event` (string 30); `dedupe_key` (string 100: `order:{id}:{event}`, or `order:{id}:data_low:{cycle}`); `params` (json: `remaining_bytes` for `data_low`); `status` (`queued` / `sent` / `invalid_token` / `failed` / `skipped`); `attempts`; `error_code` (nullable); `fcm_message_id` (nullable); `sent_at`; timestamps; an index on `dedupe_key`; **unique (`dedupe_key`, `push_token_id`)**.
  - **`PushPlanner::plan(Order $order, string $event, string $dedupeKey)`**, shared by every event:
    - Does nothing when the switch is off, the order has no `customer_user_id` or isn't one `GET /esims` would list (P4), the user isn't active (P9), or the user has no push token.
    - **Once per event:** does nothing when any `push_deliveries` row with that `dedupe_key` exists. Otherwise inserts one row per push token with `insertOrIgnore` (the unique index stops two paths racing on the same device) and dispatches `SendPushJob` for each new row.
  - **`SendPushJob(deliveryId)`**, on `default`:
    - `tries = 5`, `backoff = [10, 60, 300, 900]`, `retryUntil = +3 hours`, `timeout = 30`.
    - Before sending: `skipped` when the switch is off, **the delivery is older than 3 hours** (so the 03:00 `queue:retry all` never sends a stale push), the push token is gone, the user is no longer active, or the event no longer holds (the order's app status changed, B-9.8 and B-9.9).
    - `sent` → stores the message id. `invalid_token` → deletes the `PushToken` row. `retry` → `release()` after the larger of the backoff and `Retry-After`. `fatal` → `failed`, one warning log, no retry. `failed()` marks the row `failed`.
    - One job per device, so a retry never sends twice to a device that already got it.
  - **Migration:** one new table; rolls back. **Depends on:** B-9.2, B-9.5, B-9.6.
  - **Done when:** tests with a fake `FcmClient` cover each result, the token pruned on `invalid_token`, release with `Retry-After`, the 3-hour stale skip, the switch off, a deleted token, a suspended user (nothing planned, and `skipped` when suspended after planning), and a second `plan()` for the same key adding nothing.

- [x] **B-9.8: Order status pushes (`esim_ready`, `order_rejected`, `order_cancelled`, `order_failed`)**
  - **Files:** `app/Support/Mobile/Push/OrderPushes.php` (`queue(Order $order)`), `app/Jobs/Mobile/PlanOrderPushJob.php`; one-line calls in `Order::markSuccess()` (when it made the transition), `Order::storeActivationCode()` (when it stored the code), `markFailed()` and `markCancelled()` (when they made the transition), `CliqOrderService::reject()` (when it rejected), `Admin\OrderController@cancel` and `@forceCancel` (after the status update), and `RoamifyRefundService::markCancelled()` (a Roamify cancellation once the refund is approved). The other writes of `status = cancelled` are `CustomerCheckoutService::abandon()` and `PaymentProcessor` (an abandoned card checkout): both leave `payment_status = cancelled` on an unpaid HyperPay order, which `GET /esims` hides, so no hook is needed. `failed` is only written by `markFailed()` (and `CancelOrderData` for the provider's own status, not stored as an order status). **No call in `CliqOrderService::approve()`** or anywhere else before `success`.
  - **`queue()`** does nothing unless the switch is on and the order has `customer_user_id`. Then it dispatches `PlanOrderPushJob(orderId)` with `afterCommit()`, delayed 10 minutes when the order is failed (P7), inside `try/catch` with a warning log. It never throws and never changes what the caller returns.
  - **`PlanOrderPushJob`** reads the order again and picks the event:
    - `status = success` (app status `ready` or `active`) **and** an LPA (`install.available`) → `esim_ready`. Success without an LPA → nothing yet; `storeActivationCode()` queues it again once the code is stored (P5). An LPA without `success` → nothing.
    - App status `cancelled` → `order_rejected` when `cancel_reason = rejected`, else `order_cancelled`.
    - App status `failed` → `order_failed`.
    - Anything else → nothing.
    - Then `PushPlanner::plan($order, $event, "order:{id}:{event}")`.
  - **Depends on:** B-9.7, B-3.4.
  - **Done when:** tests cover:
    - CliQ approval: **nothing at `approve()` or in `processing`**; one `esim_ready` with the CliQ text at `success`, even though `markSuccess()` and `storeActivationCode()` both call the hook;
    - a card or agent order at `success`: the normal `esim_ready` text;
    - Roamify `success` before the LPA: nothing at `markSuccess()`, the push at `storeActivationCode()`;
    - CliQ reject → `order_rejected`; admin cancel and force-cancel → `order_cancelled`;
    - failed → planned 10 minutes later; failed then retried to `processing` before then → nothing; retried to `success` → `esim_ready`;
    - an order the app doesn't list (an unpaid card checkout), a linked agent order (pushed), the switch off, an order without `customer_user_id`: as P4;
    - **FCM down** (`retry` on every call): the CliQ approve and reject endpoints, the admin cancel endpoints and the provider webhooks return exactly what they return today;
    - the whole existing suite unchanged (the switch is `false` in tests, so the 32 test files using `Queue::fake()` see no new jobs).

- [x] **B-9.9: CliQ payment reminder**
  - **Files:** `app/Console/Commands/SendPaymentReminders.php` (`push:payment-reminders`), `app/Console/Kernel.php` (every 5 minutes, `withoutOverlapping()`).
  - **Why a scheduled command:** nothing is added to `CliqCheckoutService::start()`, so the website and app checkout paths don't change, and it still works for orders placed while the switch was off.
  - **What it does:** nothing when the switch is off. Otherwise it finds CliQ orders (`Order::scopeCliq`) that are still `awaiting_payment` (`MobileOrderStatus::scopeTo(['awaiting_payment'])`), with `customer_user_id` set, created **between 4 hours and 1 hour ago** (1 hour, plus the 3-hour stale guard), and calls `PushPlanner::plan($order, 'payment_reminder', "order:{id}:payment_reminder")`. The send job checks again that the order is still `awaiting_payment`.
  - **Depends on:** B-9.7, B-3.4.
  - **Done when:** tests (with the clock moved) cover 59 minutes (nothing), 61 minutes (one reminder), the next run (nothing more), an order approved, rejected or cancelled before the hour (nothing), an order approved after planning but before sending (`skipped`), an order 5 hours old (nothing), a non-CliQ order (nothing), and a suspended user (nothing).

- [x] **B-9.10: "Almost used up" push**
  - **Files:** `app/Support/Mobile/Push/UsagePushes.php` (`check(Order $order, ?int $totalBytes, ?int $usedBytes)`); called after the reading is stored on all four usage paths, from three places: `ProcessDataUsageWebhook::handle()` (eSIM Access webhook), `EsimUsageSyncService::store()` (eSIM Access sync) and `RoamifyUsageSyncService::updateOrder()`, which both the Roamify sync (`store()`) and the Roamify webhook (`record()`) go through. Inside `try/catch`; the SMS code next to it isn't changed. The unlimited rule is `EsimResource::isUnlimitedPackage()` (made public), the same as `usage.unlimited`.
  - **What it does:** nothing unless the switch is on, the order has `customer_user_id`, it's activated, it's a data plan (not `is_unlimited`, not `data_type 2`), `total > 0` and used ≥ 80 % (so 100 % counts too). The cycle is the latest successful top-up (`SmsOnceGuard::lastTopUpAt()`), so it re-opens after a top-up. It calls `PushPlanner::plan($order, 'data_low', "order:{id}:data_low:{top-up time or 0}")`, with `:remaining` from the reading. The shared `dedupe_key` is the once-guard: whichever of the four paths sees 80 % first sends it, and the others add nothing.
  - It runs synchronously inside the sync loop, so it's cheap: the switch and the arithmetic come first, and the database is read only above 80 % (the order is read again then, because the eSIM Access sync loads it with a few columns only).
  - **Depends on:** B-9.7.
  - **Done when:** tests cover 79 % (nothing); 80 % from each of the four paths (one push); a webhook then a sync both at 85 % (one push); a top-up then 80 % again (one more); an unlimited plan of each provider (nothing); an order not activated (nothing); and the SMS: its `data_usage_logs.low_data_sms_sent` and `used_up_sms_sent_at` behave exactly as before, and the existing SMS tests pass unchanged.

- [x] **B-9.11: Push lifecycle test**
  - **Files:** `tests/Feature/Mobile/Push/PushLifecycleTest.php` (tests only).
  - **What it covers:** register a token through the API, place a CliQ order, move the clock 1 hour (one `payment_reminder`), approve it (provider mocked; nothing), deliver the eSIM (one `esim_ready`, CliQ text), send usage past 80 % by webhook and by sync (one `data_low`), then log out: nothing more is sent. Repeated with a rejected order (one `payment_reminder` if the hour passed, one `order_rejected`). Each push has the right locale and `order_id`.
  - **Depends on:** B-9.8, B-9.9, B-9.10.
  - **Done when:** it passes for an eSIM Access package. Roamify is covered by the per-path tests (`DataLowPushTest`, both Roamify paths; `OrderStatusPushTest`, a Roamify success before the LPA).

- [x] **B-9.12: eSIM Access top-up flag (sync fix)**
  - **Evidence:** the key was never guessed. Recorded responses in `provider_logs` and in a database backup from before 2026-12-01 (when full catalogue responses stopped being stored) show only `supportTopUpType`, about 540,000 times in package items (`packageCode`, `retailPrice`, `unusedValidTime` …) and on every eSIM in `/open/esim/query`. Values against `dataType`: data plans have `1` (6,950) or `2` (289,741), daily plans `1` (33,979) or `3` (209,884). All 47 eSIMs we've topped up have `2`; the 3 eSIMs with `1` never were.
  - **Files:** `app/DTOs/EsimAccess/EsimPackageData.php` reads `supportTopUpType` (it read `supportTopupType`, so all 3,438 eSIM Access rows had `null`). `app/Http/Resources/Mobile/PackageResource.php`: `topup_supported` now uses `TopUpEligibility::flagAllows()` (set, not `1`, and never a daily-limit plan).
  - **Website and agents:** no screen uses the column (the agent portal only types it in `packages-browser.tsx`). The agent API's packages answer returns it as `support_topup_type`, which was always `null` and now carries the provider's value.
  - **Resync:** nothing to run by hand. `sync:esim-packages` runs daily at 06:00 and its upsert already rewrites `support_topup_type` on every package the provider returns, so the first run after deploy fills it. To fill it at once: `php artisan sync:esim-packages`. Packages the provider no longer lists keep `null`; for those, `can_top_up` reads `false` until the push job's live check caches an answer.
  - **Done when:** `SyncEsimPackagesTest` stores 1, 2, 3 and `null` from `supportTopUpType`, and a resync fills an existing row.

- [x] **B-9.13: `data_low` texts by top-up support**
  - **Files:** `app/Support/Mobile/TopUpEligibility.php` (`forPush()`); `app/Jobs/Mobile/SendPushJob.php` (`withTopUpAnswer()`, timeout 120 s, below `retry_after` 180 s); `OrderPushMessage` body variants `body`, `body_no_topup`, `body_neutral`; both lang files.
  - **What it does:** before the first send of a `data_low` push, `forPush()` answers `true` (Roamify `with_top_up = true`, or eSIM Access lists top-up packages), `false` (Roamify `false`, a daily-limit plan without asking the provider, or an empty eSIM Access list) or `null` (the provider failed; Roamify `with_top_up` never stored and Roamify can't be reached). It's stored in `push_deliveries.params.topup`, so a retry and every device use the same text. The eSIM Access answer is cached 6 hours per eSIM; a failure isn't cached.
  - **Done when:** `DataLowPushTest` covers each text, a daily plan with no provider call, two devices with one provider call, and the stored answer; `OrderPushMessageTest` has every text in both languages.

- [x] **B-9.14: `topup_ready` push**
  - **Files:** `app/Support/Mobile/Push/TopUpPushes.php` (`queue()`, `params()`), `app/Jobs/Mobile/PlanTopUpPushJob.php`, one line in `TopUpService::succeed()` after the existing top-up SMS, `OrderPushes::stillHolds()` (the top-up is still `success`), `OrderPushMessage::days()`, both lang files.
  - **What it does:** when `succeed()` makes the transition, `queue()` dispatches `PlanTopUpPushJob` after the commit (nothing with the switch off or without a customer account; it never throws). The job skips a top-up that isn't `success` or was delivered more than 3 hours ago, and plans `topup_ready` with the dedupe key `order:{id}:topup_ready:{topup id}` and `params` `topup_id`, `volume_bytes`, `days` (only for a duration in days) and `unlimited`, from the top-up's `package_snapshot`.
  - **Done when:** `TopUpReadyPushTest`: one push from the agent portal (both languages), a website card top-up (`ProvisionPaidTopupJob`), the Roamify job and the reconciler; a replayed request, a second `succeed()` and a retried plan job add nothing, a second top-up adds one; a failed top-up, an eSIM without a customer, a 4-hour-old delivery and a top-up no longer `success` send nothing; with the switch off, FCM down or the push code throwing, the agent's answer, the wallet charge and the top-up row are identical, and a refund is unchanged.

- [x] **B-9.15: `esim.can_top_up`**
  - **Files:** `app/Http/Resources/Mobile/EsimResource.php`, `TopUpEligibility::forDisplay()`.
  - **What it does:** `false` unless the order is `success` with an ICCID and hasn't expired; Roamify `with_top_up === true`; daily-limit plans `false`; eSIM Access: the cached live answer, else the current package flag (then the snapshot's), else `false`. It never calls a provider, so `GET /esims` never waits.
  - **WhatsApp number:** the app already has it: `support.whatsapp_number` and `support.whatsapp_url` in `/app-config` (`AppConfigController`, the admin setting `contact.whatsapp_number`, the same as the website's `PublicSettingsController`). No new key.
  - **Done when:** `CanTopUpTest` covers both providers, flags 1, 2, 3 and `null`, the package row winning over the snapshot, the cached answer, a failure not cached, expired and undelivered orders, and the list; neither provider is called.

**Progress (2026-12-21):** all tasks built on `mobile-v1`, not committed. Tests in `tests/Feature/Mobile/Push/` (105 tests): `PushTokenEndpointsTest`, `PushTokenRemovalTest`, `FcmClientTest`, `OrderPushMessageTest`, `SendPushJobTest`, `OrderStatusPushTest`, `PaymentReminderTest`, `DataLowPushTest`, `PushSafetyTest` (with push on and FCM down, or the push code throwing, the admin CliQ approve and reject, force-cancel, both usage webhooks and checkout answer exactly as with push off) and `PushLifecycleTest`. `AppConfigTest` and `MobileConfigTest` were updated for the new keys. B-9.12 to B-9.15 added `TopUpReadyPushTest` (12), `tests/Feature/Mobile/Esims/CanTopUpTest.php` (15) and two `SyncEsimPackagesTest` tests, and extended `DataLowPushTest` and `OrderPushMessageTest`; `EsimResourceTest` has the new key. Composer added only `google/auth` 1.56.1, `firebase/php-jwt` 7.3.1 and `psr/cache` 3.0.0, resolved inside the PHP 8.2 container.

**Deploy checklist, Group 9:**
- **Back up the database first.** This group has two migrations.
- **Firebase** (project `jawroam-5a426`): the Android and iOS apps are added in the console. **iOS pushes need the APNs auth key**, which waits for the Apple Developer account; until it's uploaded, FCM refuses iOS sends (`THIRD_PARTY_AUTH_ERROR`), which are logged as `failed` and never delete the token. A service account with only the **Firebase Cloud Messaging API Admin** role (`roles/firebasemessaging.admin`); its JSON key is placed on the server by the owner, **outside the repository and the web root**, readable by `www-data` only. It's never committed, copied into the repo or pasted anywhere.
- **Migrations:** `php artisan migrate` (`push_tokens`, `push_deliveries`).
- **eSIM Access top-up flag:** optional `php artisan sync:esim-packages` right after deploy; otherwise the 06:00 sync fills `support_topup_type`. Check: `select support_topup_type, count(*) from esim_packages where provider = 'esim_access' and is_active = 1 group by 1;` shows 1, 2 and 3, not only `NULL`.
- **Composer:** `composer install --no-dev` (adds `google/auth`).
- **Env keys** (names only):
  - `MOBILE_FEATURE_PUSH_NOTIFICATIONS` (leave `false` for the first deploy)
  - `MOBILE_FCM_CREDENTIALS` (absolute path of the JSON key)
  - `MOBILE_FCM_PROJECT_ID` (`jawroam-5a426`)
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Queue and scheduler:** `php artisan queue:restart`, then `supervisorctl status`. No new worker: the jobs use `default`. `php artisan schedule:list` shows `push:payment-reminders` every 5 minutes and the `PushDelivery` prune daily at 04:15. DEPLOY.md has the same steps.
- **Maintenance:** plain `php artisan down` (no `--render`).
- **Smoke test** (switch still `false`, then `true` with an Android test phone):
  ```bash
  curl -s "${H[@]}" "$BASE/app-config" | jq .data.features             # push_notifications: false
  curl -s "${H[@]}" "${AUTH[@]}" -X POST "$BASE/push-tokens" \
    -d token='<test-fcm-token>' -d platform=android -d locale=ar -d app_version=1.1.0   # 200
  curl -s "${H[@]}" "${AUTH[@]}" -X DELETE "$BASE/push-tokens"          # 200
  ```
  Then set `MOBILE_FEATURE_PUSH_NOTIFICATIONS=true`, `config:cache`, `queue:restart`, register the test phone again, place a CliQ order and **reject it in the admin panel**: the phone gets `order_rejected` in its locale, and `push_deliveries` shows one `sent` row.

---

## Group 10: Notifications inbox (v1, simplified) *(built 2026-12-22 on `mobile-v1`, not committed or deployed)*

This group comes after Group 9. The contract is in API.md §3.1 (`features.notifications_inbox`), §4.7 (`notifications.unread_count`), §5.4 (removed on account deletion) and §5.7–5.9 (the three endpoints).

**Scope (v1):** the app's inbox (Stitch 11.7) lists the **same seven events as the pushes** (`esim_ready`, `payment_reminder`, `order_rejected`, `order_cancelled`, `order_failed`, `data_low`, `topup_ready`), with the same texts. An entry is written for every event, **even when the user has no push token, turned notifications off on the phone, or the push switch is off**. **No marketing entries** (no promo cards, unlike the Stitch frame), and no "expiring" or "payment success" cards: only the push events exist. No deletion by the user, no categories, no settings.

**What the base branch already has** (checked on `mobile-v1` at `c6f2128`, reading only):

- **Nothing uses database notifications.** There's no `notifications` table in `database/migrations`, no `->notify()` / `Notification::send()` call, no `DatabaseNotification` and no `app/Notifications` folder. `User` has the skeleton's `Notifiable` trait only. Agents (`agents`) aren't notifiable. The Next.js frontend reads no notifications endpoint. So the table is new, and nothing on the website or admin side can see it.
- **Every push event goes through `PushPlanner::plan()`** (B-9.7), from five callers: `PlanOrderPushJob` (B-9.8), `push:payment-reminders` (B-9.9), `UsagePushes::check()` (B-9.10) and `PlanTopUpPushJob` (B-9.14). The callers decide *when* an event happens (10-minute failed delay, 1-hour reminder, LPA stored, 80 %, top-up delivered); `plan()` applies the shared rules (P4 orders the app lists, P9 active customers) and the dedupe key. But each caller, and `plan()` itself, returns early while `features.push_notifications` is off, and `plan()` writes nothing for a user without push tokens.
- **`data_low` picks its text in the send job** (B-9.13, `TopUpEligibility::forPush()`, a live eSIM Access call), so without a device there's no answer yet.

### Inbox decisions (approved 2026-12-22)

| ID | Decision | Tasks |
|---|---|---|
| **N1** | **Storage: Laravel's database notifications.** The standard `notifications` table (uuid `id`, `type`, `notifiable` morph, `data` json text, `read_at`, timestamps), written with `$user->notify()` through the built-in `database` channel only, and read with `DatabaseNotification`'s `read_at`, `markAsRead()` and `unread()`. No custom table and no channel package. The FCM sender of Group 9 is unchanged and stays the only push path. | B-10.1, B-10.3 |
| **N2** | **Kept apart from anything else in the table.** Every inbox row has `type = mobile.inbox` (the notification's `databaseType()`), and every inbox read and write goes through `App\Models\MobileNotification` (extends `DatabaseNotification`, with a global scope on that type) and `User::inboxNotifications()`. The endpoints, the count and the prune never touch other types, so a future website or admin notification can't appear in the app, and the reverse. | B-10.1, B-10.4, B-10.5 |
| **N3** | **Switch: its own flag, `features.notifications_inbox`** (env `MOBILE_FEATURE_NOTIFICATIONS_INBOX`, default `false`), not `features.push_notifications`. Push stays off until each event has reached a test phone, and iOS waits on the APNs key; the inbox has neither dependency and can go live first, or be turned off alone. Off: nothing is written and the app hides the bell and the menu row. The three endpoints and `unread_count` work either way (an empty list, 0). | B-10.1, B-10.2 |
| **N4** | **One entry per event, from `PushPlanner::plan()`,** before the per-device loop, so it doesn't depend on push tokens, the phone's permission or the push switch. The callers run while either switch is on. Same rules as the pushes: only orders `GET /esims` lists (P4), only active, not deleted customers (P9), the same delays and conditions (P5–P8, P13). **Same once-only rule:** the entry's id is a UUID v5 of the user and the push dedupe key (`order:{id}:{event}[:{cycle}]`), so a second plan for the same event is a no-op, even from two paths at once (primary key). It's written when the event is planned and stays, even if the event stops holding later (a reminder followed by approval leaves the reminder, then `esim_ready`). | B-10.3 |
| **N5** | **`data` holds the event and its values, not text:** `event`, `order_id`, `cliq` (for the `esim_ready` wording), `destination` (`{ar, en}` names at the time of the event, else the package name), and `params` (`remaining_bytes`, `topup`, `volume_bytes`, `days`, `unlimited`, `topup_id`). Title and body are rendered on every `GET /notifications` in the request language with the push texts (`mobile.push.*`, `OrderPushMessage`), so a language change shows at once. `data_low` `topup`: written without a provider call (Roamify's stored `with_top_up`, a daily plan, or the cached eSIM Access answer), else unknown (the neutral text); when `SendPushJob` learns the answer, it fills the entry too. | B-10.3, B-10.4 |
| **N6** | **Unknown events still render.** Each item always has `title` and `body` strings: an event this server has no text for gets the generic `mobile.inbox.fallback` texts. The app shows any item without knowing its event, and only uses `order_id` to open Order details. | B-10.4 |
| **N7** | **Retention:** 90 days (`MobileNotification::RETENTION_DAYS`), `model:prune` daily at 04:30, read or unread. **Account deletion** deletes the user's inbox rows inside `CustomerAccountDeletion`'s transaction. No marketing entries, ever. | B-10.1, B-10.6 |
| **N8** | **Website unchanged.** No website route, controller, response or frontend file changes. The only shared files touched are `User` (one relation), `CustomerAccountDeletion` (one delete) and `Kernel` (one prune line). | all |

### Tasks

- [x] **B-10.1: Migration, model and config**
  - **Files:** `database/migrations/<date>_create_notifications_table.php` (Laravel's standard `notifications` table, plus an index on `created_at` for the prune), `app/Models/MobileNotification.php` (extends `DatabaseNotification`; global scope `type = mobile.inbox`; `MassPrunable`, 90 days), `User::inboxNotifications()`, `config/mobile.php` (`features.notifications_inbox`), `AppConfigResource` (adds the key), `app/Console/Kernel.php` (prune daily at 04:30).
  - **Migration:** one new table; rolls back. **Depends on:** B-9.1.
  - **Done when:** the config test confirms `false` with no env set and a real boolean when set; `/app-config` has the key, `false` by default; the prune deletes inbox rows older than 90 days and nothing of another `type`.

- [x] **B-10.2: The switches the callers check**
  - **Files:** `PushEvents::inboxEnabled()` and `PushEvents::planning()` (push or inbox on); `OrderPushes::queue()`, `TopUpPushes::queue()`, `UsagePushes::check()`, `PlanOrderPushJob`, `push:payment-reminders` check `planning()` instead of `enabled()`. `SendPushJob` still checks `enabled()` only.
  - **Depends on:** B-10.1.
  - **Done when:** with both switches off, no job is queued (the existing `Queue::fake()` tests unchanged); with only the inbox on, entries are written and nothing reaches FCM.

- [x] **B-10.3: Writing an entry**
  - **Files:** `app/Notifications/Mobile/InboxNotification.php` (`via() = ['database']`, `databaseType() = 'mobile.inbox'`, `toDatabase()` the N5 data, id = UUID v5), `app/Support/Mobile/Inbox/Inbox.php` (`record(User, Order, event, dedupeKey, params)`), the call in `PushPlanner::plan()` (in `try/catch`, so a failed write never stops the push), `OrderPushMessage::destinationName()` (public, shared), `TopUpEligibility::known()` (no provider call), and the `data_low` fill in `SendPushJob::withTopUpAnswer()`.
  - **Depends on:** B-10.2, B-9.7.
  - **Done when:** tests cover each of the seven events written from its real caller with no push token and with push off; one entry with two devices; a second plan for the same key (nothing more); a new `data_low` cycle after a top-up (one more); a suspended user and an order the app doesn't list (nothing); the inbox off (nothing); push on and inbox off (pushes exactly as before); the `data_low` answer filled by the send job; and no rendered text stored.

- [x] **B-10.4: `GET /notifications`**
  - **Files:** `Mobile/NotificationController@index`, `Requests/Mobile/NotificationIndexRequest.php` (`page`, `per_page`, `unread`), `Resources/Mobile/NotificationResource.php` (renders title and body), routes behind `auth.mobile`, lang keys.
  - **What it does:** the user's inbox rows, newest first (`created_at`, then `id`), paginated as §1.5 (`per_page` capped at 50), optionally only unread; `unread_count` next to `pagination`. Titles and bodies in `Accept-Language`.
  - **Depends on:** B-10.3.
  - **Done when:** tests cover the order and pagination; `unread=1`; a language change rendering the same row in both languages; each event's text, both `esim_ready` variants and the three `data_low` texts; an unknown event (the fallback texts); another user's rows and a non-inbox row (never listed); a guest (401); validation in ar and en.

- [x] **B-10.5: `POST /notifications/{id}/read`, `POST /notifications/read-all` and `unread_count` in `/auth/me`**
  - **Files:** `NotificationController@read`, `@readAll`; `SessionController@me` (adds `notifications.unread_count`); `errors.notification_not_found` in both lang files.
  - **What it does:** `read` marks one of the user's inbox rows read (`markAsRead()`, keeps an earlier `read_at`), 404 `notification_not_found` for an unknown, malformed or someone else's id; returns the item and `unread_count`. `read-all` marks all the user's unread inbox rows read in one update; returns `unread_count` (0).
  - **Depends on:** B-10.4.
  - **Done when:** tests cover both endpoints, repeating them, another user's id (404, row unchanged), a non-inbox row (untouched), the count in `/auth/me`, and the sweep test lists all three routes as protected.

- [x] **B-10.6: Removal on account deletion**
  - **Files:** `CustomerAccountDeletion::delete()` deletes `inboxNotifications()` inside its transaction.
  - **Depends on:** B-10.1, B-5.7.
  - **Done when:** after `POST /account/delete` the user has no inbox rows, and another user's rows are kept; a refused deletion (open orders) keeps them.

**Progress (2026-12-22):** all tasks built on `mobile-v1`, not committed. Tests in `tests/Feature/Mobile/Inbox/` (47 tests): `InboxWritingTest` (each event from its real caller, without a push token and with push off; once-only; the customer rules; both switches; a failed write never stopping the push; the `data_low` answer) and `NotificationEndpointsTest` (shape, order, paging, `unread`, both languages, every text, unknown events, other users and other types, read, read-all, `/auth/me`, account deletion, the prune). `AppConfigTest`, `MobileConfigTest` and `SessionTest` were updated for the new keys. Full suite in Docker on PHP 8.2.31: 3,320 tests, only the 9 known image tests fail. `phpunit.xml` and `phpunit.docker.xml` force `MOBILE_FEATURE_PUSH_NOTIFICATIONS` and `MOBILE_FEATURE_NOTIFICATIONS_INBOX` to `false`, so no test depends on the local `.env`; only tests that turn a switch on in `config()` see it on.

**Deploy checklist, Group 10:**
- **Back up the database first.** One migration (`notifications`).
- **Migrations:** `php artisan migrate`.
- **Env keys** (names only): `MOBILE_FEATURE_NOTIFICATIONS_INBOX` (`false` for the first deploy, then `true`).
- **Caches:** `php artisan config:cache`, `php artisan route:cache`.
- **Queue and scheduler:** `php artisan queue:restart`. `php artisan schedule:list` shows the `MobileNotification` prune daily at 04:30.
- **Smoke test:**
  ```bash
  curl -s "${H[@]}" "$BASE/app-config" | jq .data.features      # notifications_inbox: false
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/notifications" | jq .data  # items: [], unread_count: 0
  curl -s "${H[@]}" "${AUTH[@]}" "$BASE/auth/me" | jq .data.notifications
  ```
  Then set `MOBILE_FEATURE_NOTIFICATIONS_INBOX=true`, `config:cache`, `queue:restart`, place a CliQ order with a test account and reject it in the admin panel: `GET /notifications` lists one `order_rejected`, in Arabic with `Accept-Language: ar` and in English with `en`, and `/auth/me` shows `unread_count: 1`; `POST /notifications/read-all` brings it to 0.

---

## Post-MVP (not detailed)

- Card payment (HyperPay mSDK): `card` in checkout options, `POST /orders` with `card`, and `POST /orders/{id}/verify`.
- Saved cards: `/payment-methods`.
- Top-up in the app: options and checkout for both providers. *(v1: WhatsApp and the agent portal, P11.)*
- Notifications inbox beyond v1 (Group 10): deleting entries, settings per kind, non-order entries.
- Cancel order by the customer.
- Invoices (`InvoiceService`).
- Device check API (`SupportedDeviceRepository` behind `/devices`).
