# QA notes

Manual checks to run on a phone before a release, with what to expect. Each section says which automated tests already cover it, so a failure on the phone that the tests miss is worth a bug and a new test.

## Feature flags and an unreachable `/app-config` (T-R.6)

**Screens:** 00 Splash, 04 Checkout, 11 Account. **API:** `GET /app-config` (API.md §3.1).

Card payment and saved cards are post-MVP. They're turned on by two flags in `/app-config`: `features.card_payment` and `features.saved_cards`. In the MVP both are `false`, and the app must behave the same when it can't read `/app-config` at all. In that case it uses its built-in defaults, which have both flags off. Nothing is cached between launches: every start reads `/app-config` again. Splash waits at most 5 seconds for it; when it fails or is slow, the app opens with the defaults and keeps trying in the background (after 5, 15, 30, then every 60 seconds) and each time it comes back to the foreground, until one answer arrives. The flags, the WhatsApp and legal links and the minimum version then apply at once.

### Setup

Build against the real backend (staging), as in the README:

```sh
flutter run --release \
  --dart-define=USE_MOCK_API=false \
  --dart-define=API_BASE_URL=https://<staging host>
```

Sign in with a test account before the checks that need one. The session stays across launches.

### Checks

Run checks 2–4 in each of these three states:

- **A. Flags off:** staging returns `card_payment: false` and `saved_cards: false`. This is the MVP setting.
- **B. Offline:** force-close the app, turn on airplane mode, then open the app.
- **C. Server error:** `/app-config` returns 5xx, for example with staging in maintenance mode (`php artisan down`).

| # | Steps | Expected |
|---|---|---|
| 1 | Open the app (states B and C). | Splash shows for a moment, then the Store opens. Splash doesn't hang or show an error for the config. In B, the Store itself shows its offline error with retry. That's expected; the session and the flags still behave as below. |
| 2 | Open **حسابي** (Account). | The menu has no **طرق الدفع المحفوظة** (saved payment methods) row. |
| 3 | Back online, open a package and tap **متابعة** (Continue) to reach Checkout (04). | **CliQ** is the only payment method. There's no card option, card form or saved-card picker. |
| 4 | Pay with CliQ and complete the order. | 06 opens (order received). No card processing screen (04d) appears. |
| 4a | In state B, turn airplane mode off and wait up to a minute (or leave the app and come back). | WhatsApp support buttons appear (for example on Help), without restarting the app. With a server whose `min_app_version` is above this build, the update screen opens. |
| 5 | Turn airplane mode off and switch the language in حسابي. | The app reloads `/app-config` in the new language. With state A nothing changes. If the reload fails, the flags already loaded stay as they were. |

**Opening the card routes directly** (`/checkout/card/…`, `/checkout/processing/…`, `/account/payment-methods`, `/account/payment-methods/add`) can't be done on a phone. Website links (App Links, Universal Links; README "Deep links") only map to the Store, destination, order and CliQ-pending screens, and no screen links to these routes while the flags are off. The router redirects them anyway: card routes to the Store, payment-methods routes to حسابي. The automated tests below check this for each state.

### Flags on (sanity check, staging only)

If staging can turn the flags on, set both to `true` and restart the app. The **طرق الدفع المحفوظة** row then appears in حسابي and opens a placeholder (11.5). Turn the flags back off afterwards.

### Automated coverage

- `test/flows/flag_offline_flow_test.dart` runs the real Dio stack against the API.md fixtures with `/app-config` in four states: flags false, offline, 500 and 503. In each it checks:
  - Splash moves on to the Store and both flags are off.
  - All four card and payment-methods routes redirect away.
  - حسابي has no payment-methods row.
  - Checkout shows CliQ only, even when the options list a card method.
  - A failed reload keeps the flags already loaded.
- `test/flows/flag_redirects_flow_test.dart` covers the same with the mock API, flags off and on.
- `test/app/router_test.dart` (`appRedirect`) covers the redirect rules one by one.
