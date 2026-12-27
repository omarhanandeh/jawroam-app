# Jawroam Flutter App: Build Plan

Source: the Stitch project **"Jawroam eSIM Design System"** (46 visible, numbered screens, read in order 00 → 11.7). Hidden or draft frames were ignored. API paths come from `jawroam-app-old/mobile-orders-api.md` and from the endpoints the old app already calls.

Already set up in this project: ar/en ARB localization with RTL (Arabic is the default and the template ARB), `dio`, `flutter_riverpod`, `go_router` and `flutter_secure_storage`.

> **MVP scope:** Phases 0–5 in §6, with **CliQ as the only payment method** and **promo codes** (coupons) on CliQ orders. Card payment (04c, 04d, HyperPay), saved cards (11.5, 11.5a, 11.5.1), everything listed as out of scope in [API.md §9](API.md#9-out-of-scope-post-mvp), and the screens that depend on them are **Post-MVP** (§7). Card payment and saved cards sit behind backend feature flags (§0.1), so they can be switched on without a new app release.

---

## 0. Key decisions and design inconsistencies to settle

| # | Issue found in the designs | Decision in this plan |
|---|---|---|
| 1 | The design doc lists **4** tabs (Store, My eSIMs, Support, Profile), but every screen shows **3**: المتجر / شرائحي / حسابي. | Use **3 tabs**. Support is reached from Help, from the floating WhatsApp button and from Profile. |
| 2 | The **شرائحي (My eSIMs)** tab has no screen of its own. The API's `GET /esims` returns orders with eSIM state, and the order-details screens (11.1.1a/b/c) already hold usage, top-up and install. | The شرائحي tab shows the **11.1 order list** backed by `/esims`. Profile → طلباتي pushes the same list. Confirm with the designer. |
| 3 | Page background is `#F4F7FA` in the design doc but `#F7FAFD` in every screen. | `#F7FAFD`. |
| 4 | Card radius is 16px in the design doc, but the screens mostly use 12px. | 12 for cards and inputs, 16 for hero and profile cards, 24 for the top of bottom sheets. |
| 5 | The "cyan" changes between screens: `#00A6B4`, `#00B4D8`, `#006972`, `#14B8A6`, `#0891B2`. | Three roles: **secondary `#006972`** for links, the active tab and outline accents. **accent `#00A6B4`** for selection borders, gauges and focus rings. **cyanLight `#00B4D8`** for spinners, unread dots and OTP focus. Drop the other two. |
| 6 | Button and input heights are 48px in most screens and 52px in auth. | Use 48 everywhere (the design doc's minimum touch target). |
| 7 | The Splash and New Password markup load Cairo and Tajawal. | Use only **IBM Plex Sans Arabic** plus **IBM Plex Sans**, bundled as assets. |
| 8 | Screens 03a and 03b have swapped Stitch IDs. `8704018e…` is *Not Supported* and `d7d1d2b0…` is *Unknown*. | Code by state, not by label. |
| 9 | Checkout shows **Apple Pay**, a **promo code**, **"save card"** and a **custom card form**. The API offers `card` (HyperPay native SDK) and `cliq`, and the backend has coupons (PR #146), but no saved cards and no Apple Pay. | **MVP ships CliQ only, with the promo-code row**, fully working (API.md §6.1, §6.2). Card payment (04c with HyperPay's custom-UI SDK, 04d) and saved cards (11.5) are built Post-MVP behind the feature flags in §0.1. Apple Pay stays hidden until the backend supports it (Post-MVP, API.md §9). |
| 9b | Authentication | Keep **phone + password** as designed. **OTP is used only for** phone verification at sign-up **and for forgot password**. The account is created only after the code is verified (API.md §4.3), so the app never creates an unverified account, and login never asks for a code. No OTP login and no OTP on other actions, to keep OTP costs low. |
| 9c | App ids and payment deep link | The app id is **`com.jawroam.app`** on both platforms: Android `namespace` and `applicationId`, and the iOS `PRODUCT_BUNDLE_IDENTIFIER` (`com.jawroam.app.RunnerTests` for the test target). The payment return is **`com.jawroam.app.payments://result`**, which the new card API must return as its `shopper_result_url` (Post-MVP). HyperPay needs it in lowercase, and it is. |
| 10 | Checkout with device "not supported" (02b, 03a, 04a) only shows a warning. | Show the warning but **don't block** purchase. The customer may be buying for another phone. |
| 11 | Numbers in Arabic | Always show **Western digits** (`5 GB`, `8.50 د.أ`). Format with explicit Latin digits and never with locale-dependent number formatting. Prices come from the API as `{amount, currency}` (API.md §1.3). The app formats them with `PriceText` and never calculates totals itself: discounts and totals come from the API. |
| 12 | Screen numbers 05, 07 and 08 don't exist. There are no designs for onboarding, the payment-failure screen, or most loading and error states. (CliQ orders don't expire, so no expiry screen is needed.) | Build these from shared components (`ErrorView`, `Skeleton`, `ResultScreen`). |
| 13 | Phone numbers | MVP sign-up accepts Jordanian mobiles only (+962 77/78/79), matching CliQ. When card payment is enabled (Post-MVP), PhoneField needs a country picker and the backend already accepts country_code. |

### 0.1 Feature flags (controlled by the backend)

`GET /app-config` returns:

```json
"features": { "card_payment": false, "saved_cards": false }
```

- A missing `features` object or a missing key counts as **`false`**. A non-boolean value also counts as `false`.
- `remoteAppConfigProvider` (in `lib/core/config/app_config_provider.dart`) holds the parsed server config: legal URLs, WhatsApp URL and features. **Splash loads it** before routing. If the request fails, the app continues with defaults (all flags `false`), so the MVP (CliQ only) behaviour is the safe fallback. (Not to be confused with `appConfigProvider` in `app_config.dart`: the build config, `API_BASE_URL` and the mock flag.)
- The router, checkout and Profile read the flags from this provider. No other code reads the flags directly.

| Flag | When `false` (MVP default) | When `true` |
|---|---|---|
| `card_payment` | Checkout (04) shows **CliQ only**. The `/checkout/card/:orderId` (04c) and `/checkout/processing/:orderId` (04d) routes are **unreachable**: the router's `redirect` sends them to `/store`. The HyperPay SDK is never opened. | The card option appears in 04, but only if `GET /checkout/options` also returns `card` with `available: true`. |
| `saved_cards` | **Hidden:** the Profile "طرق الدفع المحفوظة" (saved payment methods) menu item, the "save card" checkbox in 04 and 04c, and the `/account/payment-methods` routes (11.5, 11.5a, 11.5.1), which redirect to `/account`. | All of these appear. "Save card" also needs `card_payment` to be `true`. |

**Second check:** even with a flag on, each payment method follows `available` and `unavailable_reason` from `GET /checkout/options`. A method with `available: false` is **always shown disabled with a message for its reason**, including `cliq_jordan_only`; no reason hides it. If no method is available, checkout shows an error state with WhatsApp support.

---

## 1. Screens, purpose and navigation

### 1.1 Screen list

| # | Screen | What it does | Route |
|---|---|---|---|
| 00 | Splash | Navy gradient with the full logo (`mobile-splash-02.svg`), tagline, a loader and the version. It starts from the native splash's symbol, in the same place, and moves it onto the logo. Loads `app-config` into `remoteAppConfigProvider` (links and feature flags), then the stored token and `auth/me`, then routes to the Store. Shows "update required" when `min_app_version` is above the app version, or when any call returns 426 `update_required`. | `/splash` |
| 01 | Store (guest) | Header with logo and a **Login** button, search, device-compat banner (supported "جهازك بيدعم eSIM"; `varies` the model with a neutral "افحص"; unknown "هل جهازك بيدعم eSIM؟ افحص"; unsupported the warning; every state opens 09, and 02 and 03 show the same), promo carousel, and Countries / Regions / Global tabs with a "Most popular" list. "Show all countries (+190)" leads to 01.1. Floating WhatsApp button. | `/store` (tab 1) |
| 01a | Store (logged in) | Same as 01, but the Login button becomes a **notifications bell** with an unread dot. | `/store` |
| 01.1 | All destinations | Full catalogue with sticky search, 3 tabs, a count line, rows, and a no-results state with links to the other tabs. | `/store/destinations?tab=` |
| 02 | Country packages | Hero (photo, flag, operators, chips), compat banner, Data / Unlimited tabs, filter chips ("الكل" and duration chips with counts, "7 أيام (2)"; when `filter_by` is `volume`, one chip per data amount showing only the size, "1 GB", "3 GB"…, with no count; a missing or unknown `filter_by` is `days`, and the Unlimited tab always goes by duration, API.md §3.4), selectable package cards with a "Best value" badge, regional plans that cover the country, feature icons, sticky "Continue • price" CTA. | `/store/country/:slug` |
| 02a | Compat unknown | The banner asks "Does your phone support eSIM? Check" and links to 09. | same |
| 02b | Not supported | Amber banner. The CTA stays enabled. | same |
| 03 | Region / global packages | Like 02, plus a "Covered countries (34)" button that opens a **country sheet** with search. Duration chips show on both tabs, the same as 02 (the design hides them on Unlimited, but eSIM Access regional unlimited packages come as 4 offers each). Unlimited cards show the high-speed cap from `daily_cap`. Say "per day" only when `daily_cap.period = "day"`: for Roamify plans the period isn't confirmed yet (API.md §8). | `/store/region/:slug` |
| 03a / 03b | Not supported / Unknown | Banner variants. | same |
| 04 | Checkout | Top bar with the back button, always (opened after login or from a link it goes to the package page, `?slug=`, or the store). Order summary ("Change" goes back), device row, then the required **"جهازي بيدعم eSIM \*"** checkbox with a "شو يعني؟" link to the device check (09): ticked at first only when the check says `supported` (unknown, `varies` and unsupported start unticked), and ticked by a check that later says `supported` while the customer hasn't touched it. "Pay now" is always enabled (2026-12-24): with the box unticked it opens a sheet instead of paying, "تأكد إنه موبايلك بيدعم eSIM" with one line, "موبايلي بيدعم، كمّل الدفع" (ticks the box and pays) and "افحص موبايلي" (opens 09); WhatsApp number (read-only, from `contact.phone`; **no email field**), payment method cards with discount badges, the **promo-code row** ("عندك كود خصم؟": apply, remove, a message for each coupon reason), price summary (package, package discount, coupon discount, payment discount, total), sticky total and "Pay now". **MVP: CliQ only.** The Card option needs `card_payment` and `available`, and "save card" needs `saved_cards` (§0.1). **Login required.** | `/checkout?package_id=&days=` (`days` always sent) |
| 04a | Checkout, device not supported | Amber warning row, and the eSIM checkbox starts unticked. Purchase is not blocked: ticking it pays as usual. The "Pay now" sheet repeats the warning. | same |
| 04b | Checkout, CliQ | After `POST /orders`, the CliQ card expands: Alias and Amount, each with a copy button, plus a 3-step guide. The design's reference row is left out: `payment_ref` is not for display (API.md §2.4). **No countdown:** CliQ orders don't expire, and the order stays pending until an admin approves or cancels it (API.md §6.3). The design's countdown pill is left out. A note says CliQ orders have a daily limit, without a number (it's an admin setting). The CTA changes to "Complete order" and leads to 06. | same (state) |
| 04c | Card payment *(Post-MVP, `card_payment`)* | Amount row and card form (number, MM/YY, CVV, name, and "save card" when `saved_cards` is on). "Pay X" submits through the HyperPay SDK and leads to 04d. | `/checkout/card/:orderId` |
| 04d | Processing *(Post-MVP, `card_payment`)* | Full-screen spinner. Calls `POST /orders/{id}/verify` **once immediately** after the SDK returns, then polls no faster than every 30s until the result is final. Leads to 06a or the failure screen. | `/checkout/processing/:orderId` |
| 06 | Order received (CliQ pending) | Amber clock, "We received your order", the subtitle **"We'll confirm your order as soon as we receive the transfer."** (the design's "usually under a minute" isn't used: an admin confirms CliQ transfers by hand), a **WhatsApp chip** with the user's phone (where the eSIM will be sent), order card with "Awaiting confirmation", "Track order" (goes to order details), a WhatsApp link "transferred and no eSIM?", and "Back to store". | `/checkout/pending/:orderId` |
| 06a | Payment success | Green check, order card (method and order no.), an install card with **Quick install** and **Show QR**, and "Back to store". While the order is `ready` but `install.available` is `false`, the install card shows "being prepared" and the page polls every 15s until it's available. In the MVP it's reached when a CliQ order on 06 is confirmed; Post-MVP it's also reached from 04d. | `/checkout/success/:orderId` |
| 09 | Device check | Native (2026-12-20; it was a web view of `links.devices_url`): this phone's card from `GET /devices/check` ("ما قدرنا نتأكد من جهازك" with "دوّر على جهازك" when it matches nothing), model search and brand chips that work offline on the list kept on the phone, popular devices first per brand with "عرض الكل", an `*#06#` info card and the WhatsApp button; tapping a model opens its result sheet. This phone's card follows the check, not the device's own `esim`; `varies` has no badge but a small "ليش؟" that opens 09.3 with the explanation and the `*#06#` tip. Debug builds: a long press on the card checks again past the once-a-day copy. No minimum-OS badge (no data). | `/device-check` |
| 09.1 | Supported sheet | "Browse packages" (pop or go to Store) or "Check another device". | sheet |
| 09.2 | Not supported sheet | Outlined "Check another device" and a WhatsApp link. | sheet |
| 09.3 | Varies sheet | Numbered tips (`*#06#` EID, open the app on that device) and the same actions. | sheet |
| 10 | Login | +962 phone and password (**no OTP login**), show/hide, "Forgot password?" (10.2), "Create account" (10.1), Terms/Privacy links (10.4). EN language pill in the header. A number with no account (`account_not_found`) shows the server's message with "Create account", which opens 10.1 with the phone filled in. | `/auth/login?from=` |
| 10.1 | Sign up | Name, email (marked "Optional"; left out of the request when empty), phone (helper: the eSIM arrives on WhatsApp), password (8+ characters), confirm, terms checkbox. The CTA is disabled only while its request is in flight: a tap with a field missing or wrong, or the terms unticked, shows each field's error under it (the unticked box turns red) and scrolls to the first. Login (10), 10.1.2, 10.2, 10.3 and 11.4 follow the same rule. The server checks the phone and email are free (no account is created yet), then 10.1.1 opens. A taken phone (`phone_taken`) shows "You already have an account with this number" under the field with "Log in", which opens 10 with the phone filled in. The form data is kept in memory for 10.1.2. | `/auth/register` |
| 10.1.1 | OTP method sheet | Phone chip with "Edit", radio cards for **WhatsApp (recommended)** and **SMS**, then "Send code". Sign-up hides WhatsApp when the register response says `whatsapp_available: false`; forgot password always shows both (the server falls back to SMS). | sheet |
| 10.1.1b | Rate limited | Amber "too many codes, try in N min" banner. The CTA is disabled. | sheet state |
| 10.1.2 | Verify OTP | **6-digit** boxes with autofill, inline wrong-code error, resend countdown, "send by SMS instead", and "Confirm". Shared by sign-up and forgot password. For sign-up, "Confirm" sends the code with the kept form data, and **that call creates the account** and signs the user in. | `/auth/verify?purpose=register\|reset` |
| 10.2 | Forgot password | Phone field, then "Continue". Opens the OTP method sheet and then 10.1.2 with `purpose=reset`. WhatsApp support pill. A number with no account shows the server's message with "Create account", as on 10. | `/auth/forgot` |
| 10.3 | New password | New password with a 4-bar strength meter, confirm with live match feedback, a rules chip, and "Save". On success the API returns a token, so the user is **signed in** directly (no Login step). | `/auth/reset-password` |
| 10.4 / 10.4a | Web view (Terms / Privacy) | Close button, centred title, 3px progress bar. URLs come from `app-config`. | `/legal/:doc` (full-screen dialog) |
| 10.4b | Web view error | `wifi_off`, "Couldn't open the page", "Retry". | state |
| 11 | Profile (حسابي) | Guests see an in-tab login prompt (no redirect). Signed in: avatar with initials and a verified badge, name and phone, "Add email" when the account has none (opens 11.2 on the email field), "Edit account". Menu: My orders, Language, Change password, Help; **Notifications** (Post-MVP); **Saved payment methods** only when `saved_cards` is on. Log out, delete account, app version. | `/account` (tab 3) |
| 11.1 | My orders / شرائحي | Guests see an in-tab login prompt (no redirect). Order cards: flag, "country • GB • days", price, order no., date, method, and a status chip for the API status (`awaiting_payment`, `processing`, `ready`, `active`, `expired`, `cancelled`, `failed`). `ready` / `active` orders show "eSIM details"; `awaiting_payment` orders show "Complete payment". "Invoice" is Post-MVP. Floating WhatsApp button. | `/esims` (tab 2) and `/account/orders` |
| 11.1a | Empty | "No orders yet" with a "Browse plans" CTA that opens the Store tab. | state |
| 11.1.1a | Order details, pending | Amber status, package card, payment card (method, package price, discount lines from `order.discount` when present, total), "Complete payment" (reopens the CliQ details) and "Cancel order", plus a WhatsApp row with the order number. | `/esims/:id` |
| 11.1.1b | Order details, not installed | Install card: delivered-on-WhatsApp line, **Quick install**, QR (180px) with "Save image" (system share sheet), and an "Install steps" row. While `install.available` is `false`: "being prepared" and polling every 15s until available. Payment card with package price, the discount lines from `order.discount` (package, coupon with its code, payment; each only when above 0) and total. "Download invoice" is Post-MVP. | `/esims/:id` |
| 11.1.1c | Order details, installed | Shown when the order status is `active` (the eSIM was activated); `ready` shows 11.1.1b. "Active" chip with a pulsing dot, days left (from `esim.expires_at`, which is set only after activation). **Usage bar (MVP)**: "used X of Y", "Z left" and "last updated" from `esim.usage`. For unlimited eSIMs it shows "used X" with no total, and before the first reading it shows "usage not available yet". **Top up (v1, decided 2026-12-21):** when `esim.can_top_up` is true, "اشحن الشريحة" opens WhatsApp (`support.whatsapp_url`) with the destination, plan and order number prefilled, and the team tops up from the agent portal; otherwise (and always when expired, or without a WhatsApp URL) "اشتري باقة جديدة" opens the destination's packages. The in-app top-up sheet and CliQ top-up checkout (11.1.2) stay Post-MVP. Install card in its installed state with a reinstall warning. Payment card with the same discount lines as 11.1.1b. "Download invoice" is Post-MVP. | `/esims/:id` |
| 11.1.2 | Top-up sheet | Remaining-data and days chips, an "added to the same eSIM" note, single-select options, and "Continue • price" that goes to checkout. | sheet |
| 11.2 | Edit account | Initials avatar, name and email inputs, read-only verified phone with a WhatsApp helper, sticky "Save changes" that is disabled until the form changes. The email is optional and can be removed. **Adding, changing or removing the email asks for the current password** in a dialog (the API requires it). | `/account/edit` |
| 11.3 | Language sheet | العربية / English rows. Switches the app language immediately and saves it with `PATCH /settings`. | sheet |
| 11.4 | Change password | Current, new (strength meter) and confirm fields, a "Forgot password?" link, and a success dialog with "Back to account". | `/account/password` |
| 11.5 | Payment methods *(Post-MVP, `saved_cards`)* | Gateway notice, saved cards (brand, last4, expiry, default chip) each with a `more_vert` menu, "Add card", and an info card. | `/account/payment-methods` |
| 11.5a | Empty | "No saved cards" with "Add card". | state |
| 11.5.1 | Card options sheet | "Set as default" and "Delete card" (with a confirm step). | sheet |
| 11.6 | Help | WhatsApp card, FAQ search, iPhone and Android install-guide tiles, FAQ accordions in 4 groups, and Terms/Privacy links. | `/account/help` |
| 11.7 | Notifications | **Inbox**, not settings. "Mark all read", All / Unread tabs, groups (Today / Yesterday / Earlier), typed cards (eSIM ready, usage 80%, expiring, payment pending, payment success, promo) each with a CTA, and an empty-unread state. | `/notifications` |

### 1.2 Router (go_router)

```
/splash
StatefulShellRoute.indexedStack  (AppShell + BottomTabBar: المتجر | شرائحي | حسابي)
├─ /store                              01 / 01a
│   ├─ destinations?tab=countries      01.1
│   ├─ country/:slug                   02 / 02a / 02b
│   └─ region/:slug                    03 / 03a / 03b  (global plans use this route too)
├─ /esims                              11.1 / 11.1a     (guest → in-tab login prompt)
│   └─ :id                             11.1.1a/b/c      [auth]   (11.1.2 sheet Post-MVP)
└─ /account                            11               (guest → in-tab login prompt)
    ├─ orders                          → redirect to /esims
    ├─ edit                            11.2             [auth]
    ├─ password                        11.4             [auth]
    ├─ payment-methods                 11.5 / 11.5a (+ 11.5.1 sheet)   [auth] [flag: saved_cards]
    └─ help                            11.6
/notifications                         11.7  [auth]   (Post-MVP)
/device-check                          09 (native) and its sheets 09.1/2/3
/checkout?package_id=&days=            04 / 04a / 04b   [auth]   (Post-MVP top-up adds &esim_id=)
/checkout/card/:orderId                04c              [flag: card_payment]
/checkout/processing/:orderId          04d              [flag: card_payment]
/checkout/pending/:orderId             06
/checkout/success/:orderId             06a
/checkout/failed/:orderId              (no design yet; uses ResultScreen)
/update-required                       (no design yet; uses ResultScreen, links to store_urls)
/auth/login?from=                      10
/auth/register                         10.1 (+ 10.1.1 sheet)
/auth/verify?purpose=                  10.1.2
/auth/forgot                           10.2
/auth/reset-password                   10.3
/legal/:doc  (terms | privacy)         10.4 / 10.4a / 10.4b
```

- **Auth guard:** a `redirect` reads `sessionProvider`. Routes marked `[auth]` send guests to `/auth/login?from=<location>`, and successful login returns to `from`. The order is Package → Checkout → (Login) → back to Checkout.
- **Guest tabs:** the شرائحي (`/esims`) and حسابي (`/account`) tab roots are **not** redirected. Guests stay in the tab and see the same in-tab login prompt (`GuestLoginPrompt`); logging in from it returns to that tab.
- **Feature-flag guard:** the same `redirect` reads `remoteAppConfigProvider`. Routes marked `[flag: …]` redirect when their flag is `false`: card routes go to `/store`, payment-methods routes to `/account`. Deep links and notifications can't reach a feature that is turned off.
- **Website links (App Links, Universal Links):** `https://jawroam.com` and `www` links to `/{locale}/esim/{slug}`, `/esim/{slug}`, `/{locale}/countries/…`, `/{locale}/account/orders…` and `/{locale}/checkout/cliq/{id}` open the app. `lib/app/deep_links.dart` maps them first in `redirect` (a destination through `/link/destination/{slug}`, which asks `GET /destinations/{slug}` for country or region; `?package=` → `package_id`; orders → `/esims/{id}`; CliQ → `/checkout/pending/{id}`; anything else → `/store`), then the guards above apply. The app keeps its language. `url` banners use the same mapping before the browser.
- **Payment deep link:** `com.jawroam.app.payments://result` (see §0, 9c), registered in the Android intent filter and in the iOS `CFBundleURLSchemes`. Only needed once `card_payment` ships.
- **Session expiry and suspension:** a Dio interceptor that receives `401 unauthenticated` clears the token and cached user and routes to login with a "session expired" message. A `403 account_suspended` does the same and shows the server's message. A `426 update_required` routes to the update screen.
- **Main flows:**
  - Store → Package → Checkout → **CliQ (MVP):** 04b → 06 → (confirmed) 06a. **Card (Post-MVP, flag):** 04c → 04d → 06a or failure.
  - 06 / 06a → "Track order" → `/esims/:id`; "Back to store" → `/store`.
  - Compat banner, or "Check another device" → `/device-check` → 09.1 "Browse packages" → pop.
  - Login ↔ Register (form checked, nothing saved) → OTP sheet → Verify (account created) → signed in → `from`, or the Store. If verify finds the phone or email taken, it goes back to Register with the field error.
  - Forgot → OTP sheet → Verify (reset) → New password → signed in (the reset returns a token).
  - Installed eSIM → "اشحن الشريحة" → WhatsApp (v1), or "اشتري باقة جديدة" → destination packages.
  - *(Post-MVP)* Installed eSIM → Top-up sheet → `/checkout?package_id=…&esim_id=…`.
  - *(Post-MVP)* Notification CTA → install link, top-up sheet, checkout, or `/esims/:id`.
  - Pending order or CliQ notification → `/esims/:id` → "Complete payment" (the CliQ details are already in `GET /esims/{id}`).


### 1.3 Stitch screen names → plan numbers

Several Stitch frames are titled differently from the numbers in this plan. Use this table when matching a task to its design. The IDs are the first 8 characters of the Stitch screen ID in the project "Jawroam eSIM Design System".

| Stitch title | Stitch ID | Plan # | Note |
|---|---|---|---|
| شاشة البداية (داكن) - Jawroam eSIM | `f8984a13` | 00 | A desktop-sized frame (2560 wide); use it for content, not size. |
| المتجر (تصميم مبسط) - Jawroam eSIM | `e2adfe87`, `28155919` | 01 / 01a | Two frames, guest and logged-in header. |
| 01.1 - All Destinations | `d9680c72` | 01.1 | |
| باقات تركيا (تصميم مبسط) | `52a5384c` | 02 | |
| باقات تركيا (فحص التوافق: غير معروف) | `3dd0d92d` | 02a | Compat unknown. |
| باقات تركيا (فحص التوافق: غير مدعوم) | `5a83e53d` | 02b | Not supported. |
| باقات أوروبا الإقليمية (تصميم مبسط) | `5e4d1421` | 03 | |
| باقات أوروبا الإقليمية (فحص التوافق: غير مدعوم) | `8704018e` | 03a | Not supported (IDs swapped vs labels, §0 #8). |
| باقات أوروبا الإقليمية (فحص التوافق: غير معروف) | `d7d1d2b0` | 03b | Unknown. |
| 04 - Checkout | `bdeb977e` | 04 | |
| 04 - Checkout | `17667204` | 04b | Same title; this frame has the CliQ details expanded. Drop its countdown pill and "30 minutes" line, and its email field. |
| 04a - Checkout (Not Supported) | `16346156` | 04a | |
| 04e - Card Payment | `8e3c82d9` | 04c | Post-MVP. |
| 04d - Processing | `60e6163c` | 04d | Post-MVP. |
| 06a - Payment Pending | `11114167` | **06** | Titled 06a in Stitch. Replace its "usually under a minute" line (§1.1). |
| 06a - Payment Success | `fee2d019` | 06a | |
| فحص توافق الجهاز مع eSIM | `1980073d` | 09 | Native design; Post-MVP (the MVP uses a web view). |
| فحص التوافق - نتيجة فحص Galaxy S23 (Bottom Sheet) | `16fb5b60` | 09.1 | Post-MVP. |
| فحص التوافق - غير مدعوم: Galaxy A14 (Bottom Sheet) | `17327286` | 09.2 | Post-MVP. |
| فحص التوافق - حسب النسخة: Honor X9d (Bottom Sheet) | `e0fd0bba` | 09.3 | Post-MVP. |
| تسجيل الدخول - الحالة الافتراضية | `ba2b64c6` | 10 | Ignore "Remember me". |
| أنشئ حسابك | `ccdebacb` | 10.1 | |
| إنشاء حساب - اختيار وسيلة التحقق (Bottom Sheet) | `e5cd5274` | 10.1.1 | |
| إنشاء حساب - اختيار وسيلة التحقق (تجاوز الحد) | `e0609c0e` | 10.1.1b | |
| رمز التحقق | `16965290` | 10.1.2 | |
| نسيت كلمة المرور | `d21dd276` | 10.2 | |
| تعيين كلمة المرور الجديدة | `0103ed0e` | 10.3 | |
| 10.4 - Web View / 10.4a - Web View (Privacy) / 10.4b - Web View (Error) | `12934cbc`, `3caf3ede`, `9fb3f443` | 10.4 / 10.4a / 10.4b | |
| حسابي - جوروم eSIM | `84d0db7f` | 11 | |
| 11.1 - My Orders (طلباتي) / 11.1a - My Orders (Empty) | `7444793e`, `e20ec701` | 11.1 / 11.1a | |
| 11.1.1a - Order Details (Pending) | `0039c240` | 11.1.1a | |
| 11.1.1b - Order Details (Not Installed) | `f3ca2f3f` | 11.1.1b | |
| 11.1.1 - Order Details (تفاصيل الطلب) | `a1d83566` | 11.1.1c | Confirmed (2026-12-14): "نشطة" chip with a pulsing dot, usage bar, days left, "installed on your device" and the reinstall warning. Its "شحن الباقة" button is used as "اشحن الشريحة" (top up on WhatsApp, v1) when `esim.can_top_up` is true, and as "اشتري باقة جديدة" in the same place otherwise. Hide "تحميل الفاتورة" (invoice, Post-MVP). Its coupon discount line is in the MVP (`order.discount`). |
| 11.1.2 - Top Up Sheet | `54c67101` | 11.1.2 | Post-MVP (in-app top-up with CliQ). v1 tops up on WhatsApp from 11.1.1c. |
| تعديل الحساب | `67d23b0c` | 11.2 | |
| 11.3 - Language Sheet / 11.4 - Change Password | `cab49653`, `4c6ffaf1` | 11.3 / 11.4 | |
| 11.5 / 11.5a / 11.5.1 | `4a0f965c`, `51b8ba2f`, `198618cb` | 11.5 / 11.5a / 11.5.1 | Post-MVP. |
| 11.6 - Help / 11.7 - Notifications | `53a8884a`, `ac577a51` | 11.6 / 11.7 | 11.7 is built as a simplified v1 (TASKS T-7.1): no card buttons, no promo entries. |

#### Stitch inconsistencies to fix in the designs

Places where frames disagree with each other, found while building the shared widgets. The app uses one value everywhere; the designs should be updated to match it.

| Frame | What the frame shows | What the other frames show | Value the app uses |
|---|---|---|---|
| 01 (tab bar) | 72px bar, cyan active colour, 24px icons, 20×4 active pill. | 11, 11.1, 11.6: 64px bar, teal, 22px icons. 11.1 draws the pill 16×2 and 11.6 has none. | 64px bar (plus the bottom inset), active tab **secondary `#006972`** with a filled icon and bold label, 22px icons, **16×4** pill under the label. |
| 02, 01.1 (top bar) | Title beside the back button, with a bottom border (01.1 is also 64px high with a 40px back button). | Every other pushed screen (04, 11.1, 11.1.1a, 11.6): title centred, soft shadow, no border. | 56px bar, **centred** 18px bold title, soft shadow, 48px round back button. |
| 10.1.1 (sheet handle) | 48×6 handle in cyanLight. | 11.3, 11.5.1: 40×4 grey handle. | **40×4**, `outlineVariant` grey. |
| 11.3 (language sheet) | 16px top corners, black scrim. | 10.1.1, 11.5.1: 24px top corners, navy scrim. | **24px** top corners, scrim **navyDark at 50%** (also used behind dialogs). |
| 04 (payment option cards) | Radio at the start of the card; selected border in secondary `#006972`. | 10.1.1, 11.3: indicator at the end; selected border in accent. | Indicator at the **end** of the card; selected card has a 2px **accent `#00A6B4`** border on `#F0FDFA` (§0 #5). |
| 11.5a (empty state) | Circle tint `secondaryFixed` at 40%, 40px icon, title in `primary` `#0B325E`, 20px gap under the circle, 280px subtitle, full-width CTA (max 260). | 11.1a: tint at 30%, 44px icon, title in `textPrimary`, 24px gap, 260px subtitle, CTA sized to its label. | The 11.1a values: 96px circle `secondaryFixed` at **30%**, **44px** `secondary` icon, 22px title in **`textPrimary`**, 24px gap, subtitle max **260px**, CTA sized to its label. |
| 10.4b (error view) | Title in `primary` `#0B325E`. | 11.1a and the other headings: `textPrimary` `#0A2540`. | Title in **`textPrimary`**; the rest as 10.4b (56px muted `wifi_off`, no circle, retry button at least 168px wide). |
| 01.1 (empty search) | Links to the other tabs in cyanLight `#00B4D8`. | Links everywhere else: `secondary`. | Links in **secondary `#006972`** (§0 #5: cyanLight is only for spinners, unread dots and OTP focus). |
| 11.1 (status chips) | Paid orders say "مدفوع", which isn't an API status; green chip text in `success` `#10B981`; "بانتظار الدفع" text in `#604100`; "ملغي" uses the expired greys and is masculine, while the chips describe الشريحة (feminine, like "نشطة"). | 11.1.1: "نشطة" in `successText` `#065F46`; 06: "بانتظار التأكيد" in `warningText` `#92400E`. No frame shows processing, ready, expired or failed. | `StatusBadge` shows the API status, each with its own colours: awaiting_payment amber (`warningSurface` / **`warningText`**), processing navy on `surfaceContainer`, ready teal on `cyanTint`, active green (`successSurface` / **`successText`**, pulsing dot), expired grey (`expiredSurface` / `expired`), cancelled darker grey (`surfaceHigh` / `textBody`), failed red (`errorContainer` / `error`). Every Arabic label agrees with الشريحة (feminine): cancelled **"ملغاة"**, failed **"فشلت"**. Screens may override the label (06 "بانتظار التأكيد"). |
| 01, 01.1, 11.1 (WhatsApp FAB) | The `chat` Material glyph; 01.1 places it 28px from the left edge. | 11.6 and 11.1.1 use the WhatsApp logo; 11.1 places the FAB 16px from the edge. | **WhatsApp logo** (PLAN §2.6) in white on a 48px green circle with the L3 shadow, at the Scaffold's `endFloat` position (16px in). |
| 01, 01.1, 02 (destination rows) | 01: 32px flag circle on the page background with a border, name 14/600, muted "من" + bold price, muted chevron, cyan 20px region icon. 01.1: no border on a `surfaceContainer` circle, name 15/700, "من X د.أ" 14/600, `outlineVariant` chevron, 18px `secondary` map/language icons. 02 (regional plans): 36px circle in cyan at 10%, 15/700 name, 13/600 price. | — | `DestinationRow` uses the 01 layout and type (row at least 64px high; names wrap to 2 lines instead of ending in "…", 12px radius card with border, name 14/600, muted "من" + bold price, muted 20px chevron). The 32px flag circle is `surfaceContainer` with a 1px border ring (§2.1); flags fill the circle; without a flag, countries show the flag emoji, regions the `public` icon and global the `language` icon, both in **secondary** (§0 #5). The gold "الأكثر طلباً" pill is opt-in (01's popular list doesn't show it); it sits after the name when both fit on one line, otherwise after the subtitle when both fit there, otherwise on its own line, so it never cuts the name or the subtitle. On 01.1 the subtitle starts with `name_alt` (the other-language name, API.md §2.2), as in the frame: "Turkey", or "Europe • 42 دولة". Prices always have 2 decimals. |
| 01, 01.1, 02 (underline tabs) | 01, 02: equal-width tabs, 44px, active label `primary` bold with a **3px cyan `#00A6B4`** underline, inactive muted (02: weight 500). | 01.1: start-aligned tabs 24px apart, about 36px high, active label in `secondary` 14/600 with a **2px `secondary`** underline. | `UnderlineTabs`: equal-width, 44px, 1px `border` line under all tabs; active label **`primary` 14/700**, inactive `textMuted` 14/600; a **3px `secondary`** underline that slides to the active tab (§0 #5: secondary is the active-tab colour, as on the tab bar). |
| 01 (promo carousel) | Each slide is drawn as text and an illustration on navy, cyan-tint or warm `#FFF6E5`. | The API sends each banner as an image with a `title` (API.md §3.2). | `PromoCarousel` shows the banner image; until it loads, or when it fails, the slide shows its `title` on the 01 background for its position (navy gradient, `cyanTint`, warm). Dots: active 20×6 `accent`, others 6×6 `outlineVariant`. The banner images should be designed at 88% × 96px (about 315×96 on a 390 phone). |
| 01, 02, 02a, 02b (compat banner) | 01: supported with a 20px outlined icon, 12/600 message, 18px chevron. 02 / 02b: 18px filled icon (supported), 12/500 message, 16px chevron. Action colours: muted (supported), accent `#00A6B4` "افحص" (02a), `#B45309` (02b, not a token). | — | `CompatBanner`: 48px, radius 8, 12px padding; 20px icon (`check_circle` and `warning` filled, `smartphone` outlined); message 12/500; action 12/600 with an 18px chevron that flips. Action colours: supported `textMuted`, unknown **`secondary`** (a link, §0 #5), unsupported **`warningText`**. Without `links.devices_url` the action is hidden and the banner isn't tappable. |
| 01 (Store list) | "عرض كل الدول (+190)" in accent `#00A6B4`; the "الأكثر طلباً" heading sits under the tabs on all three tabs; the logo is a photo. | Links everywhere else: `secondary`. | The link is **`secondary`** 14/600 with an `arrow_forward` that mirrors in RTL, and its "+N" is an LTR isolate. Countries shows the heading, `home.popular` and the link; **Regions and Global show their whole list** (`GET /destinations?type=`) with neither heading nor link. The logo is `assets/brand/logo.svg`, 36px tall. |
| 02, 03 (hero strip) | 12px radius. 02: lines centred with 8px gaps; 03: lines spread top to bottom (`justify-between`), glass chips with a backdrop blur. Chips "تفعيل فوري" (02 with an `emerald-400` dot, 03 without), "4G/5G" and "Hotspot". | 11.1.1 (info chips): 6px radius. | `HeroStrip`: **16px** radius (§0 #4, hero cards), 140px minimum height (grows with large text), lines **centred** with 8px gaps on both pages, no blur. The photo sits under `primary` at 85% on the start side to 30% on the end side; without a photo the card is the navy gradient. Countries: 32px flag with a white 25% ring and the operators line; regions and global: the icon in a `cyanLight` 25% circle and "N دولة بشريحة وحدة". Chips: **no "تفعيل فوري"** (CliQ orders wait for an admin to confirm the transfer, so the eSIM isn't instant). Instead **"تبدأ عند أول استخدام" / "Starts on first use"** with a **`success`** dot, shown **only when every package** of the destination has `validity_starts = on_first_use` (API.md §2.3); with no packages, or any `on_install` or unknown value, it's left out. Then each package `speed`. **No "Hotspot" chip:** the API has no hotspot field (add one to `Package` if it's wanted). `InfoChip` uses the chip radius **`rMd` 8**. |
| 02, 03 (package cards, duration chips) | 02: selected card has a 2px `accent` border on `selectedTint` and an 18px filled `check_circle` after the amount; the gold badge is `gold` with `primary` text; the badge card gets a 12px top margin (the badge overlaps the gap above by 10px); chips 13/600 with a 12/500 count, the same weight selected or not. 03: selection in cyanLight `#00B4D8` with a 20px check **before** the amount; badge `goldGlow` with `#442D00` text; unselected chips 13/500; unlimited cards titled "بيانات غير محدودة" with "صالحة 3 أيام • 2GB/يوم سرعة 5G". | — | `PackageCard` uses the **02** values (§0 #5: selection is `accent`): 72px minimum, radius 12, 16 × 12 padding (15 × 11 when the 2px border shows, so nothing moves). Title "5 GB" / "500 MB" (LTR, MB when `data_gb < 1`) or **"غير محدودة ∞"**. Second line: "صالحة 7 أيام", then for unlimited " • 1 GB بسرعة عالية" + **"يومياً" only when `daily_cap.period = "day"`** + "، بعدها 512 Kbps" (`after_cap`); it wraps to 2 lines, and the cap values never break in the middle. Price 16/700 at the end, with `original_price` struck through (12/500 muted) above it. `BestValueBadge`: **`gold` with `primary` text**, 10/700, 10px above the card, 12px from the start; the card **reserves those 10px** above itself, so the badge never covers the card before it (so the package list puts only 2px before a badge card, instead of its 10px gap: the eye sees 02's 12). `DurationChips`: 36px pills in a **48px tap area**, labels 13/600 in both states, count "(2)" 12/500 in LTR; "الكل (N)" first. |
| 03 (covered-countries sheet) | Each row has the flag emoji, the name, the English name, the operators and a "5G" tag; a grey borderless 40px search field under a divider; the info icon in cyanLight; the note says the eSIM moves to "the strongest network". | — | `covered_countries` (API.md §3.4) gives only `code`, `name` and `flag_url`, so a row is a 28px `FlagAvatar` and the name (14/700), with dividers, and no English name, operators or tag. The search is the app's `SearchField` (48px, bordered). It runs on the device, ignores case, diacritics and alef / yaa / taa-marbuta variants, and also matches the ISO code. It shows the compact empty state when nothing matches. The note's icon is `secondary` (§0 #5), and the note doesn't promise "the strongest" network. The sheet covers the tab bar (root navigator) and keeps its height while the search narrows the list. |
| 11.1, 11 (guest state) | No frame for the in-tab login prompt. | — | `GuestLoginPrompt` reuses the 11.1a empty state: `account_circle` icon, "سجّل دخولك", subtitle and a "تسجيل الدخول" button. Add a frame. |
| Loading states | No frame for skeletons. | — | Pulsing `surfaceContainer` blocks in the loaded layouts: a 64px destination row and an order card. Add a frame. |

---

## 2. Theme

Location: `lib/core/theme/`. Build a `ThemeData` from these tokens and expose app-specific ones through a `ThemeExtension` (`AppColors`, `AppShadows`).

### 2.1 Colors (`app_colors.dart`)

| Token | Hex | Use |
|---|---|---|
| `primary` | `#0B325E` | Primary buttons, titles, selected duration chip, app-bar icons |
| `primaryDark` | `#001D3E` | Pressed primary, gradients |
| `navyDark` / `textPrimary` | `#0A2540` | Body headings, toasts, scrims (50–60%) |
| `secondary` | `#006972` | Links, active tab, outline accents, list icons |
| `accent` | `#00A6B4` | Selected card border, focus ring, gauge end |
| `cyanLight` | `#00B4D8` | Spinners, unread dot, OTP active box |
| `selectedTint` | `#F0FDFA` | Background of a selected card or option |
| `cyanTint` | `#E6F7F9` | Compat-unknown banner, install-steps row |
| `secondaryContainer` | `#74EEFD` | Unread notification at 15% |
| `secondaryFixed` | `#8CF2FF` | Empty-state circles, promo chip (30–40%) |
| `gold` | `#E5A93C` | "Best value" badge (text `#0B325E`) |
| `goldGlow` | `#F7CA65` | Badge variant, decorative |
| `background` | `#F7FAFD` | Scaffold |
| `surface` / `card` | `#FFFFFF` | Cards, sheets, app bar, tab bar |
| `surfaceLow` | `#F1F4F7` | Input fill, chips, copy rows |
| `surfaceContainer` | `#EBEEF1` | Bell button, flag circles |
| `surfaceHigh` | `#E5E8EB` | Disabled button background; cancelled status chip (with `textBody` text) |
| `border` | `#E2E8F0` | Card and input borders, dividers, gauge track |
| `outlineVariant` | `#C3C6D0` | Placeholders, inactive dots, checkbox border |
| `textBody` | `#43474F` | Long-form body text (legal pages) |
| `textMuted` | `#627D98` | Secondary text, inactive tabs |
| `success` / `successSurface` / `successText` | `#10B981` / `#ECFDF5` / `#065F46` | Active, supported, paid |
| `warning` / `warningSurface` / `warningText` | `#F59E0B` / `#FFFBEB` / `#92400E` (or `#604100`) | Pending, not installed, unsupported |
| `expired` / `expiredSurface` | `#64748B` / `#F1F5F9` | Expired (cancelled has its own darker grey: `textBody` on `surfaceHigh`) |
| `error` / `errorContainer` | `#BA1A1A` / `#FFDAD6` | Errors, logout, delete, badge |
| `whatsapp` | `#25D366` | WhatsApp button and support |
| Gradients | navy `#0B325E → #0A2540`; usage `#0B325E → #00A6B4`; splash radial `#0E3D70 → #0B325E → #06182C` | |

Map them onto `ColorScheme.light(primary: #0B325E, secondary: #006972, tertiary: #E5A93C, error: #BA1A1A, surface: #FFFFFF, …)`.

### 2.2 Typography (`app_text_styles.dart`)

Font families: **IBM Plex Sans Arabic** and **IBM Plex Sans**. Bundle weights 400, 500, 600 and 700 under `assets/fonts/`. The theme is built per locale (`AppTheme.light(locale)`), and follows the current locale:

- **Arabic:** `fontFamily` IBM Plex Sans Arabic, with IBM Plex Sans as `fontFamilyFallback`.
- **English:** `fontFamily` IBM Plex Sans, with IBM Plex Sans Arabic as `fontFamilyFallback`.

The type-scale styles below set no family; text using them takes the family from the current theme.

| Style | Size / Line height | Weight | Maps to `TextTheme` |
|---|---|---|---|
| `metricDisplay` | 32 / 38 | 700 | `displaySmall` |
| `headlineXl` | 28 / 36 | 700 | `headlineLarge` |
| `headlineLg` | 22 / 30 | 700 | `headlineMedium` |
| `headlineMd` | 18 / 26 | 600 | `titleLarge` (app-bar titles, sheet titles) |
| `bodyLg` | 16 / 24 | 400 | `bodyLarge` |
| `bodyMd` | 14 / 20 | 400 | `bodyMedium` |
| `labelLg` | 14 / 20 | 600 | `labelLarge` (buttons, field labels) |
| `labelMd` | 12 / 16 | 600 | `labelMedium` (chips, badges) |
| `labelSm` | 10 / 14 | 500 | `labelSmall` (tab labels, footnotes) |

Phone numbers, GB values, prices, order numbers and OTP boxes are rendered **LTR** inside RTL text (`Directionality` or `bidi` helper).

### 2.3 Spacing (`app_tokens.dart`)

`xs 4 · sm 8 · md 16 · lg 20 · xl 24`. Screen margin is `16`, grid gutter `12`, and the minimum touch target `48×48`. The bottom tab bar is `64` high plus the safe area, the app bar `56` (64 on Profile), and sticky CTA bars use `16` padding.

### 2.4 Radius

| Token | px | Use |
|---|---|---|
| `rSm` | 4 | Network badge (5G) |
| `rMd` | 8 | Status tags, chips, copy rows, QR frame, small buttons |
| `rLg` | 12 | **Buttons, inputs, cards, list rows, OTP boxes** |
| `rXl` | 16 | Hero/profile cards, cards inside sheets |
| `rSheet` | 24 (top only) | Bottom sheets |
| `rFull` | 9999 | Pills, duration chips, FAB, avatar, badges |

### 2.5 Elevation

- **L1 (cards):** `0 2 8 -2 rgba(10,37,64,.06)` plus `0 1 3 0 rgba(10,37,64,.04)` and a 1px `border`.
- **L2 (active eSIM, promos):** `0 8 20 -4 rgba(0,166,180,.12)` plus `0 4 10 -2 rgba(10,37,64,.06)`.
- **L3 (sheets, floating WhatsApp button, modals):** `0 12 28 -6 rgba(10,37,64,.18)`.
- **Sticky footer:** `0 -4 16 rgba(10,37,64,.06)`.

### 2.6 Icons

The designs use **Material Symbols Outlined** at weight 500, with FILL 1 for active or selected icons. Use the `material_symbols_icons` package. Directional icons (`arrow_forward` as RTL back, `chevron_left`, `arrow_back` in CTAs) must flip with `Directionality`, so use `Icons.adaptive`-style helpers or `matchTextDirection: true`. The WhatsApp logo is an SVG asset.

---

## 3. Shared widgets (`lib/core/widgets/`)

| Widget | Used in | Notes |
|---|---|---|
| `AppButton.primary / .secondary / .text / .danger / .whatsapp` | everywhere | 48px, radius 12, scales to 0.98 when pressed, `loading` state with spinner and text ("جاري الإرسال..."), disabled style `#E5E8EB` with muted text. Optional leading or trailing icon that flips in RTL. |
| `StickyCtaBar` | 02, 03, 04, 04c, 11.2, 11.4, 11.1.2 | White, top border, footer shadow. Optional total label and value on the start side ("الإجمالي 6.50 د.أ") and the CTA on the end side. Respects the safe area. |
| `AppTopBar` | all pushed screens | 56px, centred title 18/600, RTL-aware back, optional actions (EN pill, "mark all read", close). Optional subtitle (order no.). Frosted variant. |
| `AppBottomTabBar` | shell | 3 items. Active colour `secondary` with a filled icon and a 16×4 pill indicator. |
| `AppTextField` | auth, 04c, 11.2, 11.4 | Label above, 48px, radius 12, `surfaceLow` fill or bordered variant, focus ring in `accent`, error text, optional leading icon, `obscure` toggle, LTR option. |
| `PhoneField` | 10, 10.1, 10.2, 04 (read-only), 11.2 | Jordan flag and `+962` prefix block, divider, 9-digit LTR input with the hint `7X XXX XXXX`. `readOnly` variant with a "موثّق" (verified) chip. Normalizes the number to E.164. |
| `PasswordField` + `PasswordStrengthMeter` + `MatchHint` + `RuleChip` | 10.1, 10.3, 11.4 | 4 bars (weak red / medium amber / strong teal). Rule: at least 8 characters including a number. |
| `OtpInput` | 10.1.2 | 6 boxes, 48×56, radius 12, autofill (`AutofillHints.oneTimeCode`), auto-advance, backspace goes back, paste support, error state. Always LTR. |
| `ResendTimer` | 10.1.2 | Countdown from the server's `resend_cooldown`. When it ends: "resend", plus "send by SMS instead". |
| `AppBottomSheet` | 03, 09.x, 10.1.1, 11.1.2, 11.3, 11.5.1 | Top radius 24, 40×4 handle, title and close button, navy 50% scrim, L3 shadow. Helper `showAppSheet()`. |
| `SelectableOptionCard` | 10.1.1, 11.3, 04 payment methods, 11.1.2 | Radio-style card. Selected: 2px `accent` border on `#F0FDFA`. Optional leading icon, badge ("مُستحسن", "الأسرع", "-5%"), and expandable body (CliQ details). |
| `UnderlineTabs` | 01, 01.1, 02, 03, 11.7 | 44px, equal-width, 3px underline in `secondary` (see §1.3). |
| `DurationChips` | 02, 03 | Pills with counts ("7 أيام (2)"). Active is navy filled. |
| `SearchField` | 01, 01.1, 09, 11.6, covered-countries sheet | 44–56px, `search` icon, clear button, debounced `onChanged`. |
| `DestinationRow` | 01, 01.1, 02 (regional), 09 | 64px, radius 12. Flag or icon circle, name and subtitle, "من X د.أ", chevron. Optional "الأكثر طلباً" (most popular) badge. |
| `FlagAvatar` | many | Circular flag from an image URL or emoji, sizes 24, 28, 32 and 36, plus an overlapping stack ("+29"). |
| `PackageCard` | 02, 03, (11.1.2 compact) | GB (metric, LTR) or "غير محدودة ∞", validity, optional daily cap or speed, price. Selected state, **`BestValueBadge`** (gold pill at −10px top). |
| `CompatBanner` | 01, 02*, 03* | 3 variants: supported (green `check_circle`), unknown (cyan `smartphone`, "افحص" (check)), unsupported (amber `warning`). Tapping opens `/device-check`. |
| `DeviceCompatRow` | 04, 04a | Compact supported or warning row inside checkout. |
| `HeroStrip` | 02, 03 | 140px image with navy gradient overlay, flag or icon, names, operators, glass chips. |
| `GlassChip`, `InfoChip` | 02, 03, 11.1.x | Small pill chips ("4G/5G", "15 يوم"). |
| `PromoCarousel` | 01 | 88% wide slides, 96px high, dots, auto-advance every 5s and pause on touch. Shows the banner image; its title on one of 3 backgrounds until the image loads (see §1.3). |
| `StatusBadge` | 11.1, 11.1.x, 06 | One state per API order status (API.md §2.4): `awaiting_payment`, `processing`, `ready`, `active` (with pulsing dot), `expired`, `cancelled`, `failed`. Built on semantic colours. |
| `OrderCard` | 11.1 | Header (flag, title line, price), meta (order no., date, method icon), status badge, action row. |
| `UsageBar` / `UsageGauge` | 11.1.1c (MVP), (11.7) | Linear 8px gradient bar ("used X of Y", "Z left"). The design doc's circular 120px gauge is available as an option. |
| `CopyRow` | 04b, 11.1.1a | Label and value (LTR) with a "نسخ" (copy) button. Copies to the clipboard and shows a toast. |
| `InstallCard` | 06a, 11.1.1b/c | Quick install (`bolt`), divider, `QrView` (`qr_flutter`) with "save image" (PNG through the `share_plus` share sheet), install-steps row, installed or reinstall note, and a "being prepared" state. |
| `ResultScreen` | 04d, 06, 06a, failure | Hero circle (amber, green or red with glow), title, subtitle, slot for an order card, actions. |
| `EmptyState` | 01.1, 11.1a, 11.5a, 11.7, 09 | 96px tinted circle with an icon, title, subtitle, optional CTA or links. |
| `ErrorView` + `Skeleton` | all data screens | Retry with `wifi_off`, shimmer placeholders for rows and cards. |
| `WhatsAppFab` / `WhatsAppSupportCard` | 01, 01.1, 02, 03, 11.1, 10.2, 10.3, 06, 11.1.1, 11.6 | URL from `app-config.support.whatsapp_url`, optionally with a prefilled message (order no.). Hidden when the URL is missing. |
| `MenuList` / `MenuTile` | 11 | 52px rows, `secondary` icon, trailing value or badge, chevron, dividers. |
| `AppToast` | copy actions, saves | Navy pill snackbar. |
| `ConfirmDialog` | cancel order, delete card, delete account, logout | |
| `GuestLoginPrompt` | 11.1, 11 (guest) | Built on `EmptyState`, with a "Log in" button that returns to the same tab. The same widget on both tabs. |
| `PromoCodeRow` | 04 | Collapsed "عندك كود خصم؟" row; expands to a field and "Apply"; applied state shows the code with "Remove"; a message under the field for each coupon reason. |
| `PriceText` | everywhere | Formats "6.50 د.أ" / "6.50 JOD" with Western digits. Follows the text direction (in Arabic it reads from the right, as in Stitch); only the number is an LTR isolate. |

---

## 4. `lib/` folder structure (by feature)

```
lib/
├── main.dart                         # ProviderScope + JawroamApp
├── app/
│   ├── app.dart                      # MaterialApp.router, theme, locale from localeProvider
│   ├── router.dart                   # GoRouter, routes, auth redirect
│   └── app_shell.dart                # StatefulShellRoute scaffold + AppBottomTabBar
├── core/
│   ├── config/        app_config.dart (API_BASE_URL via --dart-define),
│   │                  remote_app_config.dart (links + features, tolerant parsing),
│   │                  app_config_provider.dart (remoteAppConfigProvider: loaded at Splash;
│   │                  defaults when it fails)
│   ├── network/       dio_provider.dart, api_response.dart (status/message/data),
│   │                  api_exception.dart (error_code, errors map, HTTP),
│   │                  interceptors/ (auth_token, client_headers, session_expiry, logging)
│   ├── storage/       secure_storage.dart (token + cached user JSON), prefs (language)
│   ├── session/       session_provider.dart (token + current user, login/logout, restore from cache)
│   ├── locale/        locale_provider.dart (ar default, persisted, synced to PATCH /settings)
│   ├── theme/         app_colors.dart, app_text_styles.dart, app_tokens.dart,
│   │                  app_shadows.dart, app_theme.dart
│   ├── utils/         formatters.dart (price, GB, digits), phone.dart, bidi.dart,
│   │                  launchers.dart (WhatsApp, URL), device_info.dart
│   └── widgets/       (all shared widgets from §3, one file each)
├── l10n/              app_ar.arb, app_en.arb (+ generated)
└── features/
    ├── splash/            presentation/splash_screen.dart, data/app_config_repository.dart
    ├── store/             # 01, 01a, 01.1
    │   ├── data/          catalogue_repository.dart (home, destinations, destination details)
    │   ├── domain/        home_data.dart, destination.dart
    │   └── presentation/  store_page.dart, all_destinations_page.dart, controllers, widgets/
    ├── packages/          # 02, 03 + covered-countries sheet
    │   ├── data/ domain/ presentation/ (destination_packages_page.dart, widgets/)
    ├── device_check/      # 09 and 09.1–09.3, the catalogue and check kept on the phone, compat state for CompatBanner
    ├── auth/              # 10, 10.1, 10.1.1, 10.1.2, 10.2, 10.3
    │   ├── data/          auth_repository.dart
    │   ├── domain/        auth_user.dart, otp.dart (channel, purpose, send result), registration.dart
    │   └── presentation/  login_page, register_page, otp_method_sheet, verify_otp_page,
    │                      forgot_password_page, reset_password_page, controllers
    ├── legal/             # 10.4, 10.4a, 10.4b (webview_flutter)
    ├── checkout/          # 04, 04a, 04b, promo row, 06, 06a, failure (04c, 04d Post-MVP)
    │   ├── data/          checkout_repository.dart (hyperpay_gateway.dart Post-MVP)
    │   ├── domain/        checkout_options.dart (incl. coupon state), order.dart, cliq_details.dart
    │   └── presentation/  checkout_page, widgets/promo_code_row, widgets/cliq_details,
    │                      payment_pending_page, payment_success_page, order_failed_page,
    │                      checkout_errors.dart (card_payment_page, processing_page Post-MVP)
    ├── esims/             # 11.1, 11.1a, 11.1.1a/b/c (11.1.2 Post-MVP)
    │   ├── data/          orders_repository.dart, tutorials_repository.dart
    │   ├── domain/        tutorial.dart (orders use checkout/domain/order.dart)
    │   └── presentation/  esims_page, esim_details_page, install_steps_page, install_polling,
    │                      widgets/ (pending, ready and active sections)
    ├── account/           # 11, 11.2, 11.3, 11.4, delete account
    ├── payment_methods/   # 11.5, 11.5a, 11.5.1
    ├── help/              # 11.6
    └── notifications/     # 11.7 + unread count for the 01a bell / 11 badge
```

Conventions:
- Each feature has `data` (repositories that call Dio and return domain models), `domain` (plain immutable models with tolerant `fromJson`) and `presentation` (pages, Riverpod `Notifier` or `AsyncNotifier` controllers, and feature-only widgets).
- Repositories are exposed as `Provider`s so tests can override them.
- No hard-coded strings: every label goes into both ARB files.
- From the old app at `../jawroam-app-old`, **port only the Dio interceptors** (client headers, auth token, session expiry), adapted to the new envelope and error codes. **Nothing else is ported:** its auth, OTP and checkout models, repositories and `hyperpay_gateway` target the old `mobile-api` contract (old envelope, `phone_not_verified`), and would bring back behaviour this plan removed. Write those fresh against [API.md](API.md).

**Packages to add:** `webview_flutter`, `url_launcher`, `device_info_plus`, `package_info_plus`, `qr_flutter`, `cached_network_image`, `flutter_svg`, `material_symbols_icons`, `intl`, `shared_preferences`, `share_plus` (share and save the QR image through the system share sheet; no gallery plugin), `flutter_markdown_plus` (tutorial bodies, with `MarkdownBody`; it replaces the discontinued `flutter_markdown`), and `shimmer` (optional). Post-MVP (Phase 7): a HyperPay mSDK plugin.

---

## 5. API endpoints per screen (`{BASE_URL}/api/v1/mobile`)

The full contract is in **[API.md](API.md)**. It's a **target design** for a new API that will be built from scratch on the backend branch `mobile-v1`, created from the latest `origin/getroamify-integration` (the backend's real main line), pinned at `e6769f2` in API.md and re-checked before each backend group. That branch sells packages from two eSIM providers, eSIM Access and Roamify; the API hides which provider a package comes from. The old `mobile-api` branch is used only to understand business logic. This section maps each screen to its endpoints and lists the rules the app depends on.

**Rules the app depends on** (details in API.md §1):

- **Headers:** `X-Platform` and `X-App-Version` are required on every request. Without them the server returns 422 `invalid_client`. Also send `Accept-Language` (`ar` or `en`), the optional `X-Device-Model`, and `Authorization: Bearer <token>` when signed in.
- **One envelope everywhere:**
  - Success: `{status:true, message, data}`. `data` is always an object.
  - Error: `{status:false, message, error_code, errors?, data?}`.
  - Branch on `error_code`. `errors` appears only with 422 `validation_failed`. `data` carries OTP timings and lockout details.
- **Money:** every price is `{amount, currency}`, in JOD in the MVP. The app formats it.
- **Status codes the app handles everywhere:**
  - 401 `unauthenticated`: clear the token and cached user and go to Login.
  - 403 `account_suspended`: sign out the same way and show the server's message.
  - 426 `update_required`: show the update screen.
  - 429: never auto-retry.

| Screen | Endpoint | API.md | Notes |
|---|---|---|---|
| 00 Splash | `GET /app-config` | §3.1 | `min_app_version`, `store_urls`, `features.{card_payment, saved_cards}`, `links.devices_url`, `legal.*`, `support.whatsapp_url`. Never returns 426. |
| 00 Splash | `GET /auth/me` | §4.7 | Only when a token is stored. Returns `user` and `esims.{total, awaiting_payment}`. Offline, the app starts from the cached user. |
| 01 / 01a Store | `GET /home`, `GET /destinations?type=` | §3.2, §3.3 | `banners`, `popular`, and `tabs.*.count` for "+190". |
| 01.1 All destinations | `GET /destinations?type=&search=` | §3.3 | `type` is `country`, `region` or `global`. Not paginated. |
| 02 / 03 Packages | `GET /destinations/{slug}` | §3.4 | Returns `destination`, `packages`, `covered_countries` (03 sheet) and `covering_regions` (02). Packages are purchasable only: daily packages are never returned, packages from the location's other provider and travel-date packages are left out. eSIM Access unlimited packages come as one offer per period (3/7/14/30 days, checkout needs `days`); Roamify unlimited packages are one offer with a fixed duration. Each package has `type`, `days`, `data_gb`, `daily_cap` (with `period`), `best_value`, `validity_starts` and `price`. |
| 04 Checkout, 04a, promo row | `GET /checkout/options?package_id=&days=&coupon_code=` | §6.1 | `days` always sent; `coupon_code` once a code is applied. `methods[]` contains only `cliq` in the MVP, with `available`, `unavailable_reason`, `original`, `package_discount`, `coupon_discount`, `payment_discount`, `total` and `coupon` (`applied`, `reason`). An unusable code still returns 200 with a `reason`. `contact` gives the read-only phone only. |
| 04b CliQ | `POST /orders` `{package_id, days, payment_method: cliq, coupon_code?}` | §6.2 | Returns `order.cliq.{alias, amount}` (and `payment_ref`, not for display, §2.4). No expiry and no countdown: the order stays pending until an admin approves or cancels it. A second CliQ order the same day gives 429 `cliq_daily_limit`; a coupon that can't be used gives 422 `coupon_*`. |
| 06 Pending → 06a Success | `GET /esims/{id}` | §6.5 | Poll at most every 15s. `ready` or `active` leads to 06a; `cancelled` or `failed` leads to the failure state. On 06a (and 11.1.1b), keep polling every 15s while `ready` and `install.available` is `false`. |
| 09 Device check | `GET /devices`, `GET /devices/check` | §3.6, §3.7 | The list is kept on the phone and revalidated (ETag / 304). The check runs at launch at most once a day per model and data version, and feeds the compat banners (01, 02, 03) and 04a. |
| 10 Login | `POST /auth/login` | §4.4 | Errors: `account_not_found`, `invalid_credentials`, `account_suspended`, `too_many_attempts`. No verification step. |
| 10.1 Sign up | `POST /auth/register` | §4.1 | Checks only: creates no account and returns no token. Returns `{phone, whatsapp_available}`. One `accept_terms` field. |
| 10.1.1 / 10.1.1b | `POST /auth/otp/send` `{purpose, channel}` | §4.2 | `resend_cooldown`, `sends_remaining` and `blocked_until`. Errors `otp_cooldown` and `otp_blocked` carry the same timings in `data`. |
| 10.1.2 Verify | `POST /auth/otp/verify` `{purpose, code}` | §4.3 | `register` also sends the sign-up fields, creates the account and returns 201 `{token, user}`; `reset` returns `{reset_token}`. |
| 10.2 Forgot | `POST /auth/otp/send` with `purpose=reset` | §4.2 | An unknown phone gives 404 `account_not_found`, and nothing is sent. |
| 10.3 New password | `POST /auth/reset-password` | §4.5 | Returns `{token, user}`, so the user is signed in. |
| 10.4 Legal | `app-config.legal.*` | §3.1 | |
| 11 Profile | `GET /auth/me`, `POST /auth/logout`, `POST /account/delete` | §4.6, §4.7, §5.4 | Deletion is refused with 409 `account_has_open_orders` while an order is awaiting payment or processing. Show the server's `message`, and link to the orders in `data.open_orders`. |
| 11.1 / 11.1a Orders | `GET /esims` | §6.4 | `status` is one of `awaiting_payment`, `processing`, `ready`, `active`, `expired`, `cancelled` or `failed`. |
| 11.1.1a/b/c Details | `GET /esims/{id}`, `GET /tutorials?stage=install` | §2.4, §3.5 | "Complete payment" uses the `cliq` block already in the order. The payment card's discount lines come from `discount` (`null` when the order wasn't discounted). `esim.install` has the LPA, install URLs, QR and a shareable `share_url`. `status` `ready` gives 11.1.1b and `active` gives 11.1.1c. `esim.usage` (bytes, `unlimited` flag, `updated_at`) feeds the usage bar; `null` until the first reading. `esim.expires_at` is `null` before activation. |
| 11.2 Edit | `PATCH /profile` | §5.1 | `current_password` is required when the email changes, which includes adding and removing it (`email: null`). The email must not belong to any other user. |
| 11.3 Language | `PATCH /settings` `{locale}` | §5.3 | |
| 11.4 Password | `PUT /profile/password` | §5.2 | The current token stays valid. |
| 11.6 Help | `GET /app-config`, `GET /tutorials` | §3.1, §3.5 | The FAQ is static ARB text. |

Post-MVP endpoints are listed in API.md §9. API.md §8 lists what each provider supports, from the Roamify integration code. Activation, usage, expiry, top-up, QR/install data and operators are all supported. What still needs a test with real eSIMs: the daily-cap period, usage for some Roamify packages, and the usage total for eSIM Access unlimited eSIMs.

---

## 6. Build order: MVP (Phases 0–5, CliQ only, with promo codes)

Each step ends with the screen working in **ar (RTL) and en (LTR)**, with loading, error and empty states, and with every string in both ARB files. The MVP uses only the endpoints in §5 ([API.md](API.md) groups 1–7). Each phase can start as soon as its backend group is deployed (API.md §11). The app reads a missing feature flag as `false`, which gives the same MVP behaviour.

**Phase 0: Foundation** (no screens)
1. Add the MVP packages and bundle the IBM Plex Sans Arabic and IBM Plex Sans fonts.
2. Theme: `app_colors`, `app_text_styles`, `app_tokens`, `app_shadows`, `app_theme` from §2.
3. Network: `AppConfig` (`--dart-define=API_BASE_URL`), `dioProvider`, client-headers, auth-token, session-expiry (401 and 403 `account_suspended`) and update-required interceptors, `ApiException` mapping. Port only these interceptors from the old app (§4).
4. `secure_storage` token and cached-user store, `sessionProvider`, `localeProvider` (persisted, ar default).
5. `remoteAppConfigProvider` with tolerant parsing of `features.card_payment` and `features.saved_cards` (default `false`), plus unit tests for missing and invalid values.
6. `go_router` with the shell and 3 placeholder tabs, the auth redirect (guest tabs show an in-tab login prompt instead), the feature-flag redirect (§0.1), and the update-required route.
7. Core widgets: `AppButton`, `AppTopBar`, `AppBottomTabBar`, `AppTextField`, `AppBottomSheet`, `EmptyState`, `GuestLoginPrompt`, `ErrorView`, `Skeleton`, `AppToast`, `PriceText`, `StatusBadge`, `WhatsAppFab`.

**Phase 1: Browse (guest)**

8. **00 Splash** and the **update-required** screen: loads `GET /app-config` into `remoteAppConfigProvider` (falls back to defaults if it fails), shows update-required when the version is below `min_app_version` or after any 426, then the token check and `/auth/me` (the cached user when offline).
9. **01 Store** (guest) with `SearchField`, `PromoCarousel`, `UnderlineTabs`, `DestinationRow`, `CompatBanner` and `GET /home`. There's no device-check API in the MVP, so the banner uses the "unknown" variant.
10. **01.1 All destinations**, using `GET /destinations` with search and the empty state.
11. **02 Country packages** with `HeroStrip`, `DurationChips`, `PackageCard`, `BestValueBadge`, `StickyCtaBar` and the 02a/02b banners.
12. **03 Region packages** plus the covered-countries sheet and the 03a/03b banners. Duration chips on both tabs.
13. **09 Device check** entry point: opens `app-config.links.devices_url` in a web view. The native catalogue and the 09.1–09.3 sheets need a `/devices` API and are Post-MVP.

**Phase 2: Auth** (phone + password; OTP only for sign-up verification and forgot password)

14. **10 Login** with `PhoneField` and `PasswordField`.
15. **10.1 Sign up** with field-level 422 errors. Keeps the form in memory until 10.1.2 creates the account.
16. **10.1.1 OTP method sheet** and the **10.1.1b** rate-limited state. Forgot password always shows both channels.
17. **10.1.2 Verify OTP** with `OtpInput` and `ResendTimer`, for the `register` and `reset` purposes.
18. **10.2 Forgot password** → **10.3 New password** with `PasswordStrengthMeter`.
19. **10.4 / 10.4a / 10.4b** legal web views.
20. **01a** logged-in header: no Login button. The bell stays hidden until Notifications ships (Post-MVP).

**Phase 3: Purchase (CliQ only, with promo codes)**

21. **04 Checkout**: `GET /checkout/options` (always with `days`), payment methods with `SelectableOptionCard` (an unavailable CliQ is shown disabled with its reason), price summary, read-only phone (no email), `DeviceCompatRow` (04a), and the **promo-code row** (`coupon_code` on options and on `POST /orders`, a message for each coupon reason). Card and "save card" render only when their flags and `available` allow (§0.1); in the MVP, only CliQ shows. Handle the "no method available" error state.
22. **04b CliQ**: `POST /orders` (`payment_method: cliq`) with `CopyRow` (no countdown), a message for every error code in API.md §6.2 plus a generic fallback, and lost-response recovery.
23. **06 Pending** (with the WhatsApp chip and the new subtitle): polls `GET /esims/{id}` and leads to **06a Success** (install card) once the order is confirmed. 06a keeps polling while the install data isn't ready.

**Phase 4: My eSIMs**

24. **11.1 Orders list** (tab شرائحي) and the **11.1a** empty state, using `GET /esims` with pagination. Guests see the in-tab login prompt.
25. **11.1.1a Pending details**: "Complete payment" reopens the CliQ details from the order's `cliq` block. Cancel order is hidden (Post-MVP).
26. **11.1.1b Not installed**: `InstallCard` (quick install, QR, save image through the share sheet, steps), polling while `install.available` is `false`. Download invoice is hidden (Post-MVP).
27. **11.1.1c Installed** (status `active`): status chip, days left from `esim.expires_at`, **`UsageBar` from `esim.usage`** (data, unlimited and "not available yet" states), install card in its installed state. "اشحن الشريحة" on WhatsApp when `esim.can_top_up` is true, else "اشتري باقة جديدة".

**Phase 5: Account**

28. **11 Profile**: `MenuList`, logout, delete account (handle 409 `account_has_open_orders`). Guests see the in-tab login prompt. Notifications shows with `push_notifications` (on or off, T-6.10). Payment methods appear only when `saved_cards` is `true`, so they're hidden in the MVP.
29. **11.3 Language sheet**: switches the locale immediately and calls `PATCH /settings`.
30. **11.2 Edit account**.
31. **11.4 Change password**.
32. **11.6 Help**: WhatsApp card, FAQ search and accordion from static ARB content, guide tiles.

**MVP release checklist**

33. Widget tests for `OtpInput`, `PhoneField`, the checkout state machine (CliQ and promo code) and the flag redirects, and repository tests with a mocked Dio. Golden tests in both directions are **optional** (TASKS T-R.3); without them, compare the key screens with Stitch by hand in both languages.
34. Accessibility pass (48px targets, semantics labels, text scale), app icons and splash assets from Stitch.
35. Check with both flags `false` and with `/app-config` unreachable: no card UI, no payment-methods menu, and direct navigation to `/checkout/card/…` or `/account/payment-methods` redirects away.

---

## 7. Post-MVP

Everything here is built after the MVP release. The flagged features (Phases 7 and 8) can be shipped in an app update while the flags stay `false`, and then **switched on from the backend without another release**.

**Phase 6: Needs new backend endpoints (API.md §9)**

36. **11.7 Notifications** inbox, plus the bell and unread dot on 01a and the menu badge on 11.
37. **09 Device check, native**: `/devices` catalogue, the 09.1–09.3 sheets, and `/devices/check` for the compat banners.
38. **11.1.2 Top-up sheet** and CliQ checkout with `esim_id` (v1 tops up on WhatsApp instead).
39. Cancel order (11.1.1a) and invoice download. The full list of backend gaps is in [API.md §9](API.md#9-out-of-scope-post-mvp).
40. Apple Pay / Google Pay in **04**, and coupons on card payments and top-ups.
41. FAQ from `/faqs`, push notifications (FCM).

**Phase 7: Card payment** (behind `features.card_payment`)

42. Add the HyperPay mSDK plugin. Register `com.jawroam.app.payments://result` on Android and iOS (§0, 9c). Test `integrity=true` in test mode (open item in the API contract).
43. Card option in **04** (flag + `available`) → `POST /orders` (`payment_method: card`) → **04c Card payment** (HyperPay custom UI).
44. **04d Processing**: verify once immediately after the SDK returns, then poll every 30s. Leads to **06a** or the failure screen (`ResultScreen`); `review` leads to support.
45. Test with the flag `false` → `true` → `false` against a test backend.

**Phase 8: Saved cards** (behind `features.saved_cards`, needs `card_payment`)

46. **11.5 / 11.5a / 11.5.1** payment methods, using new `/payment-methods` endpoints.
47. Profile menu item and the "save card" checkbox in 04 and 04c, all shown only when the flag is on.
