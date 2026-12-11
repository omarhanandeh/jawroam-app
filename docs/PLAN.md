# Jawroam Flutter App: Build Plan

Source: the Stitch project **"Jawroam eSIM Design System"** (46 visible, numbered screens, read in order 00 → 11.7). Hidden or draft frames were ignored. API paths come from `jawroam-app-old/mobile-orders-api.md` and from the endpoints the old app already calls.

Already set up in this project: ar/en ARB localization with RTL (Arabic is the default and the template ARB), `dio`, `flutter_riverpod`, `go_router` and `flutter_secure_storage`.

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
| 9 | Checkout shows **Apple Pay**, a **promo code**, **"save card"** and a **custom card form**. The API offers only `card` (HyperPay native SDK) and `cliq`, with no promo code and no saved cards. | Phase 1 ships card plus CliQ. Build the card form (04c) with HyperPay's custom-UI SDK. Hide Apple Pay, promo code, save card and 11.5 until the backend supports them (see §5, endpoints marked 🆕). |
| 10 | Checkout with device "not supported" (02b, 03a, 04a) only shows a warning. | Show the warning but **don't block** purchase. The customer may be buying for another phone. |
| 11 | Numbers in Arabic | Always show **Western digits** (`5 GB`, `8.50 د.أ`). Format with explicit Latin digits and never with locale-dependent number formatting. Prices are display strings from the API: show them as returned and don't calculate with them. |
| 12 | Screen numbers 05, 07 and 08 don't exist. There are no designs for onboarding, the payment-failure screen, CliQ expiry, or most loading and error states. | Build these from shared components (`ErrorView`, `Skeleton`, `ResultScreen`). |

---

## 1. Screens, purpose and navigation

### 1.1 Screen list

| # | Screen | What it does | Route |
|---|---|---|---|
| 00 | Splash | Navy gradient with the emblem, wordmark, tagline, a loader and the version. Loads `app-config`, the stored token and `auth/me`, then routes to the Store. Shows "update required" if the server says so. | `/splash` |
| 01 | Store (guest) | Header with logo and a **Login** button, search, device-compat banner, promo carousel, and Countries / Regions / Global tabs with a "Most popular" list. "Show all countries (+190)" leads to 01.1. Floating WhatsApp button. | `/store` (tab 1) |
| 01a | Store (logged in) | Same as 01, but the Login button becomes a **notifications bell** with an unread dot. | `/store` |
| 01.1 | All destinations | Full catalogue with sticky search, 3 tabs, a count line, rows, and a no-results state with links to the other tabs. | `/store/destinations?tab=` |
| 02 | Country packages | Hero (photo, flag, operators, chips), compat banner, Data / Unlimited tabs, duration chips with counts, selectable package cards with a "Best value" badge, regional plans that cover the country, feature icons, sticky "Continue • price" CTA. | `/store/country/:slug` |
| 02a | Compat unknown | The banner asks "Does your phone support eSIM? Check" and links to 09. | same |
| 02b | Not supported | Amber banner. The CTA stays enabled. | same |
| 03 | Region / global packages | Like 02, plus a "Covered countries (34)" button that opens a **country sheet** with search. Duration chips hide on the Unlimited tab. Unlimited cards show the daily high-speed cap. | `/store/region/:slug` |
| 03a / 03b | Not supported / Unknown | Banner variants. | same |
| 04 | Checkout | Order summary ("Change" goes back), device row, WhatsApp number (read-only, from the profile), payment method cards (Card / CliQ, each with its discount badge), price summary, sticky total and "Pay now". **Login required.** | `/checkout?package_id=&days=` |
| 04a | Checkout, device not supported | Amber warning row. Purchase is not blocked. | same |
| 04b | Checkout, CliQ | After `POST /orders`, the CliQ card expands: Alias, Amount and Reference, each with a copy button, a 30-minute countdown and a 3-step guide. The CTA changes to "Complete order" and leads to 06. | same (state) |
| 04c | Card payment | Amount row and card form (number, MM/YY, CVV, name). "Pay X" submits through the HyperPay SDK and leads to 04d. | `/checkout/card/:orderId` |
| 04d | Processing | Full-screen spinner while `POST /orders/{id}/verify` runs, polling no faster than every 30s. Leads to 06a or the failure screen. | `/checkout/processing/:orderId` |
| 06 | Order received (CliQ pending) | Amber clock, "We received your order", order card with "Awaiting confirmation", "Track order" (goes to order details), a WhatsApp link "transferred and no eSIM?", and "Back to store". | `/checkout/pending/:orderId` |
| 06a | Payment success | Green check, order card (method and order no.), an install card with **Quick install** and **Show QR**, and "Back to store". | `/checkout/success/:orderId` |
| 09 | Device check | Auto-detected device card, model search, brand chips, devices grouped by brand, an `*#06#` info card and WhatsApp help. Tapping a model opens a result sheet. | `/device-check` |
| 09.1 | Supported sheet | "Browse packages" (pop or go to Store) or "Check another device". | sheet |
| 09.2 | Not supported sheet | Outlined "Check another device" and a WhatsApp link. | sheet |
| 09.3 | Varies sheet | Numbered tips (`*#06#` EID, open the app on that device) and the same actions. | sheet |
| 10 | Login | +962 phone and password, show/hide, "Remember me", "Forgot password?" (10.2), "Create account" (10.1), Terms/Privacy links (10.4). EN language pill in the header. | `/auth/login?from=` |
| 10.1 | Sign up | Name, email, phone (helper: the eSIM arrives on WhatsApp), password (8+ characters), confirm, terms checkbox. The CTA stays disabled until the form is valid, then opens 10.1.1. | `/auth/register` |
| 10.1.1 | OTP method sheet | Phone chip with "Edit", radio cards for **WhatsApp (recommended)** and **SMS**, then "Send code". | sheet |
| 10.1.1b | Rate limited | Amber "too many codes, try in N min" banner. The CTA is disabled. | sheet state |
| 10.1.2 | Verify OTP | **6-digit** boxes with autofill, inline wrong-code error, resend countdown, "send by SMS instead", and "Confirm". Shared by sign-up and forgot password. | `/auth/verify?purpose=register\|reset` |
| 10.2 | Forgot password | Phone field, then "Continue". Opens the OTP method sheet and then 10.1.2 with `purpose=reset`. WhatsApp support pill. | `/auth/forgot` |
| 10.3 | New password | New password with a 4-bar strength meter, confirm with live match feedback, a rules chip, and "Save". On success, leads to Login or signs in automatically. | `/auth/reset-password` |
| 10.4 / 10.4a | Web view (Terms / Privacy) | Close button, centred title, 3px progress bar. URLs come from `app-config`. | `/legal/:doc` (full-screen dialog) |
| 10.4b | Web view error | `wifi_off`, "Couldn't open the page", "Retry". | state |
| 11 | Profile (حسابي) | Avatar with initials and a verified badge, name and phone, "Edit account". Menu: My orders, Language, Change password, Notifications (badge), Saved payment methods, Help. Log out, delete account, app version. | `/account` (tab 3) |
| 11.1 | My orders / شرائحي | Order cards: flag, "country • GB • days", price, order no., date, method, and a status chip (paid / awaiting payment / cancelled). Paid orders show "eSIM details" and "Invoice"; pending orders show "Complete payment". Floating WhatsApp button. | `/esims` (tab 2) and `/account/orders` |
| 11.1a | Empty | "No orders yet" with a "Browse plans" CTA that opens the Store tab. | state |
| 11.1.1a | Order details, pending | Amber status, package card, payment card (CliQ ref with copy), "Complete payment" (reopens the CliQ details) and "Cancel order", plus a WhatsApp row with the order number. | `/esims/:id` |
| 11.1.1b | Order details, not installed | Install card: delivered-on-WhatsApp line, **Quick install**, QR (180px) with "Save image", and an "Install steps" row. Payment card with discount and total. "Download invoice". | `/esims/:id` |
| 11.1.1c | Order details, installed | "Active" chip with a pulsing dot, a usage bar ("used X of Y", "Z left"), days left, last updated, and a **Top up** button. Install card in its installed state with a reinstall warning. | `/esims/:id` |
| 11.1.2 | Top-up sheet | Remaining-data and days chips, an "added to the same eSIM" note, single-select options, and "Continue • price" that goes to checkout. | sheet |
| 11.2 | Edit account | Initials avatar, name and email inputs, read-only verified phone with a WhatsApp helper, sticky "Save changes" that is disabled until the form changes. | `/account/edit` |
| 11.3 | Language sheet | العربية / English rows. Switches the app language immediately and saves it with `PATCH /settings`. | sheet |
| 11.4 | Change password | Current, new (strength meter) and confirm fields, a "Forgot password?" link, and a success dialog with "Back to account". | `/account/password` |
| 11.5 | Payment methods | Gateway notice, saved cards (brand, last4, expiry, default chip) each with a `more_vert` menu, "Add card", and an info card. | `/account/payment-methods` |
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
    ├─ payment-methods                 11.5 / 11.5a (+ 11.5.1 sheet)
    └─ help                            11.6
/notifications                         11.7  [auth]
/device-check                          09 (+ 09.1/2/3 sheets)
/checkout?package_id=&days=&esim_id=   04 / 04a / 04b   [auth]
/checkout/card/:orderId                04c
/checkout/processing/:orderId          04d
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
- **Session expiry:** a Dio interceptor that receives `401 SESSION_EXPIRED` or `SESSION_EXPIRED_OTHER_DEVICE` clears the token and routes to login with a message.
- **Main flows:**
  - Store → Package → Checkout → card: 04c → 04d → 06a (or failure). CliQ: 04b → 06.
  - 06 / 06a → "Track order" → `/esims/:id`; "Back to store" → `/store`.
  - Compat banner, or "Check another device" → `/device-check` → 09.1 "Browse packages" → pop.
  - Login ↔ Register → OTP sheet → Verify → signed in → `from`, or the Store.
  - Forgot → OTP sheet → Verify (reset) → New password → Login.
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
│   ├── config/        app_config.dart (API_BASE_URL via --dart-define), app_links.dart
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

**Packages to add:** `webview_flutter`, `url_launcher`, `device_info_plus`, `package_info_plus`, `qr_flutter`, `cached_network_image`, `flutter_svg`, `material_symbols_icons`, `intl`, `shared_preferences`, `share_plus` or `image_gallery_saver` (save QR), a HyperPay mSDK plugin, and `shimmer` (optional).

---

## 5. API endpoints per screen (`{BASE_URL}/api/v1/mobile`)

**Common rules:**
- Headers on every request: `Authorization: Bearer <token>`, `X-Platform`, `X-App-Version`, `Accept-Language` (ar or en), `X-Device-Model`, `X-Device-Manufacturer`, `X-Device-Locale`.
- Success responses are `{status, message, data}`. Errors are `{status:false, message, error_code, errors?}`. Branch app logic on `error_code` and show `message` to the user.
- 429 means wait and retry, **except** `cliq_daily_limit`, which is a business rule and must not be retried automatically.

**Legend:**
- ✅ Documented in `mobile-orders-api.md` or already used by the old app.
- ⚠️ Assumed by the old app; the backend has not confirmed it.
- 🆕 Needed by the designs but doesn't exist yet. Must be agreed with the backend.

| Screen | Endpoint | Status | Notes |
|---|---|---|---|
| 00 Splash | `GET /app-config` | ✅ | `legal.terms_url`, `legal.privacy_url`, `support.whatsapp_url`. Add 🆕 `min_app_version` / `update_required`. |
| 00 Splash | `GET /auth/me` | ✅ | When a token exists. Returns the user, settings, `esims.current`, and support. |
| 01 / 01a Store | `GET /home?currency=` | ✅ | Promo banners, popular countries, regions, global plans, `payment_promo`. Add 🆕 `unread_notifications_count` (or use the 11.7 endpoint). |
| 01 compat banner | `GET /devices/check` (uses the `X-Device-*` headers) | 🆕 | Returns `supported \| unsupported \| varies \| unknown` and the model name. Until it exists, show "unknown". |
| 01.1 All destinations | `GET /destinations?type=country\|region\|global&currency=&search=` | ✅ | Returns the per-tab counts. The server matches Arabic, English and aliases. |
| 02 / 03 Packages | `GET /destinations/{slug}/packages?type=data\|unlimited&duration=&currency=` | ⚠️ | Destination (hero, operators, features), `duration_filters` with counts, packages (GB, days, price, best_value, daily cap), covering `regions`. |
| 03 Covered-countries sheet | Included in the packages response (`destination.countries[]`: flag, name, operators, network), or `GET /destinations/{slug}/countries` | ⚠️ / 🆕 | |
| 09 Device check | `GET /devices?brand=&search=` | 🆕 | Brands (name, min OS, count) with models (name, status, note). Fallback: open the website's `/{lang}/devices` in a web view. |
| 10 Login | `POST /auth/login` `{phone, password}` | ✅ | Returns `data.token` and the user. If the phone isn't verified, go to the OTP sheet. |
| 10.1 Sign up | `POST /auth/register` `{name, email, phone, password, password_confirmation, terms_accepted}` | ✅ | 422 field errors map to each form field. |
| 10.1.1 OTP sheet | `POST /auth/verify-phone/send` `{phone, channel: whatsapp\|sms}` | ✅ | Returns `channel` (the server may fall back to SMS), `resend_cooldown`, `expires_in`, `sends_remaining`. A 429 or rate-limit error shows the 10.1.1b state. |
| 10.1.2 Verify (register) | `POST /auth/verify-phone` `{phone, code}` | ✅ | Returns the token, which signs the user in. |
| 10.2 Forgot | `POST /auth/forgot-password` `{phone, channel}` | ✅ | Also used for resend. |
| 10.1.2 Verify (reset) | `POST /auth/forgot-password/verify` `{phone, code}` | ✅ | Returns a reset token. |
| 10.3 New password | `POST /auth/reset-password` `{phone, token, password, password_confirmation}` | ✅ | |
| 10.4 / 10.4a | URLs from `/app-config` (fallback `https://jawroam.com/{lang}/terms\|privacy`) | ✅ | |
| 04 Checkout | `GET /auth/me` (phone and email, read-only) | ✅ | |
| 04 Checkout | `GET /checkout/options?package_id=&days=` | ✅ | Per method: `base_price`, discounts, `final_price`, `available`, `unavailable_reason`. Hide CliQ for `cliq_jordan_only`. |
| 04 Pay now / 04b | `POST /orders` `{package_id, days?, payment_method}` | ✅ | Card returns `card.checkout_id`, `brands`, `mode`, `shopper_result_url`, `expires_at`. CliQ returns `cliq.alias`, `amount`, `payment_ref`. Disable the button while the request is in flight. |
| 04 promo code | `POST /checkout/promo` `{package_id, code}` or a `promo_code` field on options and orders | 🆕 | Hidden until it exists. |
| 04 Apple / Google Pay | A `payment_method: applepay` option | 🆕 | Hidden until it exists. |
| 04 top-up checkout | `POST /orders` with `esim_id` (top-up) | 🆕 | |
| 04c Card | HyperPay SDK (custom UI) with `checkout_id` | ✅ (SDK) | |
| 04d Processing | `POST /orders/{id}/verify` | ✅ | `payment_status == paid` means success (06a). `payment.status` of `failed`, `cancelled` or `expired` means failure. `review` means contact support. Poll at most every 30s. |
| 06 Pending (CliQ) | `GET /orders/{id}/cliq` | ✅ | Reopens the details. `cliq_not_pending` means refresh the eSIM. |
| 06 / 06a | `GET /esims/{id}` | ✅ | Order card, install data, and the live status for polling. |
| 11.1 Orders / شرائحي | `GET /esims?page=&per_page=20` | ✅ | `items[]`: id, order_number, status, `is_active`, `awaiting_payment`, `amount_paid`, destination, GB, days, method, date. |
| 11.1.1a/b/c Details | `GET /esims/{id}` | ✅ | Status, package, payment breakdown, install (`lpa`/QR payload, quick-install link, installed flag, delivered-to phone), usage (used/total/remaining, days left, `updated_at`). Check field coverage with the backend. |
| 11.1.1a Complete payment | `GET /orders/{id}/cliq` | ✅ | |
| 11.1.1a Cancel order | `POST /orders/{id}/cancel` | 🆕 | |
| 11.1.1 Invoice | `GET /orders/{id}/invoice` (PDF URL) | 🆕 | |
| 11.1.1c Usage refresh | `GET /esims/{id}/usage` (or part of details) | 🆕 / ⚠️ | |
| 11.1.2 Top-up sheet | `GET /esims/{id}/topups` | 🆕 | Options: package_id, GB, days, price. |
| 11 Profile | `GET /auth/me` | ✅ | |
| 11 Log out | `POST /auth/logout` | ✅ | Then clear the token. |
| 11 Delete account | `POST /auth/delete-account` `{current_password}` | ✅ | |
| 11.2 Edit | `PUT /profile` `{name, email, current_password?}` | ✅ | |
| 11.3 Language | `PATCH /settings` `{language}` | ✅ | |
| 11.4 Change password | `PUT /profile/password` `{current_password, password, password_confirmation}` | ✅ | May return a new `token`; store it. |
| 11.5 Payment methods | `GET /payment-methods`, `DELETE /payment-methods/{id}`, `POST /payment-methods/{id}/default`, `POST /payment-methods` (HyperPay registration) | 🆕 | |
| 11.6 Help | `GET /faqs` (grouped) and the guide video URLs | 🆕 | Can start with static ARB content and the `app-config` WhatsApp URL. |
| 11.7 Notifications | `GET /notifications?filter=all\|unread&page=`, `POST /notifications/{id}/read`, `POST /notifications/read-all`, `GET /notifications/unread-count` | 🆕 | Item: id, type, title, body, created_at, read, cta {type, target}, progress?, promo_code?. Push notifications (FCM) are a separate later task. |

---

## 6. Build order (screen by screen)

Each step ends with the screen working in **ar (RTL) and en (LTR)**, with loading, error and empty states, and with every string in both ARB files.

**Phase 0: Foundation** (no screens)
1. Add packages and bundle the IBM Plex Sans Arabic and IBM Plex Sans fonts.
2. Theme: `app_colors`, `app_text_styles`, `app_tokens`, `app_shadows`, `app_theme` from §2.
3. Network: `AppConfig` (`--dart-define=API_BASE_URL`), `dioProvider`, client-headers, auth-token and session-expiry interceptors, `ApiException` mapping. Port these from the old app.
4. `secure_storage` token store, `sessionProvider`, `localeProvider` (persisted, ar default).
5. `go_router` with the shell and 3 placeholder tabs, plus the auth redirect.
6. Core widgets: `AppButton`, `AppTopBar`, `AppBottomTabBar`, `AppTextField`, `AppBottomSheet`, `EmptyState`, `ErrorView`, `Skeleton`, `AppToast`, `PriceText`, `StatusBadge`, `WhatsAppFab`.

**Phase 1: Browse (guest)**

7. **00 Splash**, plus `GET /app-config`, the token check and `/auth/me`.
8. **01 Store** (guest) with `SearchField`, `PromoCarousel`, `UnderlineTabs`, `DestinationRow`, `CompatBanner` (local detection, "unknown" by default) and `GET /home`.
9. **01.1 All destinations**, using `GET /destinations` with search and the empty state.
10. **02 Country packages** with `HeroStrip`, `DurationChips`, `PackageCard`, `BestValueBadge`, `StickyCtaBar` and the 02a/02b banners.
11. **03 Region packages** plus the covered-countries sheet and the 03a/03b banners.
12. **09 Device check** and the 09.1–09.3 sheets. Use a static catalogue or web-view fallback until `/devices` exists.

**Phase 2: Auth**

13. **10 Login** with `PhoneField` and `PasswordField`.
14. **10.1 Sign up** with field-level 422 errors.
15. **10.1.1 OTP method sheet** and the **10.1.1b** rate-limited state.
16. **10.1.2 Verify OTP** with `OtpInput` and `ResendTimer`, for both purposes.
17. **10.2 Forgot password** → **10.3 New password** with `PasswordStrengthMeter`.
18. **10.4 / 10.4a / 10.4b** legal web views.
19. **01a** logged-in header (bell; the unread dot is hidden until 11.7 exists).

**Phase 3: Purchase**

20. **04 Checkout**: `GET /checkout/options`, `SelectableOptionCard` payment methods, price summary, `DeviceCompatRow` (04a).
21. **04b CliQ**: `POST /orders` with `CopyRow` and `CountdownPill`, then **06 Pending**.
22. **04c Card payment**: HyperPay SDK custom UI, deep-link return (`shopper_result_url`).
23. **04d Processing** with `POST /orders/{id}/verify` polling → **06a Success** and the failure result screen.

**Phase 4: My eSIMs**

24. **11.1 Orders list** (tab شرائحي) and the **11.1a** empty state, using `GET /esims` with pagination.
25. **11.1.1a Pending details**: CliQ reopen, cancel (when the API exists).
26. **11.1.1b Not installed**: `InstallCard` (quick install, QR, save image, steps).
27. **11.1.1c Installed**: `UsageBar`, status, top-up entry.
28. **11.1.2 Top-up sheet** → checkout with `esim_id` (when the API exists).

**Phase 5: Account**

29. **11 Profile**: `MenuList`, logout, delete account.
30. **11.3 Language sheet**: switches the locale immediately and calls `PATCH /settings`.
31. **11.2 Edit account**.
32. **11.4 Change password**.
33. **11.6 Help**: WhatsApp card, FAQ search and accordion (static first), guide tiles.

**Phase 6: Needs new backend endpoints**

34. **11.7 Notifications** inbox, plus the unread badge on 01a and 11.
35. **11.5 / 11.5a / 11.5.1 Saved payment methods**, then enable "save card" in 04 and 04c.
36. Promo code and Apple Pay / Google Pay in **04**, plus the invoice download.

**Phase 7: Hardening**

37. Golden or screenshot tests in both directions, widget tests for `OtpInput`, `PhoneField` and the checkout state machine, and repository tests with a mocked Dio.
38. Accessibility pass (48px targets, semantics labels, text scale), deep links (`com.jawroam.app.payments://result`, notification targets), app icons and splash assets from Stitch.
