# Ajerni — Final Mobile Engineering Handoff & Verification Record

**Date:** 23 December 2026 (Asia/Amman) · **Workstream:** Mobile Engineering, Feature Completion & Emulator QA
**Target Reviewer / Integrator:** OpenAI Codex & Marwan (Project Orchestrator)

---

## 1. Git State & Ownership

| Field | Value |
| --- | --- |
| **Isolated Workspace** | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni\.ajerni-tools\mobile-final` (fresh independent Git clone; authoritative checkout untouched) |
| **Current Branch** | `feat/76-final-mobile-completion` |
| **Target Branch** | `dev` (Draft PR [#132](https://github.com/marwan-workspace/ajerni/pull/132) — not merged) |
| **Base SHA (`origin/dev`)** | `3747f1027ebc37df42ea9bbed669405fb3f635f7` (Merge PR #130) |
| **Code Commits** | `5865411` (native QR verification), `2f08aa3` (optional push notification infrastructure), `e06c141` (maps, AI interfaces, bilingual polish), `39326b2` (handoff record) |
| **Git Author** | `marwanshashtari <marwanshashtari5@gmail.com>` (preserved) |
| **Exclusive Ownership** | Modified only `lib/`, `test/`, `android/`, `ios/`, `pubspec.yaml`, `pubspec.lock`, and `docs/engineering/mobile-final-handoff.md`. Zero changes to `backend/`, `supabase/`, workflows, shared trackers, or academic documents. |

### Changed & Added Files

- **Dependencies & Native Platform Config:**
  - `pubspec.yaml`, `pubspec.lock` (`mobile_scanner: ^7.5.1`, `firebase_core: ^5.1.0`, `firebase_messaging: ^17.0.1`, `flutter_local_notifications: ^22.3.3`)
  - `android/app/build.gradle.kts` (Java 17 core library desugaring `desugar_jdk_libs:2.1.4`, `minSdk = maxOf(flutter.minSdkVersion, 24)`, `multiDexEnabled = true`, optional conditional `com.google.gms.google-services` only when `google-services.json` exists)
  - `android/app/src/main/AndroidManifest.xml` (`CAMERA`, `POST_NOTIFICATIONS`, optional camera `uses-feature`, default FCM notification channel metadata `ajerni_updates`)
  - `ios/Runner/Info.plist` (`NSCameraUsageDescription`, `UIBackgroundModes` -> `remote-notification`)
  - `android/app/google-services.json.example`, `ios/Runner/GoogleService-Info.plist.example` (non-secret templates)
- **Native QR Agreement Verification:**
  - `lib/src/features/contract/agreement_qr_scanner_screen.dart` (new)
  - `lib/src/features/contract/verify_contract_code_screen.dart`
  - `test/agreement_qr_scanner_test.dart` (new)
- **Push Notification Infrastructure & Settings:**
  - `lib/src/core/notifications/push_notification_models.dart` (new)
  - `lib/src/core/notifications/push_notification_service.dart` (new)
  - `lib/src/data/repositories/push_device_repository.dart` (new)
  - `lib/src/features/notifications/push_settings_card.dart` (new)
  - `lib/src/app.dart`, `lib/src/features/auth/connected_account_screen.dart`, `lib/src/features/notifications/connected_inbox_screen.dart`, `lib/src/features/profile/settings_screen.dart`
  - `test/push_notifications_test.dart` (new)
- **Maps, AI Interfaces, Flows & Bilingual Polish:**
  - `lib/src/features/home/listings_map_view.dart`
  - `lib/src/features/listing/listing_area_map.dart`
  - `lib/src/features/listing/public_discovery_screen.dart`
  - `lib/src/features/listing/search_filters_screen.dart`
  - `lib/src/features/copilot/copilot_bubble.dart`
  - `lib/src/features/valuation/price_estimate_screen.dart`
  - `lib/src/features/moderation/false_listing_signals_screen.dart`
  - `lib/src/features/admin/connected_admin_screen.dart`
  - `lib/src/features/communication/connected_conversation_reports.dart`
  - `lib/src/features/contract/connected_contracts_screen.dart`
  - `lib/src/features/rentals/connected_deposit_ledger.dart`
  - `lib/src/features/rentals/connected_maintenance_assignment.dart`
  - `lib/src/features/verify/identity_simulated_screen.dart`
  - `lib/src/core/l10n/translations_en.dart`, `lib/src/core/l10n/translations_ar.dart`
  - `test/maps_ai_and_polish_test.dart` (new)

---

## 2. Implemented Features

### A. Native Camera QR Agreement Verification (`FR-19`)
- Added a prominent **Scan QR code** action (`VerifyContractCodeScreen`) launching `AgreementQrScannerScreen` backed by `mobile_scanner 7.5.1`.
- Reuses `AgreementVerifier.documentId` and `issuedDigest` + local on-device SHA-256 comparison (`matchesDigest`), preserving support for raw UUIDs, canonical `/agreement-verification/{id}`, legacy `/demo-agreement-verification/{id}`, and emulator loopback `127.0.0.1` -> `10.0.2.2`.
- Rejects malformed QR codes and arbitrary external URLs locally without making any HTTP request or opening external links; selected PDFs never leave the device.
- Handles native camera preview, scan-frame guidance overlay, camera permission denial and permanent denial (with retry and system app-settings shortcut), camera-unavailable fallback, supported flashlight toggle, duplicate scan suppression (valid lock + invalid cooldown), app background/resume lifecycle (`WidgetsBindingObserver`), cancellation, and always-accessible manual code entry in English and Arabic.

### B. Optional Push Notification Architecture (`FR-26`)
- Implemented explicit opt-in configuration (`PushConfig`), safe initialization (zero crashes when Firebase is unconfigured), Android 13+ notification permissions and 5 localized Android channels (`ajerni_messages`, `ajerni_agreements`, `ajerni_rentals`, `ajerni_alerts`, `ajerni_updates`), and iOS permission/APNs preparation.
- Implemented stable random UUID v4 installation identifiers (`PushInstallationIdStore` using `Random.secure()`, zero hardware IDs or PII), session-aware device registration (`PUT /api/v1/notifications/devices/{installationId}`), token refresh handling (`onRegistered`), authenticated pre-logout token removal (`DELETE /api/v1/notifications/devices/{installationId}` in `ConnectedAccountController.signOut()`), and account-switch isolation (clears prior user alerts and pending tap routes).
- Implemented privacy-safe minimal payload parsing (`MinimalPushPayload` — extracts only `notificationId`, `kind`, `resourceId`; strips free text, amounts, terms, IDs, and addresses so lock-screen alerts only display localized event labels), bounded LRU deduplication, foreground local presentation, background handler (`ajerniFirebaseBackgroundHandler`), cold-start + background tap deep-link routing via shared `notificationRouteFor(...)`, and truthful bilingual `PushSettingsCard` in Settings and Notification Preferences.

### C. Professional Map Experience (`FR-07`)
- Added zoom-aware spatial clustering (`clusterPublicListings`), overlapping-marker grouping, selected-listing marker highlighting, dark-mode map style, search-radius `Circle` overlay, smooth camera animation (`animateCamera`), loading overlay, and viewport-to-list `Search this map area` on native Google Maps (`ListingsMapView`).
- Enhanced offline Jordan map (`ListingAreaMap`) with public Amman district orientation labels at higher zoom (without fabricating street geography or revealing private addresses), highlighted selected pins, loading indicator, and privacy notice.
- Added quick radius selection chips (`5 km`, `10 km`, `25 km`, `50 km`), approximate-area privacy indicator, and synchronized horizontally scrollable Property Preview Cards with favorite actions (`ListingSaveAction`) and dynamic height (zero overflow at 200% text scaling) in `PublicDiscoveryScreen`.

### D. Mobile AI Interface Improvements (`AI-01`, `AI-02`, `AI-04`, `AI-05`)
- **Ajerni Legal Copilot:** Removed internal terminology (`Local source lookup` -> `Matched Jordanian rental sources`, zero provider names), added official Jordanian reference badges, copyable source document links, distinct out-of-scope refusal card styling, and contextual in-scope follow-up question chips while keeping required legal disclaimers visible.
- **Natural-Language Search:** Added visible, editable active/inferred filter chips (`_activeConstraintChips`) with individual `×` removal that immediately re-queries so displayed results match displayed constraints, preserved manual filters, added one-tap `Apply suggested filters`, and kept ambiguity warnings clear in Arabic and English.
- **Property Valuation:** Kept neighborhood rental medians, experimental sale estimates, and unavailable individual apartment rent estimates explicitly separated; added explicit `Uncertainty & data limitations` card, unsupported-area note, localized `JOD`/`د.أ` and `m²`/`م²` units, and optional future `disclaimer` contract support.
- **False Listings Detection:** Added explicit `Signal for human review · Not a confirmed violation` badge, structured deterministic exact-photo detection rule explanation, and direct return link to the staff moderation queue while preserving strict staff-only access.

### E. Remaining Mobile Flows & Product Quality Polish
- Fixed `ConversationReportsScreen` opening in personal mode instead of staff review queue when opened from `ConnectedAdminScreen` (`initialStaffMode: true`).
- Fixed `IdentitySimulatedScreen` busy refresh button passing `() {}` instead of `null`.
- Added direct `Maintenance` and `Rent ledger` actions alongside `View contract` and `Inspections` on active rental cards in `ConnectedRentalsScreen`.
- Replaced reused `inspectionReviewRefresh` ("Refresh response") on Deposit Ledger and Maintenance Assignment screens with a dedicated `refresh` key; localized hardcoded `JOD`, `m²`, and `SHA-256` labels across Deposit Ledger, Valuation, Search Filters, and Verify Contract screens.

---

## 3. Existing Features Preserved

- Approved Awni brand, forest-green (`#1F4E3D`) & sandstone (`#F5F2EB`) visual identity, DM Sans / IBM Plex Sans Arabic typography, dark mode, and Arabic RTL / English LTR switching.
- Connected authentication, session restoration, profile editing, bilingual email-code signup & password recovery, owner listing lifecycle & specs editor, public/private photo galleries, favorites & collections, listing comparison, saved searches & alerts, messaging with repeat-safe retry, viewings, offers/counteroffers, exact-version contract revisions & reviews, simulated signing & PDF download, inspections & comparison, maintenance, simulated rent/CliQ/deposit ledgers, private Property History, lease renewals, moderation & independent appeals, and in-app notification inbox & preferences.

---

## 4. Backend API Coordination & Configuration

### Proposed Push Device Contract (for Codex Backend Integration)
- `PUT /api/v1/notifications/devices/{installationId}`
  - Auth: Bearer (Supabase JWT)
  - Body: `{ "token": "<fcm-token>", "platform": "android" | "ios" }`
  - Expected success: `200`, `201`, or `204`
- `DELETE /api/v1/notifications/devices/{installationId}`
  - Auth: Bearer (Supabase JWT)
  - Expected success: `200` or `204`
- `GET /api/v1/notifications/preferences` & `PUT /api/v1/notifications/preferences`
  - Existing fields (`viewingReminders`, `savedSearchAlerts`, `paymentDueReminders`) preserved backward-compatibly.
- Graceful client fallback: HTTP `404`/`501` sets `PushRegistrationStatus.backendPending` without errors or disruption to in-app notifications.

### Required Configuration Templates (Optional at Runtime)
- **Push Notifications (Optional):**
  - Provide `android/app/google-services.json` (see `android/app/google-services.json.example`) and/or `ios/Runner/GoogleService-Info.plist` (see `ios/Runner/GoogleService-Info.plist.example`), OR pass `--dart-define`:
    - `AJERNI_PUSH_ENABLED=true`
    - `AJERNI_PUSH_USE_NATIVE_CONFIG=true` (or explicit `AJERNI_FIREBASE_API_KEY`, `AJERNI_FIREBASE_APP_ID`, `AJERNI_FIREBASE_MESSAGING_SENDER_ID`, `AJERNI_FIREBASE_PROJECT_ID`, optional `AJERNI_FIREBASE_IOS_BUNDLE_ID`)
- **Native Google Maps (Optional):**
  - Set `MAPS_API_KEY=...` in `android/local.properties` and pass `--dart-define=AJERNI_NATIVE_MAP=true`.

---

## 5. Complete Verification & Test Results (Separated by Environment)

| Suite / Check | Environment / Classification | Command | Result |
| --- | --- | --- | --- |
| **Static analysis & standard Flutter suite** | Local Dart/Flutter 3.41.9 (unit & widget; includes 22 new tests incl. simulated scanner-input & push bridge tests) | `node tool/verify.mjs mobile` | **PASS** — `flutter analyze`: **0 issues**; `flutter test`: **302 passed**, 12 service-gated skips |
| **Seeded bilingual rental retrieval** | Local connected API (`127.0.0.1:3000`) | `AJERNI_SEARCH_DEMO=1 flutter test --no-pub test/fixture_rental_retrieval_test.dart` | **PASS** — **1/1 passed** |
| **Connected Flutter integration & private photo restore** | Local disposable Supabase + NestJS + Storage + Mailpit | `node tool/verify.mjs integration` | **PASS** — **11/11 connected tests passed** + **2/2 private inspection/maintenance WebP restore checks passed** |
| **Standard Android debug APK build** | Local Gradle / Android SDK | `node tool/verify.mjs android` | **PASS** — `build/app/outputs/flutter-apk/app-debug.apk` built cleanly |
| **Connected Android emulator APK build** | Local Gradle + `.ajerni-local-supabase/android-demo.json` | `flutter build apk --debug --no-pub --dart-define-from-file=.ajerni-local-supabase/android-demo.json` | **PASS** — `221,052,704` bytes · SHA-256 `08A561C52F34072CF4160FDE465BD35CAEA9E3D961285FE3A7DD9870943A44CA` |
| **Live Android 16 emulator QA** | `emulator-5554` (`sdk_gphone64_x86_64`, API 36 / Android 16, `1080x2400`) connected to live local API | `adb install -r` + live UI walkthrough & `screencap` | **PASS** — Verified Welcome, Discovery Home (19 live rentals), Map with radius chips/privacy/preview cards (EN LTR & AR RTL), Renter sign-in, Profile tools, Verify Contract, live Native QR Scanner camera view + frame, Settings + Push status card, Legal Copilot live Jordanian citations & follow-ups, Valuation, and Active Rentals quick actions |
| **Diff hygiene** | Local Git | `git diff --check` | **PASS** — 0 issues |

### Emulator Screenshots (Gitignored Local Artifacts)
Stored outside Git at `C:\Users\user\Desktop\marwan-workplace (github)\ajerni\.ajerni-tools\mobile-final-qa-screenshots\`:
- `01-welcome.png`, `02-discovery-home.png`, `03-discovery-map.png`, `04-arabic-rtl-map.png`, `05-account-signin.png`, `06-renter-signed-in.png`, `07-profile-tools.png`, `08-verify-contract.png`, `09-native-qr-scanner.png`, `10-settings-push.png`, `11-legal-copilot-open.png`, `12-legal-copilot-answer.png`, `13-valuation-prices.png`, `14-renter-rentals.png`

---

## 6. Remaining External Dependencies & Known Limitations

- **Live FCM/APNs Push Delivery (Externally Blocked):** No Firebase project, `google-services.json`, `GoogleService-Info.plist`, or APNs key is provisioned in this environment, and Codex's backend device-token endpoints (`PUT/DELETE /api/v1/notifications/devices/{installationId}`) are pending integration. Client architecture, channels, privacy-safe payloads, routing, and automated unit/widget tests are complete; live remote push delivery is not claimed.
- **Physical Camera QR & Native Google Maps Acceptance (Externally Blocked):** Simulated scanner-input tests and Android emulator native `MobileScanner` launch passed, while physical-camera optical scanning of a printed agreement QR and billed Google Maps API key rendering require physical hardware and provisioned API keys.
- **Hosted CI / Staging / Physical Device / Expert Legal & AI Reviews:** Not claimed from local tests; hosted PR checks will run on GitHub when the draft PR is opened.
- **Simulated Flows Retained Truthfully:** Identity review, ownership review, signing, and rent/deposit/CliQ payments remain explicitly labeled simulations within GP1 scope.

---

## 7. Exact Recovery & Verification Commands

```powershell
cd "C:\Users\user\Desktop\marwan-workplace (github)\ajerni\.ajerni-tools\mobile-final"
. "..\..\tool\desktop.ps1"
git status --short --branch
git log -n 5 --oneline

# Verify mobile analysis & all 302 unit/widget tests
node tool/verify.mjs mobile

# Verify standard Android debug build
node tool/verify.mjs android

# Verify seeded bilingual retrieval (requires running local API on 127.0.0.1:3000)
$env:AJERNI_SEARCH_DEMO='1'
$env:FLUTTER_LINUX='false'; $env:FLUTTER_MACOS='false'; $env:FLUTTER_WINDOWS='false'
flutter test --no-pub test/fixture_rental_retrieval_test.dart

# Verify connected Flutter integration tests (requires running local Supabase)
node tool/verify.mjs integration
```
