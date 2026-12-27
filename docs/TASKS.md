# Jawroam Flutter App: MVP Tasks

This file breaks the MVP from [PLAN.md](PLAN.md) §6 (Phases 0–5, CliQ only, with promo codes) into small tasks, done in order. Each task is one screen, one widget group or one service, small enough to finish and test in one session. The API contract is [API.md](API.md).

Post-MVP work is listed at the end without details.

---

## How to use this file

### Definition of done (applies to every task)

A task is done when all of these are true, in addition to its own "Done when" items:

1. `flutter analyze` reports no issues.
2. `flutter test` passes, including any tests the task adds.
3. **Screens and widgets match their Stitch screen(s)**: layout, colours, type, spacing and radius from PLAN §2.
4. **Works in Arabic (RTL) and English (LTR).** Directional icons flip. Numbers, prices, phones, GB values and order numbers use Western digits and display LTR.
5. **No hard-coded strings.** Every label is in both `app_ar.arb` and `app_en.arb`.
6. **Data screens have loading (`Skeleton`), error (`ErrorView` with retry) and empty states** where they apply.
7. **Works with the mock API** (`USE_MOCK_API=true`). Once the matching backend group from API.md §11 is deployed, it also works with the real API.
8. For widget and screen tasks, the relevant Stitch frames were opened via the MCP and compared before the task is ticked.
9. For screen tasks, render the screen to PNG in Arabic and English at a 390×844 phone size (golden test), open the images, and compare them with the Stitch frames before ticking. Keep the images in test/goldens/.

### Mock and real API

The backend doesn't exist yet. Every repository follows the same pattern:

- An **interface** (abstract class), for example `CatalogueRepository`.
- A **mock implementation**, for example `MockCatalogueRepository`. It returns data from the JSON fixtures in `assets/mock_api/` (T-0.9), shaped **exactly** like API.md, including the envelope. It waits about 400 ms to simulate the network and throws the same `ApiException` the real one would.
- A **real implementation**, for example `DioCatalogueRepository`, which calls the endpoint with Dio.
- A **Riverpod provider** that picks one of them from a single flag.

**The flag:** `--dart-define=USE_MOCK_API=true|false`, read once in `AppConfig.useMockApi` (T-0.5). It defaults to `true` while no `API_BASE_URL` is given. No other code reads it.

**Triggering errors in the mock:** the mock implementations return the error fixtures for specific test inputs, so every error state can be reached without rebuilding the app. The full list goes in `assets/mock_api/README.md` (T-0.9). For example:
- Password `wrong-pass` → `invalid_credentials`.
- Phone `790000000` → `phone_taken` (on register, `otp/send` and `otp/verify`).
- Phone `790000007` → `account_not_found` (on login and on `otp/send` with `purpose=reset`), until it signs up.
- OTP code `000000` → `otp_invalid`.
- Coupon code `SAVE10` → applies; `PKGBETTER` → `coupon_package_offer_better`; `BADCODE` → `coupon_invalid` (and one code per other coupon reason, listed in the README).
- Phone `790000009` → `account_suspended` (on login, and on any 🔒 call once signed in).

### Package titles

The API doesn't send a localised package title (API.md §2.3, `name` has no Arabic version). The app builds one from the **destination name + data + days**, using a shared helper `PackageTitle` (T-0.4).

| Package | Arabic | English |
|---|---|---|
| Data, 1 GB or more | `تركيا • 5 GB • 7 أيام` | `Turkey • 5 GB • 7 days` |
| Data, under 1 GB | `تركيا • 500 MB • 7 أيام` | `Turkey • 500 MB • 7 days` |
| Unlimited | `تركيا • غير محدودة • 7 أيام` | `Turkey • Unlimited • 7 days` |

Rules:
- The destination name comes from `Destination.name` on package pages, and from `order.package.destination.name` on orders. Both are already localised by the API through `Accept-Language`.
- Data comes from `data_gb` / `data_mb`. Days come from `days`. Digits are always Western.
- The days part uses an ICU plural in the ARB files: Arabic has different forms for 1, 2, 3–10 and 11+.
- If the destination is missing, the API's `name` is used as a fallback.
- The title is used in the checkout summary, the sticky CTA, order cards, 06/06a, order details and the WhatsApp prefilled message.

---

## Phase 0: Foundation

- [x] **T-0.1: Packages, fonts and asset folders**
  - **Files:** `pubspec.yaml`; `assets/fonts/` (IBM Plex Sans Arabic and IBM Plex Sans, weights 400/500/600/700); `assets/images/`; `assets/icons/whatsapp.svg`; `assets/mock_api/` (empty for now).
  - **Packages:** the MVP packages from PLAN §4: `webview_flutter`, `url_launcher`, `device_info_plus`, `package_info_plus`, `qr_flutter`, `cached_network_image`, `flutter_svg`, `material_symbols_icons`, `intl`, `shared_preferences`, `share_plus` (sharing and saving the QR image; no gallery plugin), `flutter_markdown_plus` (tutorial bodies, T-4.4; `flutter_markdown` is discontinued and names this as its replacement) and `shimmer`.
  - **Screens:** none. **API:** none. **Depends on:** none.
  - **Fonts:** if the font files can't be downloaded during this task, leave `assets/fonts/` with the expected file names listed in `pubspec.yaml`, and the owner adds the files manually. The task isn't done until the files are in place.
  - **Done when:**
    - `flutter pub get` succeeds.
    - The fonts are registered.
    - The app still builds and runs on Android and iOS.

- [x] **T-0.2: Theme**
  - **Files:** `lib/core/theme/app_colors.dart`, `app_text_styles.dart`, `app_tokens.dart` (spacing and radius), `app_shadows.dart`, `app_theme.dart` (with `ThemeExtension`s); `lib/main.dart` (use the theme).
  - **Screens:** design system (PLAN §2). **API:** none. **Depends on:** T-0.1.
  - **Done when:**
    - Every token in PLAN §2.1–2.5 exists.
    - `ColorScheme` and `TextTheme` are mapped as in §2.
    - The theme is built per locale and follows the current locale (taken as a parameter until T-0.12 provides the locale provider):
      - Arabic uses IBM Plex Sans Arabic, with IBM Plex Sans as fallback.
      - English uses IBM Plex Sans, with IBM Plex Sans Arabic as fallback.
    - The theme tests cover both locales.

- [x] **T-0.3: Formatters and bidi helpers**
  - **Files:** `lib/core/utils/formatters.dart`, `lib/core/utils/bidi.dart`, `test/core/utils/formatters_test.dart`.
  - **What they handle:**
    - Money `{amount, currency}` → "9.50 د.أ" / "9.50 JOD".
    - Bytes → "1.2 GB" / "850 MB".
    - Dates and "days left".
    - Western digits in both languages.
    - An LTR wrapper for numbers, phones and codes inside RTL text.
  - **Screens:** none. **API:** API.md §1.3–1.4 (money and date formats). **Depends on:** T-0.1.
  - **Done when:**
    - Unit tests cover JOD, values under 1 GB, unlimited, zero, and Arabic locale output with Western digits.

- [x] **T-0.4: Package title helper**
  - **Files:** `lib/core/utils/package_title.dart`, `lib/l10n/app_ar.arb`, `lib/l10n/app_en.arb` (keys for the title pattern, GB/MB/unlimited, and the days plural), `test/core/utils/package_title_test.dart`.
  - **Screens:** 02, 03, 04, 06, 06a, 11.1, 11.1.1. **API:** the `Package` fields `type`, `data_gb`, `data_mb`, `days`, `name` (API.md §2.3). **Depends on:** T-0.3.
  - **Done when:**
    - The output matches the table in "Package titles" above for data, under-1 GB and unlimited, in ar and en.
    - The Arabic plural forms are right for 1, 2, 3, 7, 11 and 30 days.
    - It falls back to `name` when there's no destination.

- [x] **T-0.5: Build-time config and the mock flag**
  - **Files:** `lib/core/config/app_config.dart` (`API_BASE_URL`, `USE_MOCK_API`), `lib/core/config/api_mode_provider.dart`, `README.md` (how to run with the mock or the real API).
  - **Screens:** none. **API:** none. **Depends on:** none.
  - **Done when:**
    - `useMockApi` is `true` when `USE_MOCK_API=true`, or when no `API_BASE_URL` is given.
    - It's exposed through one provider.
    - The README shows both run commands.

- [x] **T-0.6: API envelope, errors and money model**
  - **Files:**
    - `lib/core/network/api_response.dart`: `{status, message, data}`.
    - `lib/core/network/api_exception.dart`: HTTP status, `error_code`, `message`, `errors` map, and the optional `data`.
    - `lib/core/models/money.dart`.
    - `lib/core/models/pagination.dart`.
    - Tests for each.
  - **Screens:** none. **API:** API.md §1.2, §1.3, §1.5, §1.7. **Depends on:** T-0.5.
  - **Done when:**
    - The success envelope, the error envelope (with and without `errors` / `data`) and pagination parse correctly.
    - An unknown `error_code` is kept as-is.
    - Non-JSON responses map to a generic `server_error`.

- [x] **T-0.7: Dio client and interceptors**
  - **Files:** `lib/core/network/dio_provider.dart`; in `lib/core/network/interceptors/`: `client_headers_interceptor.dart`, `auth_token_interceptor.dart`, `session_expiry_interceptor.dart`, `update_required_interceptor.dart`, `logging_interceptor.dart`.
  - **Porting:** port **only these interceptors** from `../jawroam-app-old`, and adapt them to the new envelope and error codes. Nothing else from the old app is ported: its auth, OTP, checkout and HyperPay code targets the old `mobile-api` contract.
  - **What they do:**
    - Send `Accept`, `Accept-Language`, `X-Platform`, `X-App-Version` and `X-Device-Model` on every request. Platform, version and model come from a `ClientInfo` value passed in (a fixed test value here; T-0.8 provides the real one).
    - Add `Bearer` when there's a token.
    - On `401 unauthenticated` or `403 account_suspended`: call the `onSignedOut(reason, message)` callback. On `426 update_required`: call `onUpdateRequired`. The callbacks are plain functions passed in; this task only exposes them. T-0.11 wires the session and T-0.14 the router.
    - Read `Accept-Language` from a locale getter passed in (wired to `localeProvider` in T-0.12).
    - Map every error to `ApiException`.
  - **Screens:** none. **API:** API.md §1.1, §1.6, §1.7. **Depends on:** T-0.6.
  - **Done when:**
    - Tests with a mocked Dio adapter show the headers on a request, the error mapping, and the 401, 403 `account_suspended` and 426 callbacks.

- [x] **T-0.8: Device and app info**
  - **Files:** `lib/core/utils/device_info.dart` (platform, app version, device model), `lib/core/utils/launchers.dart` (open a URL, open WhatsApp with a prefilled message).
  - **Screens:** none. **API:** headers from API.md §1.1. **Depends on:** T-0.1, T-0.7.
  - **Done when:**
    - It provides the real `ClientInfo` to the client-headers interceptor from T-0.7.
    - The launchers fail gracefully when the URL is missing or can't be opened.

- [x] **T-0.9: Mock API fixtures** *(must be done early: every mock repository reads these)*
  - **Files:** `assets/mock_api/` (registered in `pubspec.yaml`) and `assets/mock_api/README.md`. Every file holds a **full response body including the envelope**, exactly as in API.md:
    - **Config and catalogue:**
      - `app_config.json` (both flags `false`, with `links.devices_url`)
      - `destinations_country.json`, `destinations_region.json`, `destinations_global.json`
      - `home.json` includes one banner of each `link.type`, including a `package` link with `link.destination`.
      - `destination_country.json`: data packages, eSIM Access unlimited offers for 3/7/14/30 days with `daily_cap.period = "day"`, one `best_value`, and `covering_regions`.
      - `destination_region.json`: `covered_countries`, and a Roamify-style unlimited offer (one offer for its own duration) with `daily_cap.period = "day"` (B-8.1).
      - `tutorials_install_ios.json`, `tutorials_install_android.json`
    - **Auth:**
      - `auth_register.json` (200, `{phone, whatsapp_available}` only: no user and no token)
      - `auth_otp_send.json`
      - `auth_otp_verify_register.json` (201, `{token, user}` with `phone_verified: true`), `auth_otp_verify_reset.json`
      - `auth_login.json`
      - `auth_reset_password.json`
      - `auth_me.json`
    - **Account:** `profile.json`, `empty_ok.json`.
    - **Checkout:**
      - `checkout_options.json` (CliQ available, no coupon: `coupon: null`)
      - `checkout_options_unavailable.json`: one variant per `unavailable_reason`, or one file with a key per reason.
      - `checkout_options_coupon.json`: one variant per coupon state: applied, and one per `reason` in API.md §6.1 (all 200).
      - `orders_create.json`, `orders_create_coupon.json`
    - **Orders:**
      - `esims_list.json` (page 1, `has_more: true`), `esims_list_page2.json`, `esims_empty.json`
      - **Discount:** `esim_active_data.json` is an order **with a coupon** (`discount` filled: `coupon_code`, `original`, `package_discount: 0`, `coupon_discount` and `payment_discount`, with `original` minus the discounts equal to `price`). `esim_ready.json` is an order **without a discount** (`discount: null`). `esims_list.json` contains both.
      - One `GET /esims/{id}` fixture per state: `esim_awaiting_payment.json`, `esim_processing.json`, `esim_ready.json`, `esim_ready_preparing.json` (`install.available: false`), `esim_active_data.json` (with usage), `esim_active_unlimited.json` (`unlimited: true`), `esim_active_no_usage.json` (`usage: null`), `esim_expired.json`, `esim_cancelled.json` (`cancel_reason: rejected`), `esim_failed.json`.
    - **Errors** (`errors/<error_code>.json`): **one fixture for every `error_code` in API.md**, with the HTTP status and any `data` / `errors` that API.md gives it. At the time of writing that's:
      - Common (§1.7): `unauthenticated`, `account_suspended`, `not_found`, `validation_failed`, `invalid_client`, `update_required`, `too_many_requests`, `server_error`, `maintenance`.
      - Catalogue (§3): `destination_not_found`.
      - Auth (§4): `phone_taken`, `email_taken`, `otp_cooldown`, `otp_blocked`, `otp_send_failed`, `otp_invalid`, `otp_expired`, `otp_max_attempts`, `otp_not_found`, `invalid_credentials`, `too_many_attempts`, `invalid_reset_token`.
      - Account (§5): `wrong_password`, `password_unchanged`, `account_has_open_orders`.
      - Checkout (§6.1, §6.2): `package_not_found`, `days_required`, `cliq_unavailable`, `cliq_jordan_only`, `package_not_supported`, `cliq_disabled`, `cliq_daily_limit`, `currency_unavailable`, `coupon_invalid`, `coupon_expired`, `coupon_used_up`, `coupon_customer_limit`, `coupon_not_for_package`, `coupon_not_for_payment_method`.
      - Orders (§6.5): `order_not_found`.
    - **README:** lists which test input triggers which error (see "Mock and real API").
  - **Screens:** all MVP screens. **API:** every endpoint in API.md §3–§6. **Depends on:** T-0.6.
  - **Done when:**
    - Every endpoint in API.md §10 has at least one success fixture.
    - **Error fixtures are checked against API.md itself**, not against the list above: `test/mock_api/error_fixtures_test.dart` reads `docs/API.md`, collects every `error_code` that appears with an HTTP status (error-table rows like `| 409 | \`phone_taken\` |` and `**Errors:**` lines like `404 \`destination_not_found\``), and fails for any code with no `errors/<code>.json`, or a fixture whose status differs from API.md. A code added to API.md later makes this test fail until its fixture exists.
    - Field names and nesting match API.md exactly: prices are `{amount, currency}`, and keys are present with `null` values rather than missing.
    - A test loads every fixture and checks that it parses with `ApiResponse` / `ApiException`. The domain-model tests in later tasks parse the same fixtures.

- [x] **T-0.10: Mock infrastructure**
  - **Files:** `lib/core/mock/mock_fixtures.dart` (loads a fixture from assets), `lib/core/mock/mock_delay.dart`, `lib/core/mock/mock_errors.dart` (throws `ApiException` from an error fixture).
  - **Screens:** none. **API:** none. **Depends on:** T-0.9.
  - **Done when:**
    - A mock repository can return a success fixture's `data` or throw an error fixture as `ApiException`, with one line each.
    - The delay is configurable, and set to 0 in tests.

- [x] **T-0.11: Token storage and session**
  - **Files:** `lib/core/storage/secure_storage.dart` (the token **and the last known `User` as JSON**, saved together), `lib/core/session/session_provider.dart` (states: unknown, guest, signed in with `User`; methods to sign in with a token and user, update the cached user, sign out, and expire), `lib/core/models/user.dart` (with `toJson` for the cache).
  - **Screens:** none. **API:** the `User` object (API.md §2.1); token rules (§1.6). **Depends on:** T-0.7, T-0.9.
  - **Done when:**
    - The token and the cached user survive an app restart, and are always written and cleared together.
    - Sign-out clears both.
    - T-0.7's `onSignedOut` callback is wired here: `401 unauthenticated` moves the session to guest with a "session expired" reason; `403 account_suspended` moves it to guest with a "suspended" reason and the server's `message`.
    - `User` parses `auth_me.json` and round-trips through the cache.

- [x] **T-0.12: Locale**
  - **Files:** `lib/core/locale/locale_provider.dart` (Arabic by default, saved in `shared_preferences`), `lib/app/app.dart` (`MaterialApp.router` with theme and locale).
  - **Screens:** none. **API:** none yet (`PATCH /settings` is wired in T-5.4). **Depends on:** T-0.2, T-0.7.
  - **Done when:**
    - The app starts in Arabic RTL.
    - Switching to English changes direction immediately and survives a restart.
    - `Accept-Language` follows the current locale (the locale getter from T-0.7 is wired to this provider).

- [x] **T-0.13: App config (feature flags, links)**
  - **Files:**
    - `lib/core/config/remote_app_config.dart`: tolerant parsing of `features`, `links` (`devices_url`), `legal`, `support`, `min_app_version` and `store_urls`.
    - `lib/features/splash/data/app_config_repository.dart`: interface, mock and Dio implementations.
    - `lib/core/config/app_config_provider.dart`: `remoteAppConfigProvider` (the build config from T-0.5 keeps the name `appConfigProvider`).
    - Tests.
  - **Screens:** 00 (used by). **API:** `GET /app-config` (API.md §3.1). **Depends on:** T-0.10, T-0.7.
  - **Done when:**
    - Missing `features`, missing keys and non-boolean values all count as `false` (unit tests).
    - A missing `links.devices_url` gives `null` (T-1.13 then hides the device-check entry).
    - A failed request falls back to defaults.
    - `isUpdateRequired(appVersion, platform)` is tested.

- [x] **T-0.14: Router, shell and guards**
  - **Files:** `lib/app/router.dart`, `lib/app/app_shell.dart`, and placeholder pages for every MVP route in PLAN §1.2.
  - **What it covers:**
    - A `StatefulShellRoute` with 3 tabs: المتجر, شرائحي, حسابي.
    - An **auth redirect** that sends guests to `/auth/login?from=` for `[auth]` routes. The شرائحي (`/esims`) and حسابي (`/account`) **tab roots aren't redirected**: guests stay in the tab and see the in-tab login prompt (`GuestLoginPrompt`, T-0.19). Pushed routes under them (`/esims/:id`, `/account/edit`, …) are `[auth]`.
    - A **feature-flag redirect**: card routes go to `/store`, and payment-methods routes go to `/account`.
    - An update-required route.
    - The session-expired and suspended redirects: wired to T-0.7's callbacks through the session (T-0.11), they go to login with the right message ("session expired", or the server's suspended message).
    - T-0.7's `onUpdateRequired` callback, wired to the update-required route.
  - **Screens:** shell. **API:** none. **Depends on:** T-0.11, T-0.13.
  - **Done when:**
    - Every MVP route opens its placeholder.
    - `[auth]` routes redirect guests and return to `from` after sign-in; the شرائحي and حسابي tab roots open for guests without a redirect.
    - Card and payment-methods routes redirect while the flags are `false`.
    - These are covered by router tests.
    - Each tab keeps its own stack.

- [x] **T-0.15: Buttons, CTA bar, toast, price**
  - **Files:** in `lib/core/widgets/`: `app_button.dart` (primary, secondary, text, danger, whatsapp; loading and disabled states), `sticky_cta_bar.dart`, `app_toast.dart`, `price_text.dart`.
  - **Screens:** used everywhere (for example 02, 04, 10). **API:** `Money` (§1.3). **Depends on:** T-0.2, T-0.3.
  - **Done when:**
    - They match the Stitch buttons: 48 px high, radius 12, and the pressed scale.
    - The loading state shows a spinner and text.
    - Leading and trailing icons flip in RTL.
    - Widget tests cover tap, the loading state and the disabled state.

- [x] **T-0.16: Top bar and tab bar**
  - **Files:** `lib/core/widgets/app_top_bar.dart` (centred title, RTL back, actions, optional subtitle), `lib/core/widgets/app_bottom_tab_bar.dart`, and wiring into `app_shell.dart`.
  - **Screens:** the shell of 01, 11.1 and 11; every pushed screen. **API:** none. **Depends on:** T-0.14.
  - **Done when:**
    - The active tab uses the secondary colour, a filled icon and the 16×4 indicator.
    - Back points the right way in both directions.
    - The layout matches the tab bar and top bars in Stitch.

- [x] **T-0.17: Text and search fields**
  - **Files:** `lib/core/widgets/app_text_field.dart` (label, fill and bordered variants, focus ring, error text, obscure toggle, LTR option), `lib/core/widgets/search_field.dart` (debounced, with a clear button).
  - **Screens:** 01, 01.1, 10, 11.2. **API:** none. **Depends on:** T-0.2.
  - **Done when:**
    - The error state shows field messages from a 422 `errors` map.
    - Search is debounced (tested).
    - LTR fields stay LTR in Arabic.

- [x] **T-0.18: Sheets, option cards and dialogs**
  - **Files:** `lib/core/widgets/app_bottom_sheet.dart` (with `showAppSheet()`), `selectable_option_card.dart` (radio style, badge, expandable body), `confirm_dialog.dart`.
  - **Screens:** 03 (sheet), 10.1.1, 11.3, 04. **API:** none. **Depends on:** T-0.2.
  - **Done when:**
    - The sheet has a 24 top radius, the handle, the title and close button, and the navy scrim.
    - The selected option card has a 2 px accent border on `#F0FDFA`.

- [x] **T-0.19: Feedback states**
  - **Files:** `lib/core/widgets/empty_state.dart`, `error_view.dart` (retry, `wifi_off`), `skeleton.dart` (row and card shapes), `result_screen.dart` (amber, green or red hero, title, subtitle, order-card slot, actions), `guest_login_prompt.dart` (built on `EmptyState`: icon, title, subtitle and a "Log in" button that opens `/auth/login?from=<current tab>`; the same widget on شرائحي and حسابي).
  - **Screens:** 01.1 (empty), 11.1a, 06, 06a, the guest state of 11.1 and 11. **API:** none. **Depends on:** T-0.15.
  - **Done when:** each one matches its Stitch use, and `ErrorView` shows the `ApiException` message with retry.

- [x] **T-0.20: Status badge and WhatsApp widgets**
  - **Files:** `lib/core/widgets/status_badge.dart`, `whatsapp_fab.dart`, `whatsapp_support_card.dart`.
  - **What they cover:**
    - `StatusBadge` shows `awaiting_payment`, `processing`, `ready`, `active` (pulsing dot), `expired`, `cancelled` and `failed`.
    - The WhatsApp widgets use `support.whatsapp_url` with an optional prefilled message, and are hidden when the URL is missing.
  - **Screens:** 01, 06, 11.1, 11.1.1, 11.6. **API:** `Order.status` (§2.4); `app-config.support` (§3.1). **Depends on:** T-0.8, T-0.13, T-0.15.
  - **Done when:** every status has its own colour and label in ar and en, and the FAB opens WhatsApp with the message.

- [x] **T-0.21: Widget gallery (debug only)**
  - **Files:** `lib/dev/widget_gallery_page.dart`, plus a debug-only route.
  - **Screens:** used to compare with the Stitch design system. **API:** none. **Depends on:** T-0.15–T-0.20.
  - **Done when:**
    - Every shared widget so far is shown in each of its states, with an ar/en switch.
    - The route isn't reachable in release builds.

---

## Phase 1: Browse (guest)

- [x] **T-1.1: Catalogue models**
  - **Files:** `lib/features/store/domain/destination.dart`, `home_data.dart` (banners, popular, tab counts), `lib/features/packages/domain/package.dart` (type, days, data_gb/mb, `daily_cap` with `period`, price, original price, best_value, popular, speed, operators, validity_starts), `destination_details.dart`, and tests.
  - **Screens:** 01, 01.1, 02, 03. **API:** `Destination` (§2.2), `Package` (§2.3), `GET /home`, `GET /destinations/{slug}` (§3.2, §3.4). **Depends on:** T-0.9.
  - **Done when:**
    - Every catalogue fixture parses.
    - Unknown enum values don't crash.
    - Offers are grouped into the Data and Unlimited tabs and into duration-chip counts (tested).

- [x] **T-1.2: Catalogue repository**
  - **Files:** `lib/features/store/data/catalogue_repository.dart` (interface, `MockCatalogueRepository`, `DioCatalogueRepository`, provider).
  - **Screens:** 01, 01.1, 02, 03. **API:** `GET /home`, `GET /destinations?type=&search=`, `GET /destinations/{slug}` (§3.2–3.4). **Depends on:** T-1.1, T-0.10, T-0.7.
  - **Done when:**
    - The mock filters `search` locally and returns 404 `destination_not_found` for an unknown slug.
    - A Dio test with a mocked adapter parses the same fixtures.

- [x] **T-1.3: Splash (00) and update-required**
  - **Files:** `lib/features/splash/presentation/splash_screen.dart`, `update_required_page.dart` (built on `ResultScreen`).
  - **Screens:** 00. **API:** `GET /app-config` (§3.1). **Depends on:** T-0.13, T-0.14, T-0.19.
  - **Done when:**
    - The splash matches Stitch: gradient, emblem, wordmark, tagline, loader and version.
    - It loads the config and then goes to `/store`.
    - It shows update-required when the version is below `min_app_version` or after any 426, with a link to `store_urls`.
    - If `/app-config` fails, the app still continues.
    - *(Restoring the session is added in T-2.3.)*

- [x] **T-1.4: Flags and destination rows**
  - **Files:** `lib/core/widgets/flag_avatar.dart` (sizes and overlapping stack), `destination_row.dart` ("من X د.أ", popular badge, chevron).
  - **Screens:** 01, 01.1, 02 (regional plans). **API:** `Destination.flag_url`, `from_price`, `is_popular`. **Depends on:** T-0.15, T-1.1.
  - **Done when:** it matches Stitch and handles a missing flag (regions show an icon).

- [x] **T-1.5: Tabs and promo carousel**
  - **Files:** `lib/core/widgets/underline_tabs.dart`, `promo_carousel.dart` (auto-advance every 5 s, pauses on touch, dots).
  - **Screens:** 01, 01.1, 02, 03. **API:** `home.banners[]` with `link` (§3.2). **Depends on:** T-0.2, T-0.8, T-0.14, T-1.1.
  - **Banner links** (API.md §3.2):
    - `country` / `region`: open the destination page from `link.destination` (`/store/country/:slug` or `/store/region/:slug`, chosen by `link.destination.type`).
    - `package`: open the **package's destination page** from `link.destination` the same way, passing `package_id` (`link.value`) so the page preselects that package. If the package isn't in the list, the page opens normally with its default selection.
    - `url`: open in the browser. `none`: do nothing.
    - A link with a missing `destination` does nothing; it never crashes.
  - **Done when:**
    - Tapping a banner follows the rules above for every `link.type`, including `package` (tested with a `home.json` fixture that has one banner of each type).
    - The carousel works in RTL.

- [x] **T-1.6: Compat banner**
  - **Files:** `lib/core/widgets/compat_banner.dart` (supported, unknown, unsupported), `lib/features/device_check/domain/compat_state.dart`.
  - **Screens:** 01, 02a, 02b, 03a, 03b. **API:** none (the MVP has no device-check API); `app-config.links.devices_url` decides whether "Check" shows. **Depends on:** T-0.15, T-0.13.
  - **Done when:** all 3 variants match Stitch, the MVP always shows "unknown", tapping opens `/device-check`, and the banner's "Check" link is hidden when `links.devices_url` is `null`.

- [x] **T-1.7: Store, guest (01)**
  - **Files:** `lib/features/store/presentation/store_page.dart`, `store_controller.dart`, `widgets/`.
  - **What it shows:** the header with a Login button, search (opens 01.1), the compat banner, the carousel, the Countries / Regions / Global tabs with the popular list, "Show all countries (+N)" from `tabs.countries.count`, and the WhatsApp FAB.
  - **Screens:** 01. **API:** `GET /home`, `GET /destinations?type=` (§3.2, §3.3). **Depends on:** T-1.2, T-1.4, T-1.5, T-1.6, T-0.17, T-0.20.
  - **Done when:**
    - It matches Stitch 01 in ar and en.
    - Skeleton and error states work.
    - Rows open `/store/country/:slug` or `/store/region/:slug`.

- [x] **T-1.8: All destinations (01.1)**
  - **Files:** `lib/features/store/presentation/all_destinations_page.dart`, `all_destinations_controller.dart`.
  - **Screens:** 01.1. **API:** `GET /destinations?type=&search=` (§3.3). **Depends on:** T-1.7.
  - **Done when:**
    - It has a sticky search, 3 tabs and a count line.
    - The no-results state links to the other tabs.
    - The `?tab=` query opens the right tab.

- [x] **T-1.9: Hero strip and chips**
  - **Files:** `lib/core/widgets/hero_strip.dart`, `glass_chip.dart`, `info_chip.dart`.
  - **Screens:** 02, 03. **API:** `Destination.image_url`, `flag_url`, `countries_count`; `Package.operators`, `speed`. **Depends on:** T-1.4.
  - **Done when:** it matches Stitch with and without an image, in both directions.

- [x] **T-1.10: Package card and duration chips**
  - **Files:** `lib/core/widgets/package_card.dart`, `best_value_badge.dart`, `duration_chips.dart`.
  - **What the card shows:**
    - The data amount (LTR), or "غير محدودة ∞".
    - Days.
    - The daily cap: "1 GB بسرعة عالية" plus "يومياً" (daily) only when `daily_cap.period = "day"`, then `after_cap`.
    - The price, with the original price struck through when there's one.
    - The selected state and the gold badge.
  - **Screens:** 02, 03. **API:** `Package` (§2.3). **Depends on:** T-0.15, T-1.1.
  - **Done when:** the card covers data, data under 1 GB, unlimited with `period = "day"` (both providers since B-8.1), unlimited with `period = null` (kept as a fallback: no "per day"), and best value; and the chips show counts.

- [x] **T-1.11: Country packages (02, 02a, 02b)**
  - **Files:** `lib/features/packages/presentation/destination_packages_page.dart`, `destination_packages_controller.dart`, `widgets/covering_regions.dart`.
  - **What it shows:** the hero, the compat banner, the Data / Unlimited tabs, duration chips, selectable package cards, the "regional plans that cover this country" list, feature icons, and the sticky "Continue • price" CTA.
  - **Screens:** 02, 02a, 02b. **API:** `GET /destinations/{slug}` (§3.4). **Depends on:** T-1.9, T-1.10, T-1.6.
  - **Done when:**
    - It matches Stitch 02 / 02a / 02b.
    - The first offer is preselected, unless a `package_id` query parameter (from a package banner, T-1.5) matches an offer in the list.
    - Continue goes to `/checkout?package_id=&days=`, **always with the offer's `days`** (the server ignores it when it isn't needed, API.md §6.1). The app never parses `offer_id`; it's only a list key.
    - A tab with no packages is hidden.

- [x] **T-1.12: Region and global packages (03, 03a, 03b) and the covered-countries sheet**
  - **Files:** `lib/features/packages/presentation/widgets/covered_countries_sheet.dart` (with search), plus region handling in the T-1.11 page.
  - **Screens:** 03, 03a, 03b. **API:** `GET /destinations/{slug}` (`covered_countries`) (§3.4). **Depends on:** T-1.11, T-0.18.
  - **Done when:**
    - The "Covered countries (N)" button opens the searchable sheet.
    - Duration chips show on both the Data and Unlimited tabs, the same as on 02 (eSIM Access regional unlimited packages come as 4 offers each, so the chips filter them).
    - It matches Stitch 03 and the banner variants.

- [x] **T-1.13: In-app web view and the device-check entry (09)**
  - **Files:** `lib/core/widgets/app_web_view_page.dart` (close button, centred title, 3 px progress bar, error state with retry), `lib/features/device_check/presentation/device_check_page.dart`.
  - **Screens:** 09 (MVP web-view entry), 10.4b (the error state, reused in T-2.12). **API:** `app-config.links.devices_url` (§3.1), already localised by the server. **Depends on:** T-0.16, T-0.19, T-0.13.
  - **Done when:**
    - `/device-check` opens `links.devices_url`. After a language switch the app reloads `/app-config`, so the URL follows the current language.
    - When `devices_url` is `null`, the compat banner's "Check" link and the device-check entry are hidden instead of opening a broken page.
    - Losing the connection shows the 10.4b-style error with retry.

---

## Phase 2: Auth

- [x] **T-2.1: Auth models**
  - **Files:** `lib/features/auth/domain/otp.dart` (`OtpPurpose` register / reset, `OtpChannel`, `OtpSendResult` with `resend_cooldown`, `sends_remaining`, `blocked_until`), `auth_result.dart` (token + user, reset token), `registration.dart` (`RegistrationDraft`: name, email, phone, password, accept_terms; kept in memory between 10.1 and 10.1.2, see T-2.6), and tests.
  - **Screens:** 10–10.3. **API:** API.md §4.1–4.5. **Depends on:** T-0.9, T-0.11.
  - **Done when:**
    - Every auth fixture parses.
    - The `data` timing on `otp_cooldown` / `otp_blocked` errors is readable from `ApiException`.

- [x] **T-2.2: Auth repository**
  - **Files:** `lib/features/auth/data/auth_repository.dart` (interface, `MockAuthRepository`, `DioAuthRepository`, provider). Methods: register, sendOtp, verifyOtp, login, resetPassword, logout, me.
  - **Sign-up is two calls** (API.md §4.1, §4.3): `register(RegistrationDraft)` only checks the form and returns `{phone, whatsappAvailable}`; `verifyOtp(phone, code, purpose, {RegistrationDraft? draft})` sends the draft's fields with the code when `purpose = register`, and returns `{token, user}`. The draft is required for `register` and not sent for `reset`.
  - **How the mock behaves:**
    - `register` creates nothing; the account appears in the mock only when `verifyOtp` with `register` succeeds, as on the server.
    - It remembers sends per phone, so the cooldown and the block after 4 sends behave like the server.
    - The trigger inputs from the README return each error.
  - **Screens:** 10–10.3. **API:** `POST /auth/register`, `/auth/otp/send`, `/auth/otp/verify`, `/auth/login`, `/auth/reset-password`, `/auth/logout`, `GET /auth/me` (§4). **Depends on:** T-2.1, T-0.10.
  - **Done when:** every method has a mock test and a Dio test with a mocked adapter, including a test that `verifyOtp` for `register` sends every draft field and for `reset` sends none.

- [x] **T-2.3: Session restore and sign-in flow**
  - **Files:** `lib/core/session/session_provider.dart` (restore with `/auth/me` at Splash, sign in after login / verify / reset, logout), `lib/features/splash/presentation/splash_screen.dart`.
  - **Screens:** 00. **API:** `GET /auth/me`, `POST /auth/logout` (§4.6, §4.7). **Depends on:** T-2.2, T-1.3.
  - **Done when:**
    - With a valid token, the app starts signed in.
    - With an invalid token, it starts as a guest without an error screen.
    - With no network and a token, it starts signed in with the **cached `User`** from secure storage (T-0.11), and refreshes it from `/auth/me` once the network is back.
    - A successful `/auth/me` updates the cached user.
    - A 403 `account_suspended` from `/auth/me` signs the user out and shows the server's message.
    - Logout clears everything.

- [x] **T-2.4: Phone and password fields**
  - **Files:** `lib/core/widgets/phone_field.dart` (+962 block, 9-digit LTR input, read-only "موثّق" variant, normalises to E.164), `password_field.dart`, `password_strength_meter.dart`, `match_hint.dart`, `rule_chip.dart`, `lib/core/utils/phone.dart`, and tests.
  - **Screens:** 10, 10.1, 10.2, 10.3, 11.2, 11.4. **API:** phone input rules (§4 intro). **Depends on:** T-0.17.
  - **Done when:**
    - The phone input accepts `79…`, `079…` and pasted `+962…`, and outputs E.164 (tested).
    - The meter has 4 levels (tested).
    - It matches Stitch.

- [x] **T-2.5: Login (10)**
  - **Files:** `lib/features/auth/presentation/login_page.dart`, `login_controller.dart`.
  - **Screens:** 10. **API:** `POST /auth/login` (§4.4). **Depends on:** T-2.3, T-2.4.
  - **Done when:**
    - Errors are handled:
      - `invalid_credentials` shows an inline error.
      - `too_many_attempts` shows the minutes left from `data.retry_after`.
      - `account_suspended` (403) shows the server's message with WhatsApp support; no token is stored.
    - Success returns to `from`.
    - The page has the EN/ع language pill, "Forgot password?", "Create account" and the Terms / Privacy links. There's no "Remember me": tokens don't expire, so the user always stays signed in until logout.

- [x] **T-2.6: Sign up (10.1)**
  - **Files:** `lib/features/auth/presentation/register_page.dart`, `register_controller.dart`.
  - **Screens:** 10.1. **API:** `POST /auth/register` (§4.1). **Depends on:** T-2.4, T-2.2.
  - **Done when:**
    - The CTA is never disabled for an incomplete form, only while the request is in flight (with its spinner). A tap with a field missing or wrong shows each field's error under it, turns the unticked terms box red with "لازم توافق على الشروط والأحكام عشان تكمّل", and scrolls to the first problem. The same holds for login, 10.1.2, 10.2, 10.3 and 11.4. The terms checkbox is sent as `accept_terms`.
    - 422 errors show on their fields.
    - `phone_taken` and `email_taken` show on their fields.
    - Success (200, no account yet) keeps the form as a `RegistrationDraft` in a provider **in memory only** (never written to storage, since it holds the password), together with the returned `phone` and `whatsapp_available`, and calls an `onChecked` callback. (T-2.8 wires that callback to open the OTP sheet.)
    - The draft is cleared when the user leaves the sign-up flow, or when the app is killed.
    - The page can show a field error passed in from outside (used by T-2.9 to return with `phone_taken` / `email_taken`), keeping the other fields filled in. A widget test sets one directly.

- [x] **T-2.7: OTP input and resend timer**
  - **Files:** `lib/core/widgets/otp_input.dart`, `resend_timer.dart`, and tests.
  - **Screens:** 10.1.2. **API:** `resend_cooldown` (§4.2). **Depends on:** T-0.2.
  - **Done when:**
    - OTP input has 6 LTR boxes, auto-advance, backspace, paste, autofill hints and an error state (widget tests).
    - The timer counts down from the server value.

- [x] **T-2.8: OTP method sheet (10.1.1, 10.1.1b)**
  - **Files:** `lib/features/auth/presentation/otp_method_sheet.dart`, `otp_send_controller.dart`.
  - **Screens:** 10.1.1, 10.1.1b. **API:** `POST /auth/otp/send` (§4.2). **Depends on:** T-2.2, T-0.18, T-2.6.
  - **Done when:**
    - Sign-up's `onChecked` callback (T-2.6) opens this sheet with the draft's `phone` and `whatsapp_available`.
    - The phone chip has "Edit".
    - **Sign-up:** WhatsApp is recommended, or hidden when the register response said `whatsapp_available: false`.
    - **Forgot password:** both channels are always shown, with WhatsApp recommended, because there's no `whatsapp_available` for that flow. The server falls back to SMS when WhatsApp isn't available, and the sheet shows the `channel` it returned.
    - `otp_cooldown` and `otp_blocked` show the 10.1.1b banner using the server's `resend_cooldown` / `blocked_until`, with the CTA disabled.
    - Success opens 10.1.2.

- [x] **T-2.9: Verify OTP (10.1.2)**
  - **Files:** `lib/features/auth/presentation/verify_otp_page.dart`, `verify_otp_controller.dart`.
  - **Screens:** 10.1.2. **API:** `POST /auth/otp/verify`, `POST /auth/otp/send` for resend (§4.2, §4.3). **Depends on:** T-2.7, T-2.8.
  - **Done when:**
    - `purpose=register` sends the code with the `RegistrationDraft` (T-2.6). The 201 response creates the account and signs the user in (token and user cached together, T-0.11), then the app clears the draft and returns to `from` or the Store.
    - With `purpose=register` and no draft in memory (for example after the app was restarted), the page goes back to 10.1 instead of calling the API.
    - `email_taken` or `phone_taken` goes back to 10.1 with the error on that field and the other fields still filled in (through T-2.6's field-error input); `validation_failed` also goes back to 10.1 with the field errors.
    - `purpose=reset` goes to 10.3 with the `reset_token`.
    - Errors are handled: `otp_invalid` shows the attempts left, `otp_expired` offers resend, `otp_max_attempts` requires a new code, `otp_not_found` goes back.
    - "Send by SMS instead" works.

- [x] **T-2.10: Forgot password (10.2)**
  - **Files:** `lib/features/auth/presentation/forgot_password_page.dart`.
  - **Screens:** 10.2. **API:** `POST /auth/otp/send` with `purpose=reset` (§4.2). **Depends on:** T-2.8, T-2.9.
  - **Done when:** Continue opens the OTP sheet with both channels and then 10.1.2 with `purpose=reset`; it has the WhatsApp support pill; and it matches Stitch.

- [x] **T-2.11: New password (10.3)**
  - **Files:** `lib/features/auth/presentation/reset_password_page.dart`.
  - **Screens:** 10.3. **API:** `POST /auth/reset-password` (§4.5). **Depends on:** T-2.9, T-2.4.
  - **Done when:**
    - It has the strength meter, live match feedback and the rules chip.
    - Success signs the user in directly.
    - `invalid_reset_token` sends the user back to 10.2 with a message.

- [x] **T-2.12: Legal web views (10.4, 10.4a, 10.4b)**
  - **Files:** `lib/features/legal/presentation/legal_page.dart` (uses `AppWebViewPage`).
  - **Screens:** 10.4, 10.4a, 10.4b. **API:** `app-config.legal.terms_url` / `privacy_url` (§3.1). **Depends on:** T-1.13, T-0.13.
  - **Done when:**
    - `/legal/terms` and `/legal/privacy` open as full-screen dialogs.
    - The URLs follow the current language.
    - The error state matches 10.4b.

- [x] **T-2.13: Logged-in Store header (01a)**
  - **Files:** `lib/features/store/presentation/store_page.dart`.
  - **Screens:** 01a. **API:** none. **Depends on:** T-2.3, T-1.7.
  - **Done when:**
    - The Login button is hidden when signed in.
    - The bell stays hidden (notifications are Post-MVP).
    - The header matches 01a.

---

## Phase 3: Purchase (CliQ only, with promo codes)

- [x] **T-3.1: Checkout and order models**
  - **Files:**
    - `lib/features/checkout/domain/checkout_options.dart`: methods with `available`, `unavailable_reason`, `original`, `package_discount`, `coupon_discount`, `payment_discount`, `payment_discount_percent`, `total` and the per-method `coupon` state (`applied`, `reason`, `percentage`, `reduced_by_floor`); the top-level `coupon.code`; `contact.phone`.
    - `lib/features/checkout/domain/order.dart`, shared with eSIMs: status, `cancel_reason`, `payment_method`, price, the package with destination, the `cliq` block, the optional `discount` block (`coupon_code`, `original`, `package_discount`, `coupon_discount`, `payment_discount`), and the `esim` block with install and usage.
    - Tests.
  - **Screens:** 04, 04b, 06, 06a, 11.1, 11.1.1. **API:** `Order` (§2.4), `GET /checkout/options` (§6.1). **Depends on:** T-0.9, T-1.1.
  - **Done when:**
    - Every checkout and `esim_*` fixture parses, including the coupon variants.
    - Unknown statuses and unknown coupon reasons fall back safely.
    - `coupon` may be `null`; `discount`, `esim.expires_at` and `usage` may be `null`.

- [x] **T-3.2: Checkout repository**
  - **Files:** `lib/features/checkout/data/checkout_repository.dart` (interface, mock, Dio, provider). Methods: `options(packageId, days, {couponCode})`, `createOrder(packageId, days, {couponCode})`. Both always send `days`.
  - **How the mock behaves:**
    - It remembers that a CliQ order was created "today" and returns `cliq_daily_limit` (429) for a second one.
    - It returns `days_required` when an unlimited per-day offer has no `days`.
    - Coupon trigger codes from the mock README: one that applies, one beaten by the package discount (`coupon_package_offer_better`), and one per `CouponService` reason. In `options` they return 200 with the reason; in `createOrder` the error reasons throw the 422 error fixture.
  - **Screens:** 04, 04b. **API:** `GET /checkout/options`, `POST /orders` (§6.1, §6.2). **Depends on:** T-3.1, T-0.10, T-0.7.
  - **Done when:** mock and Dio tests pass, the mock enforces the daily limit, and a Dio test checks that `coupon_code` is sent only when given and `days` always.

- [x] **T-3.3: Orders repository**
  - **Files:** `lib/features/esims/data/orders_repository.dart` (interface, mock, Dio, provider). Methods: list(page, status), get(id).
  - **How the mock behaves:**
    - The list paginates.
    - `get` can be set to move an order from `awaiting_payment` to `processing` to `ready` (first with `install.available = false`, then `true`) over a few calls, to exercise the polling on 06, 06a and 11.1.1b.
  - **Screens:** 06, 06a, 11.1, 11.1.1. **API:** `GET /esims`, `GET /esims/{id}` (§6.4, §6.5). **Depends on:** T-3.1, T-0.10, T-0.7.
  - **Done when:** mock and Dio tests pass, and the mock returns 404 `order_not_found` for an unknown id.

- [x] **T-3.4: Copy row and device compat row**
  - **Files:** `lib/core/widgets/copy_row.dart` (copies to the clipboard and shows a toast), `device_compat_row.dart`.
  - **Screens:** 04, 04a, 04b, 11.1.1a. **API:** none. **Depends on:** T-0.15, T-1.6.
  - **Done when:** it matches Stitch, copied values have no bidi marks, and the toast appears.

- [x] **T-3.5: Checkout (04, 04a)**
  - **Files:** `lib/features/checkout/presentation/checkout_page.dart`, `checkout_controller.dart` (state machine: loading → options → submitting → CliQ details, plus error states), `checkout_errors.dart`.
  - **What it shows:**
    - An order summary using the package title, with "Change" going back.
    - The device row (04a warning).
    - The read-only WhatsApp phone from `contact.phone`, with the "we'll send the eSIM on WhatsApp" helper. **No email field.**
    - The CliQ card with its discount badge.
    - The price summary: package price (`original`), package discount, coupon discount, payment discount (each line only when above 0), and total. The sticky total with "Pay now".
    - A slot for the promo-code row (T-3.6).
  - **How it handles methods:**
    - The card option is never shown while `features.card_payment` is `false`.
    - An unavailable CliQ (any `unavailable_reason`, including `cliq_jordan_only`) is **shown disabled** with a message for its reason, and "Pay now" is disabled. It's never hidden.
    - When no method is available, it shows an error state with WhatsApp.
  - **Screens:** 04, 04a. **API:** `GET /checkout/options` (§6.1). It doesn't call `/auth/me`. **Depends on:** T-3.2, T-3.4, T-0.18, T-0.4, T-2.3.
  - **Done when:**
    - It matches Stitch 04 / 04a, without the email field, Apple Pay or the CliQ countdown.
    - Guests are sent to login and come back with the same query.
    - Every `unavailable_reason` has an ar/en message.
    - The state machine is covered by widget tests.

- [x] **T-3.6: Promo code (04)**
  - **Files:** `lib/features/checkout/presentation/widgets/promo_code_row.dart`, `checkout_controller.dart` (coupon state), `lib/l10n/app_ar.arb`, `app_en.arb` (a message per coupon reason).
  - **What it shows:** the collapsed row "عندك كود خصم؟" (have a promo code?) from Stitch 04. Expanded: a text field and "Apply". Applied: the code as a chip with "Remove", and the coupon line in the price summary.
  - **How it works:**
    - "Apply" reloads `GET /checkout/options` with `coupon_code`. The code is trimmed and upper-cased before sending.
    - `coupon.applied = true`: the code is kept, and the prices update from the response.
    - `coupon.applied = false`: the message for `coupon.reason` shows under the field, and the prices stay without the coupon. The three non-error reasons (`coupon_package_offer_better`, `coupon_no_saving`, `coupon_below_minimum_price`) are worded as information, not errors.
    - "Remove" reloads the options without the code.
    - `POST /orders` sends `coupon_code` only when the last options response had `applied = true`. If it fails with a coupon error (422 `coupon_*`), the app shows that message under the field, removes the code and reloads the options; the user then taps "Pay now" again.
    - "Apply" and "Pay now" are disabled while a request is in flight.
  - **Screens:** 04 (promo row). **API:** `GET /checkout/options` and `POST /orders` with `coupon_code` (§6.1, §6.2). **Depends on:** T-3.5, T-0.17.
  - **Done when:**
    - It matches the Stitch 04 promo row in ar and en.
    - Every coupon reason in API.md §6.1 has an ar/en message.
    - Widget tests cover apply → applied, apply → each kind of reason, remove, and a coupon error on "Pay now".

- [x] **T-3.7: CliQ details (04b)**
  - **Files:** `lib/features/checkout/presentation/widgets/cliq_details.dart`, `checkout_controller.dart`.
  - **What it shows:**
    - After `POST /orders`, the CliQ card expands: Alias and Amount, each in a `CopyRow`, plus the 3-step guide.
    - A note that CliQ orders have a daily limit, without a number (it's an admin setting, API.md §6.3).
    - **No countdown.**
    - The CTA becomes "Complete order" and goes to 06.
  - **Error handling** (a message for every `POST /orders` code in API.md §6.2, all in both ARB files):
    - `cliq_daily_limit`: a message with no retry.
    - `cliq_unavailable`, `cliq_jordan_only`, `package_not_supported`, `cliq_disabled`: their own messages, and "Pay now" stays disabled.
    - `coupon_*` (6 codes): handled by T-3.6.
    - `currency_unavailable`: "try again later" with retry.
    - `package_not_found`: "this package is no longer available" with "Back to store".
    - `days_required`, `validation_failed`: a generic message with "Back to package".
    - **Any other or unknown code:** a generic error with the server's `message`, retry, and WhatsApp support.
    - If the response is lost, the app checks `GET /esims?status=awaiting_payment` before retrying.
    - "Pay now" is disabled while the request is in flight.
  - **Screens:** 04b. **API:** `POST /orders` (§6.2), `GET /esims?status=awaiting_payment` (§6.4). **Depends on:** T-3.6, T-3.3.
  - **Done when:**
    - It matches Stitch 04b without the countdown pill.
    - A double tap creates one order.
    - A widget test drives every `POST /orders` error fixture and an unknown code, and each shows the right message.

- [x] **T-3.8: Install card**
  - **Files:** `lib/core/widgets/install_card.dart`, `qr_view.dart` (save through `share_plus`); `ios/Runner/Info.plist`; `ios/Runner/ar.lproj/InfoPlist.strings` and `ios/Runner/en.lproj/InfoPlist.strings` (added to the Runner target in Xcode).
  - **Saving the QR image:** "Save image" renders the QR to a PNG and opens the system share sheet with `share_plus`. The user saves it from there ("Save Image" on iOS, Photos or Files on Android). No gallery plugin and no Android storage permission are used.
    - **iOS:** the share sheet's "Save Image" needs `NSPhotoLibraryAddUsageDescription` (add-only access). Give the text in both languages through `InfoPlist.strings`, for example ar "لحفظ رمز QR الخاص بشريحتك في الصور" and en "To save your eSIM QR code to Photos". Make sure `CFBundleLocalizations` lists `ar` and `en`.
    - **Android:** no permission needed.
  - **What it shows:**
    - Quick install, opening `ios_install_url` / `android_install_url` for the current platform.
    - The QR from `lpa`, with `qr_image_url` as a fallback.
    - The install-steps row.
    - An installed or reinstall note.
    - A "being prepared" state when `install.available = false`.
  - **Screens:** 06a, 11.1.1b, 11.1.1c. **API:** `esim.install` (§2.4). **Depends on:** T-0.15, T-3.1.
  - **Done when:**
    - It matches Stitch in the not-installed and installed states.
    - "Save image" opens the share sheet with the PNG on Android and iOS, and saving to Photos on iOS shows the permission text in the current language.
    - `share_url` can be shared.

- [x] **T-3.9: Order received, CliQ pending (06)**
  - **Files:** `lib/features/checkout/presentation/payment_pending_page.dart`, `order_polling_controller.dart`.
  - **What it shows:**
    - `ResultScreen` with the amber clock, "We received your order", and the subtitle **"We'll confirm your order as soon as we receive the transfer."** (ar: "رح نأكد طلبك أول ما يوصلنا التحويل."). The design's "التأكيد بياخذ عادة أقل من دقيقة" (usually under a minute) is not used.
    - The WhatsApp chip under the subtitle: the user's phone (LTR) with the WhatsApp icon, where the eSIM will be sent.
    - An order card with "Awaiting confirmation".
    - "Track order" (to `/esims/:id`), the WhatsApp link "transferred and no eSIM?" with the order number prefilled, and "Back to store".
  - **How polling works:**
    - It polls `GET /esims/{id}` at most every 15 s, only while the page is visible.
    - `ready` or `active` moves to 06a.
    - `cancelled` or `failed` moves to `/checkout/failed/:orderId` (its placeholder exists from T-0.14; the page is T-3.10).
  - **Screens:** 06. **API:** `GET /esims/{id}` (§6.5). **Depends on:** T-3.3, T-3.7, T-0.19, T-0.20.
  - **Done when:**
    - It matches Stitch 06 (titled "06a - Payment Pending" in Stitch, see PLAN §1.3) with the new subtitle.
    - Polling stops when the user leaves the page.
    - The mock state progression reaches 06a, and a cancelled mock order reaches the failure route.

- [x] **T-3.10: Payment success (06a) and failure state**
  - **Files:** `lib/features/checkout/presentation/payment_success_page.dart`, `order_failed_page.dart`, `lib/features/esims/presentation/install_polling.dart` (shared with T-4.5).
  - **What they show:**
    - 06a: the green check, an order card with the method and order number, the install card, and "Back to store".
    - **Install polling:** while the order is `ready` and `install.available` is `false`, the install card shows "being prepared" and the page polls `GET /esims/{id}` every 15 s, only while visible, until `install.available` is `true` (API.md §6.5).
    - Failure: `ResultScreen` in red, built from shared components because there's no design. It shows the reason from `cancel_reason`, WhatsApp support and "Back to store".
  - **Screens:** 06a, failure. **API:** `GET /esims/{id}` (§6.5). **Depends on:** T-3.8, T-3.9.
  - **Done when:** 06a matches Stitch, both pages work in ar and en, and the mock progression shows "being prepared" then the install card without leaving the page.

---

## Phase 4: My eSIMs

- [x] **T-4.1: Order card and usage bar**
  - **Files:** `lib/core/widgets/order_card.dart`, `usage_bar.dart`.
  - **What they show:**
    - The order card: flag, package title, price, order number, date, the CliQ method icon, a status badge and an action row.
    - The usage bar has 3 states:
      - Data: "used X of Y", "Z left", "last updated".
      - Unlimited: "used X" with no total.
      - No reading yet: "usage not available yet".
  - **Screens:** 11.1, 11.1.1c. **API:** `Order` (§2.4), `esim.usage`. **Depends on:** T-0.20, T-0.4, T-3.1.
  - **Done when:** it matches Stitch, the bytes are formatted, and widget tests cover the 3 usage states.

- [x] **T-4.2: Orders list (11.1, 11.1a)**
  - **Files:** `lib/features/esims/presentation/esims_page.dart`, `esims_controller.dart`; `lib/app/router.dart` (`/account/orders` → `/esims`).
  - **What it shows:**
    - Order cards with pagination (load more on scroll) and pull to refresh.
    - Actions by status:
      - `ready` / `active`: "eSIM details".
      - `awaiting_payment`: "Complete payment".
      - No invoice action (Post-MVP).
    - The WhatsApp FAB.
    - The empty state 11.1a with "Browse plans", which opens the Store tab.
  - **Screens:** 11.1, 11.1a. **API:** `GET /esims?page=&per_page=` (§6.4). **Depends on:** T-3.3, T-4.1, T-0.19.
  - **Guests:** the tab shows `GuestLoginPrompt` (T-0.19) in place of the list, with no redirect. After login the user comes back to this tab.
  - **Done when:** it matches Stitch, `has_more` drives pagination, and a guest sees the in-tab login prompt.

- [x] **T-4.3: Order details, pending (11.1.1a)**
  - **Files:** `lib/features/esims/presentation/esim_details_page.dart` (picks the layout from `status`), `esim_details_controller.dart`, `widgets/pending_section.dart`, `widgets/order_payment_card.dart` (shared by 11.1.1a, b and c).
  - **What it shows:**
    - The amber status, the package card, and the payment card: method (CliQ), "سعر الباقة" (package price) from `discount.original` (or `price` when `discount` is `null`), one line each for the package discount, the coupon discount (labelled with the `coupon_code` chip, as in Stitch 11.1.1c) and the payment discount when above 0, and the total (`price`). With `discount: null` it shows only the package price and total, as in Stitch 11.1.1a.
    - "Complete payment", which expands the CliQ details from the order's `cliq` block (alias and amount).
    - A WhatsApp row with the order number.
    - No "Cancel order" (Post-MVP).
    - The `processing` status shows the same layout with a "being prepared" message.
  - **Screens:** 11.1.1a. **API:** `GET /esims/{id}` (§6.5). **Depends on:** T-4.2, T-3.4.
  - **Done when:** it matches Stitch 11.1.1a, `cancelled` / `failed` orders show a read-only summary with the reason, and a widget test covers the payment card with `discount: null`, a package discount only, and a coupon.

- [x] **T-4.4: Tutorials repository and install steps**
  - **Files:** `lib/features/esims/data/tutorials_repository.dart` (interface, mock, Dio), `lib/features/esims/domain/tutorial.dart`, `lib/features/esims/presentation/install_steps_page.dart` (markdown body, YouTube link when `youtube_id` is set).
  - **Screens:** 11.1.1b (install-steps row), 11.6 (guide tiles). **API:** `GET /tutorials?platform=&stage=install` (§3.5). **Depends on:** T-0.10.
  - **Done when:**
    - The current platform's guide opens.
    - An empty list shows a WhatsApp help card.
    - The markdown renders in both directions.

- [x] **T-4.5: Order details, ready to install (11.1.1b)**
  - **Files:** `lib/features/esims/presentation/widgets/ready_section.dart`.
  - **What it shows:**
    - The "delivered on WhatsApp" line.
    - The install card: quick install, a 180 px QR with "Save image", and the install-steps row.
    - The shared payment card from T-4.3, with the discount lines.
    - No "Download invoice" (Post-MVP).
    - While `install.available` is `false`: the "being prepared" state, and polling every 15 s while the page is visible, using the shared `install_polling.dart` from T-3.10, until the install data arrives.
  - **Screens:** 11.1.1b. **API:** `GET /esims/{id}` (`status = ready`, `esim.install`; polling in §6.5). **Depends on:** T-4.3, T-3.8, T-3.10, T-4.4.
  - **Done when:** it matches Stitch 11.1.1b; with the `esim_ready_preparing` fixture it shows "being prepared", then the install card once the mock returns `install.available = true`; and polling stops when the user leaves.

- [x] **T-4.6: Order details, active (11.1.1c)**
  - **Files:** `lib/features/esims/presentation/widgets/active_section.dart`.
  - **What it shows:**
    - The "Active" chip with a pulsing dot.
    - Days left from `esim.expires_at`.
    - The **usage bar** from `esim.usage`.
    - The install card in its installed state, with the reinstall warning.
    - The shared payment card from T-4.3, with the discount lines (Stitch 11.1.1c shows the coupon chip and its discount).
    - At the end of the package card (Stitch's "شحن الباقة" slot): "اشحن الشريحة" when `esim.can_top_up` is true, opening WhatsApp with the destination, plan and order number (top-up is on WhatsApp in v1, API.md §2.4); otherwise, and always when expired or without a WhatsApp URL, "اشتري باقة جديدة" opening the destination's packages. No "Download invoice" (Post-MVP).
    - The `expired` status shows the same layout greyed out, with no install actions.
  - **Screens:** 11.1.1c. **API:** `GET /esims/{id}` (`status = active` / `expired`, `esim.usage`, `esim.expires_at`). **Depends on:** T-4.3, T-4.1, T-3.8.
  - **Done when:**
    - It matches Stitch 11.1.1c.
    - It works with the `esim_active_data` (with a coupon), `esim_active_unlimited`, `esim_active_no_usage` and `esim_expired` fixtures.
    - Pull to refresh reloads the usage.

---

## Phase 5: Account

- [x] **T-5.1: Account repository**
  - **Files:** `lib/features/account/data/account_repository.dart` (interface, mock, Dio, provider). Methods: updateProfile, changePassword, updateSettings, deleteAccount.
  - **How the mock behaves:**
    - It returns `wrong_password` for the trigger password.
    - It returns `account_has_open_orders` while the mock orders include an `awaiting_payment` or `processing` order.
  - **Screens:** 11, 11.2, 11.3, 11.4. **API:** `PATCH /profile`, `PUT /profile/password`, `PATCH /settings`, `POST /account/delete` (§5). **Depends on:** T-0.10, T-0.11.
  - **Done when:** mock and Dio tests pass for each method and error.

- [x] **T-5.2: Profile (11)**
  - **Files:** `lib/core/widgets/menu_list.dart`, `menu_tile.dart`; `lib/features/account/presentation/profile_page.dart`.
  - **What it shows:**
    - The avatar with `initials` and a verified badge, the name, the phone (LTR), and "Edit account" (`AppButton.accentOutline`: the 40px teal outline, as in Stitch 11).
    - The menu: My orders, Language, Change password, Notifications (with `push_notifications`, T-6.10), Help.
      - Saved payment methods appear only when `saved_cards` is `true`, so they're hidden in the MVP.
    - Logout (with a `ConfirmDialog`), Delete account, and the app version.
    - **Guests:** the tab shows `GuestLoginPrompt` (T-0.19), the same as شرائحي, with no redirect. Language and Help stay reachable below it.
  - **Screens:** 11. **API:** `GET /auth/me`, `POST /auth/logout` (§4.6, §4.7). **Depends on:** T-2.3, T-0.18, T-0.19.
  - **Done when:** it matches Stitch 11, a guest sees the in-tab login prompt, logout returns the user to the Store as a guest, and "My orders" shows `esims.awaiting_payment` from `/auth/me` as a badge when it's above 0.

- [x] **T-5.3: Delete account**
  - **Files:** `lib/features/account/presentation/delete_account_dialog.dart`, `delete_account_controller.dart`.
  - **Screens:** 11 (no separate design; built with `ConfirmDialog` and a password field). **API:** `POST /account/delete` (§5.4). **Depends on:** T-5.1, T-5.2.
  - **Done when:**
    - The user confirms and then enters the current password.
    - `wrong_password` shows inline.
    - `account_has_open_orders` shows the server's message, with links to the orders in `data.open_orders`.
    - Success clears the session and goes to the Store.

- [x] **T-5.4: Language sheet (11.3)**
  - **Files:** `lib/features/account/presentation/language_sheet.dart`, `lib/core/locale/locale_provider.dart` (sync with the server).
  - **Screens:** 11.3. **API:** `PATCH /settings` `{locale}` (§5.3), `GET /app-config` (§3.1). **Depends on:** T-5.1, T-0.12, T-0.13.
  - **Done when:**
    - The language and direction switch immediately.
    - `/app-config` is reloaded in the new language, so the legal and device-check URLs follow it.
    - When signed in, the choice is saved to the server.
    - A failed save keeps the new language.
    - It matches Stitch 11.3.

- [x] **T-5.5: Edit account (11.2)**
  - **Files:** `lib/features/account/presentation/edit_account_page.dart`, `edit_account_controller.dart`, `widgets/confirm_password_dialog.dart`.
  - **What it shows:**
    - The initials avatar, and the name and email inputs.
    - The read-only verified phone, with the WhatsApp helper.
    - A sticky "Save changes", disabled until something changes.
    - When the email changes, a dialog asks for the current password.
  - **Screens:** 11.2. **API:** `PATCH /profile` (§5.1). **Depends on:** T-5.1, T-2.4.
  - **Done when:**
    - `wrong_password`, `email_taken` (the email belongs to any other user, API.md §5.1) and `too_many_attempts` are handled.
    - The session user and its cached copy (T-0.11) update after a save.
    - It matches Stitch 11.2.

- [x] **T-5.6: Change password (11.4)**
  - **Files:** `lib/features/account/presentation/change_password_page.dart`, `change_password_controller.dart`.
  - **What it shows:** the current, new (with the strength meter) and confirm fields; a "Forgot password?" link to 10.2; and a success dialog with "Back to account".
  - **Screens:** 11.4. **API:** `PUT /profile/password` (§5.2). **Depends on:** T-5.1, T-2.4.
  - **Done when:** `wrong_password`, `password_unchanged` and `too_many_attempts` are handled; the user stays signed in; and it matches Stitch 11.4.

- [x] **T-5.7: Help (11.6)**
  - **Files:** `lib/features/help/presentation/help_page.dart`, `lib/features/help/domain/faq_content.dart` (FAQ from ARB keys in 4 groups).
  - **What it shows:** the WhatsApp card, FAQ search, the iPhone and Android install-guide tiles (opening T-4.4), FAQ accordions, and the Terms / Privacy links.
  - **Screens:** 11.6. **API:** `GET /app-config` (support), `GET /tutorials` (§3.1, §3.5). **Depends on:** T-4.4, T-2.12, T-0.17.
  - **Done when:**
    - It matches Stitch 11.6.
    - Search filters the questions in the current language.
    - The FAQ text is in both ARB files.

---

## Release (MVP)

- [x] **T-R.1: Repository contract tests**
  - **Files:** `test/contract/`: one test per Dio repository, run against the API.md fixtures through a mocked Dio adapter.
  - **Screens:** none. **API:** all of them. **Depends on:** every repository task.
  - **Done when:** each real repository parses every fixture for its endpoints and maps every error fixture to the right `ApiException`.

- [x] **T-R.2: Widget and flow tests**
  - **Files:** `test/widgets/`, `test/flows/`.
  - **Flows to cover:**
    - `OtpInput` and `PhoneField`.
    - The checkout state machine for CliQ.
    - The flag redirects.
    - Sign up → OTP → signed in.
    - Forgot → OTP → reset → signed in.
    - Order list → details in each state, including `ready` with `install.available = false` → install card.
    - Promo code: apply → applied; apply → each reason; a coupon error on "Pay now".
    - Guest on شرائحي and حسابي → in-tab login prompt → login → back to the same tab.
    - `403 account_suspended` on a signed-in call → signed out with the server's message.
    - Offline start with a stored token → signed in from the cached user.
  - **Screens:** 04, 06a, 10–10.3, 11, 11.1, 11.1.1. **API:** mock. **Depends on:** Phases 2–5.
  - **Done when:** every flow passes on the mock API.

- [ ] **T-R.3: Golden tests in both directions** *(optional for the MVP)*
  - **Files:** `test/goldens/`.
  - **Screens:** 01, 02, 04, 04b, 06, 06a, 10, 10.1, 11, 11.1, 11.1.1a/b/c. **API:** mock fixtures. **Depends on:** Phases 1–5.
  - **Optional:** the MVP can ship without this task. If it's skipped, compare these screens with Stitch by hand in both languages before release.
  - **Done when:** there are goldens for ar (RTL) and en (LTR) at one phone size, checked against Stitch.

- [x] **T-R.4: Accessibility pass**
  - **Files:** across screens.
  - **Screens:** all MVP screens. **API:** none. **Depends on:** Phases 1–5.
  - **Done when:**
    - Touch targets are at least 48 px.
    - Icon buttons have semantics labels.
    - Layouts hold at 1.3× text scale.
    - Screen reader order is correct in RTL.

- [x] **T-R.5: App icons and native splash**
  - **Files:** Android and iOS launcher icons and the native splash, from Stitch; `pubspec.yaml`.
  - **Screens:** 00. **API:** none. **Depends on:** T-1.3.
  - **Done when:** the icons and splash match Stitch on both platforms, with no white flash before 00.

- [x] **T-R.6: Flag and offline checks**
  - **Files:** test notes in `docs/QA.md`.
  - **Screens:** 00, 04, 11. **API:** `GET /app-config` (§3.1). **Depends on:** T-0.14, T-3.5, T-5.2.
  - **Done when:**
    - With both flags `false`, and with `/app-config` unreachable: there's no card UI and no payment-methods menu.
    - Opening `/checkout/card/…` or `/account/payment-methods` directly redirects away.

- [ ] **T-R.7: Switch to the real API**
  - **Files:** `docs/QA.md` (a checklist per backend group).
  - **Screens:** all MVP screens. **API:** the real `/api/v1/mobile` on staging. **Depends on:** T-R.1, and the deployed Laravel groups 1–7 (API.md §11).
  - **Done when:**
    - For each deployed backend group, its screens are smoke-tested with `USE_MOCK_API=false`.
    - Every difference from API.md is either fixed in the app or reported against the contract.

- [ ] **T-R.8: CI and signing**
  - **Files:** `codemagic.yaml`; `android/app/build.gradle.kts` (release `signingConfig` read from `key.properties` or from environment variables); `android/key.properties` (local only); `.gitignore` (`key.properties`, `*.jks`, `*.keystore`); `README.md` (a "CI and release" section).
  - **Android:**
    - Create the upload keystore and record its alias.
    - Store the keystore and passwords in Codemagic's code-signing / environment groups, and locally in `key.properties`. **Never commit them.**
    - The workflow builds a signed release **AAB**.
  - **iOS:**
    - Use the App Store Connect API key integration in Codemagic and automatic code signing for `com.jawroam.app`.
    - The workflow builds an IPA and uploads it to **TestFlight**.
  - **Both workflows:**
    - Run `flutter analyze` and `flutter test` first.
    - Build with `USE_MOCK_API=false` and the release `API_BASE_URL`, passed as `--dart-define` values.
    - Set the build number from the Codemagic build number.
  - **README section:**
    - How to trigger each workflow.
    - Which secrets live in Codemagic, by name only.
    - How to create or rotate the Android keystore.
    - How to run a signed release build locally.
  - **Screens:** none. **API:** none. **Depends on:** T-R.5.
  - **Done when:** a clean build succeeds on Codemagic for both platforms: a signed AAB for Android, and an iOS build uploaded to TestFlight.

---

## Phase 6: Push notifications (after the MVP)

Planned 2026-12-21; decisions approved the same day. The contract is API.md §3.1 (`features.push_notifications`), §5.5–5.6 (`POST` / `DELETE /push-tokens`) and §6.6 (events, texts, payload, channels). The backend is BACKEND_TASKS.md Group 9 (built, not deployed). The notifications inbox (Stitch 11.7) is **not** part of this phase: it was Post-MVP (decided 2026-12-21) and is now T-7.1 (2026-12-22).

**Rules for the whole phase:**
- **Behind `features.push_notifications`.** While it's `false` (or `/app-config` is unreachable), the app never asks for permission, never registers a token and shows no push UI. Firebase is initialised with **auto-init off** (`firebase_messaging_auto_init_enabled=false` in the Android manifest, `FirebaseMessagingAutoInitEnabled = NO` in `Info.plist`), so no FCM token is created until the flag is `true`. No Firebase Analytics.
- **Mock mode needs no Firebase.** With `USE_MOCK_API=true` the push service is a no-op: `Firebase.initializeApp()` isn't called and no config file is needed to run or test. Widget and unit tests use a fake push service.
- **No marketing pushes**, and the app never builds a screen from a push alone: a tap opens Order details for `order_id`, which loads `GET /esims/{id}`.
- **Tap handling is generic** (decided 2026-12-21). Any push with an `order_id` opens that order, whatever its `event` or `type`, including events this app version doesn't know, so the server can add events later (for example an expiry reminder) with no app update. A push without an `order_id` just opens the app.
- **The Firebase files are committed** (decided 2026-12-21): `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist` and `lib/firebase_options.dart`. They aren't secrets; the API keys are restricted in the Google Cloud console.

**Progress (2026-12-21):** everything that doesn't need APNs or a real iPhone is built and tested (T-6.2, T-6.5 to T-6.8 done).
- **Firebase is wired:** the config files are committed. `main()` starts Firebase in real-API builds only (`firebase_setup.dart`), and `pushServiceProvider` then uses `FirebasePushMessaging`.
- **Android:** the Google services plugin, `POST_NOTIFICATIONS`, auto-init off, `default_notification_channel_id = orders`, core library desugaring and `compileSdk` 37 (`flutter_local_notifications` 23 needs it). `flutter build appbundle --release` works.
- **iOS:** the plist is in the Runner target. The Push capability, `Runner.entitlements` (`aps-environment`), `UIBackgroundModes: remote-notification` and auto-init off are in place. It hasn't been built in Xcode yet.
- **Still open in T-6.1:** the APNs key in Firebase, the iOS build on a Mac, the `ic_stat_notification` icon, and the device checks.
- **T-6.3 and T-6.4** are written and tested with the mock service; they close with the device checks.
- **Files differ a little from the plan:**
  - `push_service.dart`: the interface and `MockPushService`.
  - `device_push_service.dart`: permission, channels and foreground display with `flutter_local_notifications`, shared by Android and iOS.
  - `firebase_push_messaging.dart`: FCM only.
  - `push_controller.dart`: tap routing.

- [ ] **T-6.1: Firebase and native setup**
  - **Files:** `pubspec.yaml` (`firebase_core`, `firebase_messaging`, `flutter_local_notifications`, latest stable versions for this Flutter); `lib/firebase_options.dart` (from `flutterfire configure`, project `jawroam-5a426`); `android/app/google-services.json`; `ios/Runner/GoogleService-Info.plist`; `android/app/build.gradle.kts` and `android/settings.gradle.kts` (Google services plugin); `android/app/src/main/AndroidManifest.xml` (`POST_NOTIFICATIONS`, `default_notification_channel_id = orders`, `default_notification_icon`, `default_notification_color`, auto-init off); `android/app/src/main/res/drawable*/ic_stat_notification` (monochrome small icon); `ios/Runner/Runner.entitlements` (`aps-environment`); `ios/Runner/Info.plist` (`UIBackgroundModes: remote-notification`, auto-init off); the Runner target's Push Notifications capability; `README.md` (a "Push notifications" section).
  - **By hand first (owner):**
    - Firebase (`jawroam-5a426`): add the Android app and the iOS app, both `com.jawroam.app`, and download `google-services.json` and `GoogleService-Info.plist` (or run `flutterfire configure`, which writes both and `firebase_options.dart`).
    - Apple Developer: turn on Push Notifications for the App ID `com.jawroam.app`, create an Apple Push Notifications auth key (`.p8`), and upload it in Firebase → Project settings → Cloud Messaging, with its Key ID and the Team ID.
    - Design: the Android small notification icon (white on transparent) and its accent colour.
  - **Check early:** the app uses the UIScene lifecycle (`SceneDelegate`, `FlutterImplicitEngineDelegate`). Confirm on a real iPhone that `getInitialMessage()` and `onMessageOpenedApp` fire with it before building on top.
  - **Screens:** none. **API:** none. **Depends on:** T-R.8 for the Codemagic part.
  - **Done when:**
    - A debug build on an Android phone gets a test message from the Firebase console, with the app killed, in the background and in the foreground (foreground after T-6.4).
    - The iOS build compiles with the capability; a real iPhone gets a test message once the Apple Push Notifications key is in Firebase.
    - `USE_MOCK_API=true` builds and `flutter test` don't touch Firebase.

- [x] **T-6.2: Push flag, push-token repository, fixtures and contract**
  - **Files:** `lib/core/config/remote_app_config.dart` (`FeatureFlags.pushNotifications`, `push_notifications == true`, else `false`); `lib/features/notifications/data/push_tokens_repository.dart` (interface, `MockPushTokensRepository` that records calls, `DioPushTokensRepository`, provider): `register({token, platform, locale, appVersion})` → `POST /push-tokens`, `remove()` → `DELETE /push-tokens`; `tool/gen_mock_fixtures.py` (`app_config.json` gets `features.push_notifications: false`); `test/contract/push_tokens_contract_test.dart` (added to `allContracts` in `coverage_test.dart`, with 422 `validation_failed`); `test/mock_api/fixtures_test.dart` (`POST /push-tokens` and `DELETE /push-tokens` → `empty_ok.json`); `assets/mock_api/README.md`.
  - **Screens:** none. **API:** §3.1, §5.5, §5.6. **Depends on:** T-0.10, T-R.1.
  - **Done when:** `test/contract/coverage_test.dart` and `test/mock_api/fixtures_test.dart` pass (they fail today because §5.5–5.6 and §10 list the two endpoints), `--check` passes, and the flag parses `true`, `false`, missing and invalid values (missing and invalid read as `false`).

- [ ] **T-6.3: Push service**
  - **Files:** `lib/core/push/push_service.dart` (interface: permission status, request permission, token, token refresh stream, initial message, opened stream, foreground stream, all as plain Dart types with `orderId`, `event` and `channel`); `firebase_push_service.dart` (FCM; on iOS waits for the APNs token before `getToken()`); `noop_push_service.dart` (mock mode, and real mode before the flag is known); `push_service_provider.dart` (picks one from `AppConfig.useMockApi`; calls `Firebase.initializeApp()` only for the real one); `lib/main.dart`; `test/helpers/fake_push_service.dart`.
  - **Payload parsing:** `data.order_id` (a string holding a positive integer, API.md §6.6; an int is accepted too) and `data.event`. `type` and `event` are kept for the channel and logging only: they never decide whether a tap opens the order.
  - **Screens:** none. **API:** §6.6. **Depends on:** T-6.1, T-6.2.
  - **Done when:** unit tests parse every event in §6.6 (including `topup_ready`), reject a missing or non-numeric `order_id`, and the app starts in mock mode with no Firebase files present.

- [ ] **T-6.4: Android channels and foreground display**
  - **Files:** `lib/core/push/local_notifications.dart` (`flutter_local_notifications`); ARB strings for the channel names and descriptions.
  - **What it does:**
    - Creates the two channels from §6.6 at start-up once the flag is `true`: `orders` (every order event and `topup_ready`, high importance) and `usage` (`data_low`). Names in the app language ("الطلبات" / "Orders", "الاستهلاك" / "Usage"), created again after a language change so the names follow it.
    - **Foreground, Android:** FCM doesn't show the tray notification while the app is open, so the app shows it with `flutter_local_notifications` on the message's channel, with the same `tag` (`order-{id}`) and `order_id` as payload.
    - **Foreground, iOS:** `setForegroundNotificationPresentationOptions(alert, badge, sound)`; no local notification, so it isn't shown twice.
    - A foreground push refreshes that order: the orders list and, when open, that order's details page are reloaded.
  - **Screens:** none. **API:** §6.6. **Depends on:** T-6.3.
  - **Done when:** on an Android 13+ phone, an `esim_ready` push lands in "Orders" and a `data_low` push in "Usage", in both app states, and tests cover the channel choice and the refresh.

- [x] **T-6.5: Asking for permission after the first purchase**
  - **Files:** `lib/core/push/push_permission.dart` (`asked` flag in `SharedPreferences`); the order-received flow (06, `payment_pending_page.dart`); ARB strings.
  - **When:** once, the first time an order is created (`POST /orders` succeeds and 06 opens), and only when the flag is `true`. **Never on launch.** Android 12 and below have no runtime prompt (notifications are on by default), so the app goes straight to registering.
  - **How** (decided 2026-12-21):
    - First a short in-app sheet: "بدك نخبرك لما تجهز شريحتك؟" with "آه، خبّروني" and "مش هلّق" (English: "Want us to tell you when your eSIM is ready?", "Yes, notify me", "Not now"). Closing the sheet counts as "مش هلّق".
    - "آه، خبّروني" shows the system prompt (`POST_NOTIFICATIONS` on Android 13+, the notification authorization on iOS). The app records that the system prompt was shown **before** showing it, and after that never shows the sheet or the prompt again, whatever the answer.
    - "مش هلّق" asks again at the next order, **at most twice in total** (the sheet appears on at most two orders).
    - Already allowed (Android 12 and below, or turned on in settings): no sheet; the app registers.
  - **Granted:** register at once (T-6.6). **Denied, or "مش هلّق" twice:** the sheet never shows again; the حسابي Notifications row and the order banner can still turn them on (T-6.10).
  - **Screens:** 06. **API:** none directly. **Depends on:** T-6.3, T-3.9.
  - **Done when:** widget tests with the fake service cover: flag off (no sheet), already allowed (no sheet, registers), "آه، خبّروني" then granted (registers) or denied (no register, hint shown, never asked again), "مش هلّق" once (asked again at the next order) and twice (never again).

- [x] **T-6.6: Token registration lifecycle**
  - **Files:** `lib/core/push/push_registrar.dart` (listens to the session, the locale, the permission and token refresh); `lib/core/session/session_provider.dart` (logout); tests.
  - **Registers** (`POST /push-tokens` with the FCM token, `platform` and `app_version` from `ClientInfo`, `locale` from the locale provider) when the flag is `true`, the user is signed in and notifications are allowed:
    - after login (10), sign-up (10.1.2) and a password reset that signs in (10.3), all through `SessionNotifier.signIn`;
    - after session restore at Splash (so every launch, which also covers **app updates** and a token the server deleted as invalid, §6.6);
    - when FCM gives a new token;
    - when the user changes the language (11.3);
    - when permission is granted (T-6.5), or found granted on resume after the user turned it on in the phone's settings.
  - **Removes** (`DELETE /push-tokens`):
    - **before** `POST /auth/logout`, with a short timeout; a failure never blocks the logout (the server deletes it with the mobile token anyway, §5.6);
    - when the app comes back to the foreground and finds notifications turned off in the phone's settings, if it had registered.
  - Not on 401 / suspension (the mobile token is gone on the server) or account deletion (the server removes it).
  - A failed register is logged and tried again on the next trigger; it never shows an error.
  - **Screens:** 00, 10, 10.1.2, 10.3, 11, 11.3. **API:** §5.5, §5.6. **Depends on:** T-6.2, T-6.3, T-2.3, T-5.4.
  - **Done when:** tests with the fake service and the mock repository cover each trigger above, the order "DELETE then logout", and that nothing is sent while the flag is `false`, while signed out, or while permission is denied.

- [x] **T-6.7: Opening the order from a tapped notification**
  - **Files:** `lib/core/push/push_router.dart`; `lib/app/router.dart` (if needed); tests.
  - **The three cases:** app killed (`getInitialMessage()`), in the background (`onMessageOpenedApp`), in the foreground (the local notification's response on Android; `onMessageOpenedApp` on iOS).
  - **What opens:** Order details for `order_id` (`/esims/{id}`, under the شرائحي tab, so back returns to the list), for **any** event, known or not. It waits for Splash (config, update check, session restore); update-required still wins. Signed out (decided 2026-12-21): login with `from=/esims/{id}`, then the order. Order details loads `GET /esims/{id}` and shows its own not-found state for an order of another account. No `order_id`: the app just opens.
  - Taps are handled whatever `features.push_notifications` says: a push can only arrive if the server sent it, and a tap on a cold start while `/app-config` is unreachable must still open the order.
  - **Screens:** 11.1, 11.1.1a/b/c. **API:** §6.6, §6.5. **Depends on:** T-6.3, T-6.4.
  - **Done when:** widget tests with the fake service open the right order for each case, for each event in §6.6 and for an unknown event, a signed-out tap goes through login, and a payload without a valid `order_id` does nothing.

- [x] **T-6.8: "Notifications are off" hint in حسابي**
  - **Files:** `lib/features/account/presentation/profile_page.dart`, a small widget; ARB strings.
  - **What it shows:** only when the flag is `true`, the user is signed in, notifications aren't allowed, and the app won't ask again (the system prompt was shown, or "مش هلّق" twice): a short line saying notifications are off, so we can't tell them when their eSIM is ready, with "Open settings", which opens the system notification settings for the app (`app_settings`, decided 2026-12-21). It disappears when permission is on again (checked on resume). No Stitch frame: built from the existing card and text-button styles.
  - **Screens:** 11. **API:** none. **Depends on:** T-6.5, T-5.2.
  - **Done when:** goldens in both directions, and tests cover shown, hidden and "Open settings".
  - **Replaced by T-6.10** (2026-12-22).

- [x] **T-6.10: Notifications row in حسابي and the order banner** (decided 2026-12-22)
  - **Files:** `lib/core/push/push_permission.dart` (`turnOn`, `PushBannerDismissals`), `lib/features/notifications/presentation/push_settings_tile.dart`, `push_order_banner.dart`; `profile_page.dart`, `esim_details_page.dart`; ARB strings.
  - **حسابي row:** always there while the flag is `true` and the user is signed in: "الإشعارات" (Stitch `84d0db7f`, between Change password and Help; the frame's count badge is for an inbox, which isn't built) with "مطفية" or "شغّالة". Off: the system prompt while it was never shown, otherwise the phone's notification settings. On: the phone's settings. Replaces the T-6.8 hint.
  - **Order banner:** on Order details while the order waits for its CliQ transfer (`awaiting_payment`, CliQ), is `processing`, or is `ready` without install data yet, and notifications are off: "فعّل الإشعارات عشان نخبرك أول ما تجهز شريحتك" with "فعّلها" (same as the row) and a close button. Closing it hides it for that order for good (kept on the phone, the latest 50 orders). No Stitch frame: `CompatBanner`'s cyan strip.
  - The sheet on 06 (T-6.5) is unchanged. Both follow the phone's setting: the state is read again on resume.
  - **Done when:** goldens in both directions (11 off and on, 11.1.1a and 11.1.1b with the banner), and tests cover the prompt, the settings, resume, the flag, guests, the statuses and dismissal.

- [ ] **T-6.9: QA, Codemagic and docs**
  - **Files:** `docs/QA.md` (a push checklist), `codemagic.yaml` (with T-R.8), `README.md`.
  - **QA checklist:** Android 12, Android 13+ and a real iPhone; each event in §6.6 in both languages; killed, background and foreground taps; language change (the next push comes in the new language); logout (no more pushes); permission denied and turned on again; the flag off on the server (no prompt, no register).
  - **Codemagic:** nothing for the Firebase config files (committed); the iOS profile with the Push Notifications capability (automatic signing picks it up once the App ID has it). The Apple Push Notifications key doesn't go in Codemagic: it goes in the Firebase console.
  - **Screens:** none. **API:** staging with Group 9 deployed. **Depends on:** T-6.1 to T-6.8, T-R.8.
  - **Done when:** the checklist passes on staging with `MOBILE_FEATURE_PUSH_NOTIFICATIONS=true`.

---

## Phase 7: Notifications inbox, v1 (after the MVP)

The contract is API.md §3.1 (`features.notifications_inbox`), §4.7 (`notifications.unread_count`) and §5.7–5.9. The backend is BACKEND_TASKS.md Group 10 (built, not deployed).

- [x] **T-7.1: Inbox (11.7), the bells on 01a and حسابي** (2026-12-22)
  - **Files:** `lib/core/config/remote_app_config.dart` (`FeatureFlags.notificationsInbox`); `Me.unreadNotifications` (`auth_result.dart`); `lib/features/notifications/` (`data/notifications_repository.dart`, `domain/inbox_notification.dart`, `domain/inbox_groups.dart`, `presentation/unread_count.dart`, `inbox_controller.dart`, `notifications_page.dart`, `notification_card.dart`, `notification_bell.dart`); `store_header.dart`, `profile_page.dart`, `profile_controller.dart`, `push_controller.dart`, `router.dart`; ARB strings; `tool/gen_mock_fixtures.py` and the `notifications*.json` fixtures.
  - **Bells:** on the Store header (01a, where Login sits for guests) and in the حسابي bar, with the unread count (a red pill, "9+" above 9), only while the flag is `true` and the user is signed in. Each opens the inbox in its own tab (`/store/notifications`, `/account/notifications`); the router sends guests to login and closes the inbox while the flag is off. The T-6.10 Notifications row stays the push setting; the frame's count badge on that row is shown on the bell instead.
  - **Count:** from `/auth/me` when a user signs in with the flag on, again on resume and when a push arrives or is tapped, and from every inbox answer.
  - **11.7, simplified:** "الكل" and "غير مقروءة (n)" (`unread=1`), Today / Yesterday / Earlier on the phone's calendar, an icon per §6.6 event (a generic bell for any other), title, relative time, a two-line body, the unread tint and dot, "تحديد الكل كمقروء", empty states for both tabs, pull to refresh and paging. **No buttons on the cards** and no promo entries: tapping a card marks it read and opens Order details (under شرائحي, like a tapped push); an entry without `order_id` is only marked read. Title and body are always the server's: the app never builds text from `event`.
  - **Differences from the frame:** the app's equal-width `UnderlineTabs` (PLAN §3) and `EmptyState`; the bell shows the count rather than a dot.
  - **Done when:** contract and fixture tests cover §5.7–5.9; widget tests cover the flag, guests, both bells, the groups, marking one and all read, the Unread tab, paging with an unknown event, the empty states, resume and a push; goldens in both directions (11.7, 11.7 unread empty, 01a and 11 with the bell).

---

## Post-MVP (not detailed)

- Card payment (04c, 04d, HyperPay), behind `features.card_payment`.
- Saved cards (11.5, 11.5a, 11.5.1), behind `features.saved_cards`.
- Top-up sheet (11.1.2) and CliQ top-up checkout in the app. (v1 tops up on WhatsApp from 11.1.1c.)
- Notifications inbox beyond v1: deleting entries, settings per kind, actions on the cards.
- Native device check (09, 09.1–09.3) and the compat banners.
- Cancel order by the customer, and invoice download.
- Apple Pay and Google Pay. Coupons on card payments and top-ups.
- FAQ content from the API.
- Multiple currencies.
- Expiry before activation.
- MVP sign-up accepts Jordanian mobiles only (+962 77/78/79), matching CliQ. When card payment is enabled (Post-MVP), PhoneField needs a country picker and the backend already accepts country_code.
