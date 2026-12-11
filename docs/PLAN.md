# Jawroam Flutter App: Build Plan

Source: the Stitch project **"Jawroam eSIM Design System"** (46 visible, numbered screens, read in order 00 → 11.7). Hidden or draft frames were ignored. API paths come from `jawroam-app-old/mobile-orders-api.md` and from the endpoints the old app already calls.

Already set up in this project: ar/en ARB localization with RTL (Arabic is the default and the template ARB), `dio`, `flutter_riverpod`, `go_router` and `flutter_secure_storage`.

> **MVP scope:** Phases 0–5 in §6, with **CliQ as the only payment method**. Card payment (04c, 04d, HyperPay), saved cards (11.5, 11.5a, 11.5.1), every endpoint marked 🆕, and the screens that depend on them are **Post-MVP** (§7). Card payment and saved cards sit behind backend feature flags (§0.1), so they can be switched on without a new app release.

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
| 9 | Checkout shows **Apple Pay**, a **promo code**, **"save card"** and a **custom card form**. The API offers only `card` (HyperPay native SDK) and `cliq`, with no promo code and no saved cards. | **MVP ships CliQ only**, fully working. Card payment (04c with HyperPay's custom-UI SDK, 04d) and saved cards (11.5) are built Post-MVP behind the feature flags in §0.1. Apple Pay and promo code stay hidden until the backend supports them (🆕 in §5). |
| 9b | Authentication | Keep **phone + password** as designed. **OTP is used only for** phone verification at sign-up (including a login with a not-yet-verified phone, which resumes that verification) **and for forgot password**. No OTP login and no OTP on other actions, to keep OTP costs low. |
| 9c | App ids and payment deep link | The app id is **`com.jawroam.app`** on both platforms: Android `namespace` and `applicationId`, and the iOS `PRODUCT_BUNDLE_IDENTIFIER` (`com.jawroam.app.RunnerTests` for the test target). The payment return is **`com.jawroam.app.payments://result`**, which already matches the backend's `shopper_result_url`. HyperPay needs it in lowercase, and it is. |
| 10 | Checkout with device "not supported" (02b, 03a, 04a) only shows a warning. | Show the warning but **don't block** purchase. The customer may be buying for another phone. |
| 11 | Numbers in Arabic | Always show **Western digits** (`5 GB`, `8.50 د.أ`). Format with explicit Latin digits and never with locale-dependent number formatting. Prices are display strings from the API: show them as returned and don't calculate with them. |
| 12 | Screen numbers 05, 07 and 08 don't exist. There are no designs for onboarding, the payment-failure screen, CliQ expiry, or most loading and error states. | Build these from shared components (`ErrorView`, `Skeleton`, `ResultScreen`). |

### 0.1 Feature flags (controlled by the backend)

`GET /app-config` returns:

```json
"features": { "card_payment": false, "saved_cards": false }
```

- A missing `features` object or a missing key counts as **`false`**. A non-boolean value also counts as `false`.
- `appConfigProvider` (in `lib/core/config/`) holds the parsed config: legal URLs, WhatsApp URL and features. **Splash loads it** before routing. If the request fails, the app continues with defaults (all flags `false`), so the MVP (CliQ only) behaviour is the safe fallback.
- The router, checkout and Profile read the flags from this provider. No other code reads the flags directly.

| Flag | When `false` (MVP default) | When `true` |
|---|---|---|
| `card_payment` | Checkout (04) shows **CliQ only**. The `/checkout/card/:orderId` (04c) and `/checkout/processing/:orderId` (04d) routes are **unreachable**: the router's `redirect` sends them to `/store`. The HyperPay SDK is never opened. | The card option appears in 04, but only if `GET /checkout/options` also returns `card` with `available: true`. |
| `saved_cards` | **Hidden:** the Profile "طرق الدفع المحفوظة" (saved payment methods) menu item, the "save card" checkbox in 04 and 04c, and the `/account/payment-methods` routes (11.5, 11.5a, 11.5.1), which redirect to `/account`. | All of these appear. "Save card" also needs `card_payment` to be `true`. |

**Second check:** even with a flag on, each payment method follows `available` and `unavailable_reason` from `GET /checkout/options`. A method with `available: false` is shown disabled with the reason, or hidden for `cliq_jordan_only`. If no method is available, checkout shows an error state with WhatsApp support.

---

## 1. Screens, purpose and navigation

### 1.1 Screen list

| # | Screen | What it does | Route |
|---|---|---|---|
| 00 | Splash | Navy gradient with the emblem, wordmark, tagline, a loader and the version. Loads `app-config` into `appConfigProvider` (links and feature flags), then the stored token and `auth/me`, then routes to the Store. Shows "update required" when `min_app_version` (or `app.update_required` from `/auth/me`) is above the app version. | `/splash` |
| 01 | Store (guest) | Header with logo and a **Login** button, search, device-compat banner, promo carousel, and Countries / Regions / Global tabs with a "Most popular" list. "Show all countries (+190)" leads to 01.1. Floating WhatsApp button. | `/store` (tab 1) |
| 01a | Store (logged in) | Same as 01, but the Login button becomes a **notifications bell** with an unread dot. | `/store` |
| 01.1 | All destinations | Full catalogue with sticky search, 3 tabs, a count line, rows, and a no-results state with links to the other tabs. | `/store/destinations?tab=` |
| 02 | Country packages | Hero (photo, flag, operators, chips), compat banner, Data / Unlimited tabs, duration chips with counts, selectable package cards with a "Best value" badge, regional plans that cover the country, feature icons, sticky "Continue • price" CTA. | `/store/country/:slug` |
| 02a | Compat unknown | The banner asks "Does your phone support eSIM? Check" and links to 09. | same |
| 02b | Not supported | Amber banner. The CTA stays enabled. | same |
| 03 | Region / global packages | Like 02, plus a "Covered countries (34)" button that opens a **country sheet** with search. Duration chips hide on the Unlimited tab. Unlimited cards show the daily high-speed cap. | `/store/region/:slug` |
| 03a / 03b | Not supported / Unknown | Banner variants. | same |
| 04 | Checkout | Order summary ("Change" goes back), device row, WhatsApp number (read-only, from the profile), payment method cards with discount badges, price summary, sticky total and "Pay now". **MVP: CliQ only.** The Card option needs `card_payment` and `available`, and "save card" needs `saved_cards` (§0.1). **Login required.** | `/checkout?package_id=&days=` |
| 04a | Checkout, device not supported | Amber warning row. Purchase is not blocked. | same |
| 04b | Checkout, CliQ | After `POST /orders`, the CliQ card expands: Alias, Amount and Reference, each with a copy button, a 30-minute countdown and a 3-step guide. The CTA changes to "Complete order" and leads to 06. | same (state) |
| 04c | Card payment *(Post-MVP, `card_payment`)* | Amount row and card form (number, MM/YY, CVV, name, and "save card" when `saved_cards` is on). "Pay X" submits through the HyperPay SDK and leads to 04d. | `/checkout/card/:orderId` |
| 04d | Processing *(Post-MVP, `card_payment`)* | Full-screen spinner. Calls `POST /orders/{id}/verify` **once immediately** after the SDK returns, then polls no faster than every 30s until the result is final. Leads to 06a or the failure screen. | `/checkout/processing/:orderId` |
| 06 | Order received (CliQ pending) | Amber clock, "We received your order", order card with "Awaiting confirmation", "Track order" (goes to order details), a WhatsApp link "transferred and no eSIM?", and "Back to store". | `/checkout/pending/:orderId` |
| 06a | Payment success | Green check, order card (method and order no.), an install card with **Quick install** and **Show QR**, and "Back to store". In the MVP it's reached when a CliQ order on 06 is confirmed; Post-MVP it's also reached from 04d. | `/checkout/success/:orderId` |
| 09 | Device check | Auto-detected device card, model search, brand chips, devices grouped by brand, an `*#06#` info card and WhatsApp help. Tapping a model opens a result sheet. | `/device-check` |
| 09.1 | Supported sheet | "Browse packages" (pop or go to Store) or "Check another device". | sheet |
| 09.2 | Not supported sheet | Outlined "Check another device" and a WhatsApp link. | sheet |
| 09.3 | Varies sheet | Numbered tips (`*#06#` EID, open the app on that device) and the same actions. | sheet |
| 10 | Login | +962 phone and password (**no OTP login**), show/hide, "Remember me", "Forgot password?" (10.2), "Create account" (10.1), Terms/Privacy links (10.4). EN language pill in the header. | `/auth/login?from=` |
| 10.1 | Sign up | Name, email, phone (helper: the eSIM arrives on WhatsApp), password (8+ characters), confirm, terms checkbox. The CTA stays disabled until the form is valid, then opens 10.1.1. | `/auth/register` |
| 10.1.1 | OTP method sheet | Phone chip with "Edit", radio cards for **WhatsApp (recommended)** and **SMS**, then "Send code". | sheet |
| 10.1.1b | Rate limited | Amber "too many codes, try in N min" banner. The CTA is disabled. | sheet state |
| 10.1.2 | Verify OTP | **6-digit** boxes with autofill, inline wrong-code error, resend countdown, "send by SMS instead", and "Confirm". Shared by sign-up and forgot password. | `/auth/verify?purpose=register\|reset` |
| 10.2 | Forgot password | Phone field, then "Continue". Opens the OTP method sheet and then 10.1.2 with `purpose=reset`. WhatsApp support pill. | `/auth/forgot` |
| 10.3 | New password | New password with a 4-bar strength meter, confirm with live match feedback, a rules chip, and "Save". On success the API returns a token, so the user is **signed in** directly (no Login step). | `/auth/reset-password` |
| 10.4 / 10.4a | Web view (Terms / Privacy) | Close button, centred title, 3px progress bar. URLs come from `app-config`. | `/legal/:doc` (full-screen dialog) |
| 10.4b | Web view error | `wifi_off`, "Couldn't open the page", "Retry". | state |
| 11 | Profile (حسابي) | Avatar with initials and a verified badge, name and phone, "Edit account". Menu: My orders, Language, Change password, Help; **Notifications** (Post-MVP); **Saved payment methods** only when `saved_cards` is on. Log out, delete account, app version. | `/account` (tab 3) |
| 11.1 | My orders / شرائحي | Order cards: flag, "country • GB • days", price, order no., date, method, and a status chip (paid / awaiting payment / cancelled). Paid orders show "eSIM details" and "Invoice"; pending orders show "Complete payment". Floating WhatsApp button. | `/esims` (tab 2) and `/account/orders` |
| 11.1a | Empty | "No orders yet" with a "Browse plans" CTA that opens the Store tab. | state |
| 11.1.1a | Order details, pending | Amber status, package card, payment card (CliQ ref with copy), "Complete payment" (reopens the CliQ details) and "Cancel order", plus a WhatsApp row with the order number. | `/esims/:id` |
| 11.1.1b | Order details, not installed | Install card: delivered-on-WhatsApp line, **Quick install**, QR (180px) with "Save image", and an "Install steps" row. Payment card with discount and total. "Download invoice". | `/esims/:id` |
| 11.1.1c | Order details, installed | "Active" chip with a pulsing dot, days left (from `expires_at`). The usage bar ("used X of Y", "Z left", last updated) and the **Top up** button are Post-MVP: there is no usage or mobile top-up API. Install card in its installed state with a reinstall warning. | `/esims/:id` |
| 11.1.2 | Top-up sheet | Remaining-data and days chips, an "added to the same eSIM" note, single-select options, and "Continue • price" that goes to checkout. | sheet |
| 11.2 | Edit account | Initials avatar, name and email inputs, read-only verified phone with a WhatsApp helper, sticky "Save changes" that is disabled until the form changes. **Changing the email asks for the current password** in a dialog (the API requires it). | `/account/edit` |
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
├─ /esims                              11.1 / 11.1a     [auth]
│   └─ :id                             11.1.1a/b/c (+ 11.1.2 sheet)
└─ /account                            11 (guest → login prompt)   [auth]
    ├─ orders                          → redirect to /esims
    ├─ edit                            11.2
    ├─ password                        11.4
    ├─ payment-methods                 11.5 / 11.5a (+ 11.5.1 sheet)   [flag: saved_cards]
    └─ help                            11.6
/notifications                         11.7  [auth]   (Post-MVP)
/device-check                          09 (+ 09.1/2/3 sheets)
/checkout?package_id=&days=&esim_id=   04 / 04a / 04b   [auth]
/checkout/card/:orderId                04c              [flag: card_payment]
/checkout/processing/:orderId          04d              [flag: card_payment]
/checkout/pending/:orderId             06
/checkout/success/:orderId             06a
/checkout/failed/:orderId              (no design yet; uses ResultScreen)
/auth/login?from=                      10
/auth/register                         10.1 (+ 10.1.1 sheet)
/auth/verify?purpose=                  10.1.2
/auth/forgot                           10.2
/auth/reset-password                   10.3
/legal/:doc  (terms | privacy)         10.4 / 10.4a / 10.4b
```

- **Auth guard:** a `redirect` reads `sessionProvider`. Routes marked `[auth]` send guests to `/auth/login?from=<location>`, and successful login returns to `from`. The order is Package → Checkout → (Login) → back to Checkout.
- **Feature-flag guard:** the same `redirect` reads `appConfigProvider`. Routes marked `[flag: …]` redirect when their flag is `false`: card routes go to `/store`, payment-methods routes to `/account`. Deep links and notifications can't reach a feature that is turned off.
- **Payment deep link:** `com.jawroam.app.payments://result` (see §0, 9c), registered in the Android intent filter and in the iOS `CFBundleURLSchemes`. Only needed once `card_payment` ships.
- **Session expiry:** a Dio interceptor that receives `401 SESSION_EXPIRED` or `SESSION_EXPIRED_OTHER_DEVICE` clears the token and routes to login with a message.
- **Main flows:**
  - Store → Package → Checkout → **CliQ (MVP):** 04b → 06 → (confirmed) 06a. **Card (Post-MVP, flag):** 04c → 04d → 06a or failure.
  - 06 / 06a → "Track order" → `/esims/:id`; "Back to store" → `/store`.
  - Compat banner, or "Check another device" → `/device-check` → 09.1 "Browse packages" → pop.
  - Login ↔ Register → OTP sheet → Verify → signed in → `from`, or the Store.
  - Forgot → OTP sheet → Verify (reset) → New password → signed in (the reset returns a token).
  - Installed eSIM → Top-up sheet → `/checkout?package_id=…&esim_id=…`.
  - Notification CTA → install link, top-up sheet, checkout, or `/esims/:id`.
  - Pending order or CliQ notification → `/esims/:id` → "Complete payment" → `GET /orders/{id}/cliq`.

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
| `surfaceHigh` | `#E5E8EB` | Disabled button background |
| `border` | `#E2E8F0` | Card and input borders, dividers, gauge track |
| `outlineVariant` | `#C3C6D0` | Placeholders, inactive dots, checkbox border |
| `textBody` | `#43474F` | Long-form body text (legal pages) |
| `textMuted` | `#627D98` | Secondary text, inactive tabs |
| `success` / `successSurface` / `successText` | `#10B981` / `#ECFDF5` / `#065F46` | Active, supported, paid |
| `warning` / `warningSurface` / `warningText` | `#F59E0B` / `#FFFBEB` / `#92400E` (or `#604100`) | Pending, not installed, unsupported |
| `expired` / `expiredSurface` | `#64748B` / `#F1F5F9` | Expired, cancelled |
| `error` / `errorContainer` | `#BA1A1A` / `#FFDAD6` | Errors, logout, delete, badge |
| `whatsapp` | `#25D366` | WhatsApp button and support |
| Gradients | navy `#0B325E → #0A2540`; usage `#0B325E → #00A6B4`; splash radial `#0E3D70 → #0B325E → #06182C` | |

Map them onto `ColorScheme.light(primary: #0B325E, secondary: #006972, tertiary: #E5A93C, error: #BA1A1A, surface: #FFFFFF, …)`.

### 2.2 Typography (`app_text_styles.dart`)

Font families: **IBM Plex Sans Arabic** (Arabic) and **IBM Plex Sans** (Latin). Bundle weights 400, 500, 600 and 700 under `assets/fonts/`, and set `fontFamily` to the Arabic family with the Latin one as `fontFamilyFallback`.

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
| `PhoneField` | 10, 10.1, 10.2, 04, 11.2 | Jordan flag and `+962` prefix block, divider, 9-digit LTR input with the hint `7X XXX XXXX`. `readOnly` variant with a "موثّق" (verified) chip. Normalizes the number to E.164. |
| `PasswordField` + `PasswordStrengthMeter` + `MatchHint` + `RuleChip` | 10.1, 10.3, 11.4 | 4 bars (weak red / medium amber / strong teal). Rule: at least 8 characters including a number. |
| `OtpInput` | 10.1.2 | 6 boxes, 48×56, radius 12, autofill (`AutofillHints.oneTimeCode`), auto-advance, backspace goes back, paste support, error state. Always LTR. |
| `ResendTimer` | 10.1.2 | Countdown from the server's `resend_cooldown`. When it ends: "resend", plus "send by SMS instead". |
| `AppBottomSheet` | 03, 09.x, 10.1.1, 11.1.2, 11.3, 11.5.1 | Top radius 24, 40×4 handle, title and close button, navy 50% scrim, L3 shadow. Helper `showAppSheet()`. |
| `SelectableOptionCard` | 10.1.1, 11.3, 04 payment methods, 11.1.2 | Radio-style card. Selected: 2px `accent` border on `#F0FDFA`. Optional leading icon, badge ("مُستحسن", "الأسرع", "-5%"), and expandable body (CliQ details). |
| `UnderlineTabs` | 01, 01.1, 02, 03, 11.7 | 44px, 2px underline in `secondary`. |
| `DurationChips` | 02, 03 | Pills with counts ("7 أيام (2)"). Active is navy filled. |
| `SearchField` | 01, 01.1, 09, 11.6, covered-countries sheet | 44–56px, `search` icon, clear button, debounced `onChanged`. |
| `DestinationRow` | 01, 01.1, 02 (regional), 09 | 64px, radius 12. Flag or icon circle, name and subtitle, "من X د.أ", chevron. Optional "الأكثر طلباً" (most popular) badge. |
| `FlagAvatar` | many | Circular flag from an image URL or emoji, sizes 24, 28, 32 and 36, plus an overlapping stack ("+29"). |
| `PackageCard` | 02, 03, (11.1.2 compact) | GB (metric, LTR) or "غير محدودة ∞", validity, optional daily cap or speed, price. Selected state, **`BestValueBadge`** (gold pill at −10px top). |
| `CompatBanner` | 01, 02*, 03* | 3 variants: supported (green `check_circle`), unknown (cyan `smartphone`, "افحص" (check)), unsupported (amber `warning`). Tapping opens `/device-check`. |
| `DeviceCompatRow` | 04, 04a | Compact supported or warning row inside checkout. |
| `HeroStrip` | 02, 03 | 140px image with navy gradient overlay, flag or icon, names, operators, glass chips. |
| `GlassChip`, `InfoChip` | 02, 03, 11.1.x | Small pill chips ("4G/5G", "15 يوم"). |
| `PromoCarousel` | 01 | 88% wide slides, 96px high, 3 visual variants, dots, auto-advance every 5s and pause on touch. |
| `StatusBadge` | 11.1, 11.1.x, 06 | `active` (with pulsing dot), `notInstalled`, `pending`, `paid`, `cancelled`, `expired`. Built on semantic colours. |
| `OrderCard` | 11.1 | Header (flag, title line, price), meta (order no., date, method icon), status badge, action row. |
| `UsageBar` / `UsageGauge` | 11.1.1c, (11.7) | Linear 8px gradient bar ("used X of Y", "Z left"). The design doc's circular 120px gauge is available as an option. |
| `CopyRow` | 04b, 11.1.1a | Label and value (LTR) with a "نسخ" (copy) button. Copies to the clipboard and shows a toast. |
| `CountdownPill` | 04b | `schedule` icon with mm:ss, amber. |
| `InstallCard` | 06a, 11.1.1b/c | Quick install (`bolt`), divider, `QrView` (`qr_flutter`) with "save image", install-steps row, installed or reinstall note. |
| `ResultScreen` | 04d, 06, 06a, failure | Hero circle (amber, green or red with glow), title, subtitle, slot for an order card, actions. |
| `EmptyState` | 01.1, 11.1a, 11.5a, 11.7, 09 | 96px tinted circle with an icon, title, subtitle, optional CTA or links. |
| `ErrorView` + `Skeleton` | all data screens | Retry with `wifi_off`, shimmer placeholders for rows and cards. |
| `WhatsAppFab` / `WhatsAppSupportCard` | 01, 01.1, 02, 03, 11.1, 10.2, 10.3, 06, 11.1.1, 11.6 | URL from `app-config.support.whatsapp_url`, optionally with a prefilled message (order no.). Hidden when the URL is missing. |
| `MenuList` / `MenuTile` | 11 | 52px rows, `secondary` icon, trailing value or badge, chevron, dividers. |
| `AppToast` | copy actions, saves | Navy pill snackbar. |
| `ConfirmDialog` | cancel order, delete card, delete account, logout | |
| `PriceText` | everywhere | Formats "6.50 د.أ" / "6.50 JOD" with Western digits and LTR. |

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
│   │                  app_config_provider.dart (loaded at Splash; defaults when it fails)
│   ├── network/       dio_provider.dart, api_response.dart (status/message/data),
│   │                  api_exception.dart (error_code, errors map, HTTP),
│   │                  interceptors/ (auth_token, client_headers, session_expiry, logging)
│   ├── storage/       secure_storage.dart (token), prefs (language, onboarding)
│   ├── session/       session_provider.dart (token + current user, login/logout)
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
    │   ├── data/          home_repository.dart, destinations_repository.dart
    │   ├── domain/        home_data.dart, destination.dart
    │   └── presentation/  store_page.dart, all_destinations_page.dart, controllers, widgets/
    ├── packages/          # 02, 03 + covered-countries sheet
    │   ├── data/ domain/ presentation/ (destination_packages_page.dart, widgets/)
    ├── device_check/      # 09, 09.1–09.3, compat state used by CompatBanner
    ├── auth/              # 10, 10.1, 10.1.1, 10.1.2, 10.2, 10.3
    │   ├── data/          auth_repository.dart
    │   ├── domain/        auth_user.dart, otp.dart (channel, purpose, send result), registration.dart
    │   └── presentation/  login_page, register_page, otp_method_sheet, verify_otp_page,
    │                      forgot_password_page, reset_password_page, controllers
    ├── legal/             # 10.4, 10.4a, 10.4b (webview_flutter)
    ├── checkout/          # 04, 04a, 04b, 04c, 04d, 06, 06a, failure
    │   ├── data/          checkout_repository.dart, hyperpay_gateway.dart
    │   ├── domain/        checkout_options.dart, order.dart, cliq_details.dart, payment_verification.dart
    │   └── presentation/  checkout_page, card_payment_page, processing_page,
    │                      payment_pending_page, payment_success_page, checkout_errors.dart
    ├── esims/             # 11.1, 11.1a, 11.1.1a/b/c, 11.1.2
    │   ├── data/ domain/ (esim.dart, esim_details.dart, topup_option.dart)
    │   └── presentation/  esims_page, esim_details_page, topup_sheet, widgets/ (install_card…)
    ├── account/           # 11, 11.2, 11.3, 11.4, delete account
    ├── payment_methods/   # 11.5, 11.5a, 11.5.1
    ├── help/              # 11.6
    └── notifications/     # 11.7 + unread count for the 01a bell / 11 badge
```

Conventions:
- Each feature has `data` (repositories that call Dio and return domain models), `domain` (plain immutable models with tolerant `fromJson`) and `presentation` (pages, Riverpod `Notifier` or `AsyncNotifier` controllers, and feature-only widgets).
- Repositories are exposed as `Provider`s so tests can override them.
- No hard-coded strings: every label goes into both ARB files.
- The old app at `../jawroam-app-old` already has working `ClientHeadersInterceptor`, `checkout_repository`, `hyperpay_gateway`, auth and OTP models and session-expiry handling. **Port these pieces instead of rewriting them.**

**Packages to add:** `webview_flutter`, `url_launcher`, `device_info_plus`, `package_info_plus`, `qr_flutter`, `cached_network_image`, `flutter_svg`, `material_symbols_icons`, `intl`, `shared_preferences`, `share_plus` or `image_gallery_saver` (save QR), and `shimmer` (optional). Post-MVP (Phase 7): a HyperPay mSDK plugin.

---

## 5. API endpoints per screen (`{BASE_URL}/api/v1/mobile`)

Checked against the backend code (`~/esim`, branch `mobile-api`, commit `9dc1d90`). The full reference, with request rules, response shapes and error codes, is in **[API.md](API.md)**; this section only maps screens to endpoints.

> ⚠️ The mobile API isn't merged into the backend's `main`. The orders, checkout and packages endpoints are in a local commit that **hasn't been pushed**. It must be pushed and deployed before integration.

**Common rules:**
- **Headers:** `X-Platform` and `X-App-Version` are **required on every request** (422 without them). `Accept-Language` (ar or en) and the optional `X-Device-Model`, `X-Device-Manufacturer` and `X-Device-Locale` are sent too, plus `Authorization: Bearer <token>` where needed.
- **Two envelopes:** `{status, message, data}` for most endpoints, and **`{data, meta}` with no `status`** for `/home`, `/destinations`, `/destinations/{slug}/packages` and `/tutorial`.
- **Errors:** `{status:false, message, error_code?, data?, errors?}`. Branch on `error_code`.
- **401:** `UNAUTHENTICATED`, `SESSION_EXPIRED` or `SESSION_EXPIRED_OTHER_DEVICE` → clear the token and go to Login.
- **429:** may carry `error_code` (`too_many_requests`, `too_many_attempts`, `otp_cooldown`, `otp_blocked`, `cliq_daily_limit`) or none (plain throttles). Don't auto-retry `cliq_daily_limit`.

**Legend:**
- ✅ Exists in the backend code, checked.
- 🔶 Exists, but outside `/mobile` (the website API); usable with the same token or publicly.
- 🆕 Doesn't exist. Must be agreed with the backend.

| Screen | Endpoint | Status | Notes (verified fields) |
|---|---|---|---|
| 00 Splash | `GET /app-config` | ✅ | `support.{whatsapp_number, whatsapp_url, hours}`, `legal.{privacy_url, terms_url}`, `min_app_version.{ios, android}`. Parsed into `appConfigProvider`. |
| 00 Splash | `GET /app-config` → **`features.card_payment`** (bool) | 🆕 | Feature flag (§0.1). Missing means `false`. **Needed for the MVP release.** (Server side, card is already off while `MOBILE_HYPERPAY_SHOPPER_RESULT_URL` is empty.) |
| 00 Splash | `GET /app-config` → **`features.saved_cards`** (bool) | 🆕 | Feature flag (§0.1). Missing means `false`. |
| 00 Splash | `GET /auth/me` | ✅ | When a token exists. Returns `user` (+ `full_name`, `phone_country`, `initials`), `settings`, `esims.{total_count, current}`, `support`, `legal`, and `app.{version, min_version, update_required, licensing_text, store URLs}`. Use **`app.update_required`** for the update screen. |
| 01 / 01a Store | `GET /home?currency=` | ✅ | Optional token, which decides whether `payment_promo` (CliQ card) shows. `hero_banners` are **images** (`{id, title, image_url, link{type, value}}`). Also `popular_destinations`, `regional_packages`, `inspire_trips`, `why_us` and `quick_actions.tutorial`. |
| 01 Store tabs, 01.1 | `GET /destinations?type=country\|regional\|global&search=&currency=` | ✅ | **`regional`**, not `region`. Returns `total`, `popular` (empty while searching) and `destinations`. Use `total` for the "+190" count. |
| 01 compat banner, 04 device row | `GET /api/v1/devices/check?model=` | 🔶 | Public, outside `/mobile`. Matches **by model name**, not by the OS model code, so it isn't reliable for auto-detection. MVP shows "unknown"; a model-code lookup is 🆕. |
| 02 / 03 Packages | `GET /destinations/{slug}/packages?currency=` | ✅ | **No `type`, `duration` or `duration_filters`**: every package is returned, and the client builds the Data / Unlimited tabs (`is_unlimited`) and the duration chips (`duration_days`). Unlimited packages carry `period_prices` (3/7/14/30). `destination` has `banner_url`, `flag` and `covered_countries` (regions). `regions` lists the regions covering a country. Package `badge` is always `null`. |
| 03 Covered-countries sheet | Same response: `destination.covered_countries[]` | ✅ | `code, name_ar, name_en, slug` only, with no operators or network. |
| 09 Device check | `GET /api/v1/devices?search=&brand=&esim=`, `GET /api/v1/devices/brands`, `GET /api/v1/devices/{id}` | 🔶 | Public, outside `/mobile`. `esim_supported` and `regional_variations` give the supported / not supported / varies states, with notes. No minimum OS per brand. MVP uses a web view; a native screen is possible Post-MVP. |
| 10 Login | `POST /auth/login` `{phone, country_code?, password, device_name?}` | ✅ | Returns `{token, user}`. **403 `phone_not_verified`** with `data.{phone, whatsapp_available}` opens the OTP sheet. 401 `invalid_credentials`. 429 `too_many_attempts` (5 failures → 15 min). |
| 10.1 Sign up | `POST /auth/register` `{name, email, phone, country_code?, password, password_confirmation, terms_accepted, privacy_accepted}` | ✅ | **Both** `terms_accepted` and `privacy_accepted` are required: send both from the one checkbox. Returns 201 `{next, phone, whatsapp_available, user}`, and **no token** until the phone is verified. Errors: `phone_taken`, `email_taken`. Limited to 5 per hour per IP. |
| 10.1.1 OTP sheet | `POST /auth/verify-phone/send` `{phone, country_code?, channel: sms\|whatsapp}` | ✅ | Sign-up verification only. Returns `{phone, channel, expires_in: 300, resend_cooldown: 60, sends_remaining}`. Errors: `otp_cooldown` (`retry_after`) and `otp_blocked` (`blocked_until`, 1 hour) for the 10.1.1b state, plus `already_verified` and `phone_not_registered`. |
| 10.1.2 Verify (register) | `POST /auth/verify-phone` `{phone, country_code?, code (6 digits), device_name?}` | ✅ | Returns `{token, user}`, which signs the user in. Errors: `otp_invalid` (`attempts_remaining`), `otp_expired`, `otp_max_attempts`, `otp_not_found`. |
| 10.2 Forgot | `POST /auth/forgot-password` `{phone, country_code?, channel}` | ✅ | Always 200 `{phone, expires_in, resend_cooldown}`, with **no `channel`**. Also used for resend. |
| 10.1.2 Verify (reset) | `POST /auth/forgot-password/verify` `{phone, country_code?, code}` | ✅ | Returns `{reset_token, expires_in: 900}`. |
| 10.3 New password | `POST /auth/reset-password` `{phone, country_code?, reset_token, password, password_confirmation, device_name?}` | ✅ | The field is **`reset_token`**. Returns `{token, user}`: **signed in**, so skip Login. Error: `invalid_reset_token`. |
| 10.4 / 10.4a | URLs from `/app-config` `legal.*` | ✅ | The backend falls back to `{frontend_url}/{lang}/privacy\|terms` itself. |
| 04 Checkout | `GET /auth/me` (phone and email, read-only) | ✅ | |
| 04 Checkout | `GET /checkout/options?package_id=&days=` | ✅ | `methods[]`: `method, base_price, package_discount, payment_discount, discount_percent, final_price, currency, available, unavailable_reason`. `days` is required for unlimited packages. **Daily packages (`data_type` 3) → 409 `package_not_supported`.** |
| 04 Pay now / 04b | `POST /orders` `{package_id, days?, payment_method}` | ✅ | **MVP sends only `cliq`**, which returns `cliq.{payment_ref, alias, amount, currency}`. The CliQ block has **no expiry**. Card (Post-MVP) returns `card.{payment_id, checkout_id, brands, mode, expires_at, shopper_result_url}`. Disable the button while in flight. |
| 04 promo code | n/a | 🆕 | Hidden. |
| 04 Apple / Google Pay | n/a | 🆕 | Hidden. |
| 04 top-up checkout | `POST /api/v1/customer/orders/{order}/topup/checkout` | 🔶 / 🆕 | Exists on the website: **card (HyperPay web) only**, not suitable for the native SDK or CliQ. A mobile top-up endpoint is 🆕. |
| 04c Card *(Post-MVP)* | HyperPay SDK (custom UI) with `checkout_id` | ✅ | Pass `shopper_result_url` (`com.jawroam.app.payments://result`, set by `MOBILE_HYPERPAY_SHOPPER_RESULT_URL` on the server) to the SDK as returned. |
| 04d Processing *(Post-MVP)* | `POST /orders/{id}/verify` | ✅ | Call **once immediately** after the SDK returns, then poll every 30s. `payment_status == paid` means success. `payment.status` of `failed`, `cancelled` or `expired` means failure; `review` means support. Errors: `order_not_found`, `not_card_order`, `payment_not_found`. |
| 06 Pending (CliQ) | `GET /orders/{id}/cliq` | ✅ | Reopens the details. Errors: `order_not_found`, `not_cliq_order`, `cliq_not_pending`, `cliq_unavailable`. While 06 is open, poll `GET /esims/{id}` and move to 06a when `awaiting_payment` becomes `false` and the status moves on. |
| 06 / 06a | `GET /esims/{id}` | ✅ | Order card and install block. **No payment method or card last4**, so the "Visa •••• 4417" row is hidden. |
| 11.1 Orders / شرائحي | `GET /esims?page=&per_page=20` | ✅ | `items[]`: `id, country_code, package_name` (a combined string), `order_number, purchased_at, status` (`pending\|processing\|completed\|active\|expired\|failed`), `status_label, is_active, awaiting_payment, expires_at, amount_paid, amount_formatted, currency`. Plus `pagination.has_more`. **No payment method.** |
| 11.1.1a/b/c Details | `GET /esims/{id}` | ✅ | The list fields plus `data_volume`, `activated_at` and `install.{available, ios_install_url, android_install_url, qr_image_url}` (filled only while active). **No usage and no price breakdown.** |
| 11.1.1a Complete payment | `GET /orders/{id}/cliq` | ✅ | |
| 11.1.1a Cancel order | n/a | 🆕 | Admin only today. |
| 11.1.1 Invoice | n/a | 🆕 | |
| 11.1.1c Usage | n/a | 🆕 | Not in any customer endpoint. MVP shows days left from `expires_at` only. |
| 11.1.1b Install steps | `GET /tutorial` | ✅ | Picks the guide from the device headers. Returns `tutorial` (YouTube video, markdown description) and `alternatives`. |
| 11.1.2 Top-up sheet | `GET /api/v1/customer/orders/{order}/topup/packages` | 🔶 | Website endpoint; the purchase side is card-web only (see 04 top-up). |
| 11 Profile | `GET /auth/me` | ✅ | `user.initials`, `user.phone_verified` and `app.version` cover the header and footer. |
| 11 Log out | `POST /auth/logout` | ✅ | Signs out this device only. |
| 11 Delete account | `POST /auth/delete-account` `{current_password}` | ✅ | Errors: `wrong_password`, `too_many_attempts`. |
| 11.2 Edit | `PUT /profile` `{name?, email?, current_password?}` | ✅ | **`current_password` is required when the email changes**, which the design doesn't have. Returns `{user}`. Errors: `wrong_password`, `email_taken`, `too_many_attempts`. |
| 11.3 Language | `PATCH /settings` `{language?, currency?}` | ✅ | Returns the settings block in the new language. `GET /settings` (public) lists the options. |
| 11.4 Change password | `PUT /profile/password` `{current_password, password, password_confirmation}` | ✅ | **No new token**: the current token stays valid and every other session is signed out. Errors: `wrong_password`, `password_unchanged`, `too_many_attempts`. |
| 11.5 Payment methods *(Post-MVP, `saved_cards`)* | n/a | 🆕 | |
| 11.6 Help | `GET /app-config` (WhatsApp, hours) and `GET /tutorial` (guides) | ✅ | FAQ content is 🆕, so it's static ARB text for now. |
| 11.7 Notifications | n/a | 🆕 | No notifications API. Push notifications (FCM) are a separate later task. |

Design-vs-API mismatches (43 items, each with a suggested handling) are listed in **[API.md §8](API.md#8-design-vs-api-mismatches)**.

---

## 6. Build order: MVP (Phases 0–5, CliQ only)

Each step ends with the screen working in **ar (RTL) and en (LTR)**, with loading, error and empty states, and with every string in both ARB files. The MVP uses only ✅ and ⚠️ endpoints from §5, plus the two 🆕 feature flags on `/app-config`. If the backend hasn't added the flags yet, the app reads them as `false`, which gives the same MVP behaviour.

**Phase 0: Foundation** (no screens)
1. Add the MVP packages and bundle the IBM Plex Sans Arabic and IBM Plex Sans fonts.
2. Theme: `app_colors`, `app_text_styles`, `app_tokens`, `app_shadows`, `app_theme` from §2.
3. Network: `AppConfig` (`--dart-define=API_BASE_URL`), `dioProvider`, client-headers, auth-token and session-expiry interceptors, `ApiException` mapping. Port these from the old app.
4. `secure_storage` token store, `sessionProvider`, `localeProvider` (persisted, ar default).
5. `appConfigProvider` with tolerant parsing of `features.card_payment` and `features.saved_cards` (default `false`), plus unit tests for missing and invalid values.
6. `go_router` with the shell and 3 placeholder tabs, the auth redirect, and the feature-flag redirect (§0.1).
7. Core widgets: `AppButton`, `AppTopBar`, `AppBottomTabBar`, `AppTextField`, `AppBottomSheet`, `EmptyState`, `ErrorView`, `Skeleton`, `AppToast`, `PriceText`, `StatusBadge`, `WhatsAppFab`.

**Phase 1: Browse (guest)**

8. **00 Splash**: loads `GET /app-config` into `appConfigProvider` (falls back to defaults if it fails), then the token check and `/auth/me`.
9. **01 Store** (guest) with `SearchField`, `PromoCarousel`, `UnderlineTabs`, `DestinationRow`, `CompatBanner` and `GET /home`. Without `/devices/check` (🆕), the banner uses the "unknown" variant.
10. **01.1 All destinations**, using `GET /destinations` with search and the empty state.
11. **02 Country packages** with `HeroStrip`, `DurationChips`, `PackageCard`, `BestValueBadge`, `StickyCtaBar` and the 02a/02b banners.
12. **03 Region packages** plus the covered-countries sheet and the 03a/03b banners.
13. **09 Device check** entry point: opens the website's `/{lang}/devices` page in a web view. The native catalogue and the 09.1–09.3 sheets need `/devices` (🆕) and are Post-MVP.

**Phase 2: Auth** (phone + password; OTP only for sign-up verification and forgot password)

14. **10 Login** with `PhoneField` and `PasswordField`. If the phone isn't verified, resume sign-up verification (10.1.1).
15. **10.1 Sign up** with field-level 422 errors.
16. **10.1.1 OTP method sheet** and the **10.1.1b** rate-limited state.
17. **10.1.2 Verify OTP** with `OtpInput` and `ResendTimer`, for the `register` and `reset` purposes.
18. **10.2 Forgot password** → **10.3 New password** with `PasswordStrengthMeter`.
19. **10.4 / 10.4a / 10.4b** legal web views.
20. **01a** logged-in header: no Login button. The bell stays hidden until Notifications ships (Post-MVP).

**Phase 3: Purchase (CliQ only)**

21. **04 Checkout**: `GET /checkout/options`, payment methods with `SelectableOptionCard`, price summary, `DeviceCompatRow` (04a). Card and "save card" render only when their flags and `available` allow (§0.1); in the MVP, only CliQ shows. Handle the "no method available" error state.
22. **04b CliQ**: `POST /orders` (`payment_method: cliq`) with `CopyRow` and `CountdownPill`, including the `cliq_daily_limit`, `cliq_jordan_only` and lost-response recovery from the API contract.
23. **06 Pending**: polls `GET /esims/{id}` and leads to **06a Success** (install card) once the order is confirmed.

**Phase 4: My eSIMs**

24. **11.1 Orders list** (tab شرائحي) and the **11.1a** empty state, using `GET /esims` with pagination.
25. **11.1.1a Pending details**: "Complete payment" reopens the CliQ details through `GET /orders/{id}/cliq`. Cancel order is hidden (🆕).
26. **11.1.1b Not installed**: `InstallCard` (quick install, QR, save image, steps). Download invoice is hidden (🆕).
27. **11.1.1c Installed**: status chip, days left from `expires_at`, install card in its installed state. `UsageBar` and Top up are hidden (🆕).

**Phase 5: Account**

28. **11 Profile**: `MenuList`, logout, delete account. Notifications is hidden (Post-MVP). Payment methods appear only when `saved_cards` is `true`, so they're hidden in the MVP.
29. **11.3 Language sheet**: switches the locale immediately and calls `PATCH /settings`.
30. **11.2 Edit account**.
31. **11.4 Change password**.
32. **11.6 Help**: WhatsApp card, FAQ search and accordion from static ARB content, guide tiles.

**MVP release checklist**

33. Golden or screenshot tests in both directions, widget tests for `OtpInput`, `PhoneField`, the checkout state machine (CliQ) and the flag redirects, and repository tests with a mocked Dio.
34. Accessibility pass (48px targets, semantics labels, text scale), app icons and splash assets from Stitch.
35. Check with both flags `false` and with `/app-config` unreachable: no card UI, no payment-methods menu, and direct navigation to `/checkout/card/…` or `/account/payment-methods` redirects away.

---

## 7. Post-MVP

Everything here is built after the MVP release. The flagged features (Phases 7 and 8) can be shipped in an app update while the flags stay `false`, and then **switched on from the backend without another release**.

**Phase 6: Needs new backend endpoints (everything marked 🆕 in §5)**

36. **11.7 Notifications** inbox, plus the bell and unread dot on 01a and the menu badge on 11.
37. **09 Device check, native**: `/devices` catalogue, the 09.1–09.3 sheets, and `/devices/check` for the compat banners.
38. **11.1.2 Top-up sheet** and checkout with `esim_id`.
39. Cancel order (11.1.1a), invoice download, the usage bar (11.1.1c), and the payment method and price breakdown on 06a, 11.1 and 11.1.1. The full list of backend gaps is in [API.md §7](API.md#7-not-in-the-api-needed-by-the-designs).
40. Promo code and Apple Pay / Google Pay in **04**.
41. FAQ from `/faqs`, `min_app_version` / update-required screen, push notifications (FCM).

**Phase 7: Card payment** (behind `features.card_payment`)

42. Add the HyperPay mSDK plugin. Register `com.jawroam.app.payments://result` on Android and iOS (§0, 9c). Test `integrity=true` in test mode (open item in the API contract).
43. Card option in **04** (flag + `available`) → `POST /orders` (`payment_method: card`) → **04c Card payment** (HyperPay custom UI).
44. **04d Processing**: verify once immediately after the SDK returns, then poll every 30s. Leads to **06a** or the failure screen (`ResultScreen`); `review` leads to support.
45. Test with the flag `false` → `true` → `false` against a test backend.

**Phase 8: Saved cards** (behind `features.saved_cards`, needs `card_payment`)

46. **11.5 / 11.5a / 11.5.1** payment methods, using the 🆕 `/payment-methods` endpoints.
47. Profile menu item and the "save card" checkbox in 04 and 04c, all shown only when the flag is on.
