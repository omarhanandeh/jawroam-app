# Store privacy declarations

What to enter in the Google Play **Data safety** form and in App Store Connect **App Privacy**, for the data the app's SDKs collect. This page covers crash reporting (Firebase Crashlytics, added 2026-12-22). The account data (name, phone, email, orders) and push tokens are declared separately and are not repeated here.

Firebase's own guidance, which says the developer chooses the store categories: <https://firebase.google.com/docs/android/play-data-disclosure> and <https://firebase.google.com/docs/ios/app-store-data-collection>.

## What crash reporting sends

Only real-API builds send anything. Mock builds and tests never start Crashlytics, and debug builds keep collection off (`lib/core/diagnostics/firebase_crash_reporter.dart`).

| Sent | Detail |
|---|---|
| Stack traces | Fatal Flutter errors, uncaught async errors and native crashes; non-fatals for API answers with status 5xx and for API responses the app can't read. 4xx answers (validation, not found) and 503 `maintenance` are not sent. |
| App state | Custom keys `app_version`, `platform` (`android`/`ios`), `locale` (`ar`/`en`) and `route`, which is the route template such as `/esims/:id`, never the real path. Breadcrumb logs `screen <route template>`. |
| Device metadata | What Crashlytics collects itself: device model, OS version, free memory and disk, orientation. |
| Identifiers | The Crashlytics installation UUID, a random per-install id from Crashlytics. **The user identifier is the internal user id** (`users.id`, a number), cleared on sign-out. |

**Never sent:** phone number, name, email, tokens, ICCID, activation codes or QR payloads. API failures carry only the method, the path template (`/orders/:id`), the status and the `error_code`, never the request or response body. A response that can't be read is reported by its kind only (`FormatException in data parser`), never the parser's message, which may quote the JSON. As a safety net, every message is passed through `scrubPersonalData` (`lib/core/diagnostics/scrub.dart`) before it leaves the phone. That function removes phone-like numbers, emails, tokens, `LPA:` codes and the values of keys like `name`, `phone` and `iccid`.

No Google Analytics, so there are no Analytics breadcrumbs or advertising ids.

## Google Play: Data safety

Add, or confirm, these data types:

| Category → type | Collected | Shared | Ephemeral | Required | Purposes |
|---|---|---|---|---|---|
| App info and performance → **Crash logs** | Yes | No | No | Required | App functionality, Analytics |
| App info and performance → **Diagnostics** | Yes | No | No | Required | App functionality, Analytics |
| Device or other IDs → **Device or other IDs** (Crashlytics installation UUID) | Yes | No | No | Required | App functionality, Analytics |
| Personal info → **User IDs** (internal user id on crash reports) | Yes: already declared for account management; add the purpose | No | No | Required | Add *Analytics* if it isn't listed |

- **Shared: No.** Google processes the data as Firebase's service provider on our behalf, which Play does not count as sharing.
- **Encrypted in transit: Yes.** Firebase sends over HTTPS.
- **Deletion request:** covered by the existing account-deletion flow. Crashlytics keeps crash data for 90 days.
- Play's form has no "linked to identity" question. It asks what is collected and why, and the rows above cover that.

## Apple: App Privacy (App Store Connect)

| Data type | Linked to the user | Used for tracking | Purposes |
|---|---|---|---|
| Diagnostics → **Crash Data** | **Yes** (see below) | No | App Functionality, Analytics |
| Diagnostics → **Performance Data** | Yes | No | App Functionality, Analytics |
| Diagnostics → **Other Diagnostic Data** | Yes | No | App Functionality, Analytics |
| Identifiers → **User ID** | Yes (already declared for the account) | No | add App Functionality / Analytics |

**Why "linked":** Apple counts data as linked to the user when it's tied to their account, and setting the Crashlytics user identifier to the internal user id does exactly that. To declare crash data as **Not Linked to You**, remove the `setUserId` call (`lib/core/diagnostics/crash_context.dart`). Crash reports then carry only the installation UUID. Choose one and keep the label in step with the code.

**Privacy manifest:** the Firebase SDKs (Crashlytics included) ship their own `PrivacyInfo.xcprivacy`, which Xcode merges into the app's privacy report at archive time. The app itself has no manifest yet. After the first archive on the Mac, check Xcode → Organizer → the archive → *Generate Privacy Report*, and make sure the labels above match it.
