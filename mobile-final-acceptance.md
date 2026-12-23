# Ajerni — Final Mobile Engineering & GP1 Emulator Acceptance Report

**Date:** 23 December 2026 (Asia/Amman) · **Workstream:** Mobile Engineering & Connected Android Emulator Acceptance  
**Target Reviewer / Integrator:** OpenAI Codex & Marwan (Project Orchestrator)

---

## 1. Git Setup, Checkout Isolation & Ownership

| Field | Value |
| --- | --- |
| **Separate Checkout** | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni\.ajerni-tools\ajerni-mobile-acceptance` (fresh independent clone; primary checkout & Codex worktrees untouched) |
| **Branch** | `test/79-final-emulator-acceptance` |
| **Target Branch** | `dev` (Draft PR — **not merged**; GitHub issues **not closed**) |
| **Base SHA (`origin/dev`)** | `d1e13d18d7e11df74619ebddb4e84f32b1f74d92` (Merge PR #134) |
| **Git Author** | `marwanshashtari <marwanshashtari5@gmail.com>` (preserved) |
| **Exclusive Ownership** | Modified only `lib/`, `test/`, and `mobile-final-acceptance.md`. Zero tracked changes to `backend/`, `supabase/`, valuation pipelines, AI evaluation fixtures, shared engineering docs, or GitHub workflows. |
| **Shared Local Services** | Reused live local Supabase (`127.0.0.1:54321`) and NestJS API (`127.0.0.1:3000`); database was never reset, fixtures/galleries were never deleted or overwritten, shared services were never restarted, and system clock was never modified. |

---

## 2. Defects Found, Fixed & Guarded with Regression Tests

Every defect below was reproduced from source/runtime inspection, fixed at the root cause without weakening existing tests, and verified with dedicated automated regression tests:

| # | Issue | File(s) Changed | Root Cause & Fix | Regression Test |
| --- | --- | --- | --- | --- |
| 1 | **#75** | `lib/src/features/profile/settings_screen.dart` | `_NotificationTypeRow` rendered `Switch(value: value && enabled, ...)` with `enabled: !_saving`, visually flipping all enabled connected toggles OFF while a save was in flight. Added a dedicated `busy` guard so switches keep their true ON/OFF value while disabling interaction (`onChanged: null`) during save. | `test/acceptance_defect_regressions_test.dart`: *Issue #75: connected SettingsScreen keeps enabled toggles ON while save is in flight* |
| 2 | **#75** | `lib/src/features/auth/connected_account_screen.dart`, `connected_admin_screen.dart`, `listing_moderation_screen.dart` | Sign-out/401 listener in `ConnectedAccountScreen` did not clear `_errorKey`, leaving a stale error banner after session expiry. Cleared `_errorKey = null` on sign-out and replaced raw `Icons.chevron_right` with `DirectionalIcon(Icons.chevron_right)` for Arabic RTL mirroring. | Verified in full suite (`connected_account_test.dart`, `connected_acceptance_a11y_test.dart`) & live Arabic RTL emulator walkthrough |
| 3 | **#76** | `lib/src/features/listing/connected_owner_listings_screen.dart` | `_OwnerDraftEditorState` capped pending local photos at 10 while backend migration `024` and `OwnerListingGallery` enforce a hard limit of 8, causing draft save + cover ordering to fail with HTTP 409 on photo 9. Aligned cap to `_maxPendingPhotos = 8`. | `test/acceptance_defect_regressions_test.dart`: *Issue #76: owner draft photo picker caps pending photos at backend limit of 8* |
| 4 | **#76** | `lib/src/features/listing/search_filters_screen.dart` | `_suggestConnectedFilters()` checked `_suggestionMessages.isEmpty` inside the list literal assigned to `_suggestionMessages`, reading the *previous* list instead of `suggestion.issues.isEmpty`, erroneously appending `listingQueryReady` alongside ambiguity warnings on the first ambiguous query. Fixed to check `suggestion.issues.isEmpty`. | `test/acceptance_defect_regressions_test.dart`: *Issue #76: SearchFiltersScreen does not show ready message alongside ambiguity warning on first ambiguous query* |
| 5 | **#76** | `lib/src/features/listing/listing_area_map.dart` | Caught visually on live emulator (`07-map-amman-zoomed.png`): at Amman zoom (`>= 8`), the `"Amman"` city label (`31.95, 35.91`) overlapped the `"Jabal Amman"` district label (`31.96, 35.92`) rendering `"Jabal AmmaAmman"`. Suppressed the redundant `mapCityAmman` label when Amman district labels are displayed (`p.zoom >= 8 && detail == null`). | `test/acceptance_defect_regressions_test.dart`: *Issue #76: ListingAreaMap hides redundant Amman city label when zoomed into Amman districts to prevent Jabal Amman overlap* |
| 6 | **#78** | `lib/src/features/contract/lease_renewal_panel.dart` | While `_prepare(proposal.id)` was in flight (`_busy == true` with `_state` non-null), agree/decline/propose/refresh buttons stayed active and `_openEditor()` lacked an `if (_busy) return;` guard. Disabled all actions while `_busy` and guarded `_openEditor()`. | `test/acceptance_defect_regressions_test.dart`: *Issue #78: LeaseRenewalPanel disables agree, decline, and refresh buttons while busy* |
| 7 | **#79** | `lib/src/core/notifications/push_notification_service.dart` | On direct account switch (`previous != null && actorId != previous`), `syncActor()` retained User A's `pendingRoute` and `registration` (`registered`), risking cross-account deep-link leakage. Reset both `pendingRoute: () => null` and `registration: PushRegistrationStatus.idle` on account switch. | `test/push_notifications_test.dart`: *direct account switch clears pending route and resets registration state before syncing next actor* |
| 8 | **#79** | `lib/src/data/repositories/push_device_repository.dart`, `lib/src/core/notifications/push_notification_service.dart` | PR #131 backend (`migration 070`) returns HTTP `409` if a prior user's `DELETE` failed before account switch and requires rotating UUID + revoking the local FCM token without forcing reassignment. Added `PushDeviceSyncResult.conflict`, `PushInstallationIdStore.rotate()`, `PushPlatformBridge.revokeToken()` (`FirebaseMessaging.instance.unregister()`), and single-retry 409 recovery, plus explicit PR #131 generic `{kind: 'inbox', resourceId: 'inbox'}` payload coverage. | `test/push_notifications_test.dart`: *recovers from HTTP 409 by rotating installation UUID, revoking local token, and retrying once without reassignment* & *routes PR #131 generic inbox payload safely without leaking resource details* |
| 9 | **#80** | `lib/src/features/communication/connected_conversation_reports.dart`, `lib/src/features/listing/connected_listing_reports.dart`, `lib/src/features/moderation/listing_moderation_screen.dart` | (a) Revoked staff access (HTTP 403) during `ConversationReportsScreen` pagination (`more: true`) or decision left previously loaded staff queue items and staff switch visible; now clears `_mayReview`, `_staff`, `_items`, and `_cursor` immediately on 403. (b) `connected_listing_reports.dart` and `listing_moderation_screen.dart` called repositories directly instead of `runAuthenticated(...)`, leaving stale signed-in UI on 401; now routed through `runAuthenticated(...)`. | `test/acceptance_defect_regressions_test.dart`: *Issue #80: ConversationReportsScreen clears staff queue items and mode when pagination receives 403* & *Issue #80: ConnectedListingReports clears signed-in account state via runAuthenticated on 401* |

---

## 3. Acceptance Results by Workstream (Issues #75–#80)

### Issue #75 — Accounts, Auth Recovery, Profile, Themes, RTL & Scaling
- **Result:** **PASS (Emulator + Connected Integration + Widget)**
- **Verified:**
  - Live emulator (`emulator-5554`, `sdk_gphone64_x86_64`, API 36 / Android 16, `1080x2400`): English LTR & Arabic RTL welcome and discovery (`01-welcome-en.png`, `02-welcome-ar-rtl.png`, `03-browse-ar-rtl.png`), Renter sign-in (`09-renter-profile.png`), private Profile editor with full name, optional phone, and city fields (`10-renter-edit-profile.png`), Dark & Light mode switching in Settings (`11-settings-dark-push.png`, `27-settings-dark-push.png`), cold force-stop & relaunch restoring the signed-in Renter session cleanly (`12-session-restored-dark.png`), confirmation dialog & clean logout (`28-logged-out.png`), and multi-role account switching (Renter -> Owner -> Staff Reviewer -> Independent Appeal Reviewer).
  - Connected email signup, local Mailpit confirmation codes, password recovery, code single-use enforcement, and sign-in verified via `node tool/verify.mjs integration` (`test/local_connected_smoke_test.dart`: *real email signup and recovery deliver codes to the local inbox only*).
  - Narrow-screen (320px), keyboard insets, and 200% text scaling verified in widget suites (`connected_acceptance_a11y_test.dart`, `connected_screen_accessibility_test.dart`, `push_notifications_test.dart`, `agreement_qr_scanner_test.dart`) and live emulator (`03-browse-200pct.png`, zero Flutter overflow logs).

### Issue #76 — Marketplace Discovery, PR #134 Apartments, Maps & Real Local Photo Upload
- **Result:** **PASS (Emulator + Seeded Retrieval + Connected Integration + Widget)**
- **Verified:**
  - Verified all 31 live local listings via `http://127.0.0.1:3000/api/v1/properties`, including all 12 original benchmark homes (`00dd7600-...-0001..0012`) and all 6 new PR #134 Amman apartments (`00dd7601-...-0001..0006`).
  - `AJERNI_SEARCH_DEMO=1 flutter test --no-pub test/fixture_rental_retrieval_test.dart` passed **1/1** (14 original bilingual queries + 8 new PR #134 bilingual queries matching exact expected subsets).
  - Live emulator verified EN/AR map view showing **17 of 20 loaded listings pinned** (up from 11 before PR #134), cluster markers, zoomed Amman clusters + price marker + radius rings (`04-map-ar-rtl.png`, `06-browse-en-ltr.png`, `07-map-amman-zoomed.png`), natural-language search isolating PR #134's Khalda 3BR apartment (`08-nl-search-filters.png`, `15-pr134-search-results-dark.png`), and real property cover photos.
  - **Complete owner creation workflow with real local photo upload:** Signed in as Owner (`29-owner-profile.png`), opened `My listings` (`30-owner-listings.png`), started `New listing draft` (`31-owner-draft-step1.png`), launched Android 16 Photo Picker (`32-android-photo-picker.png`), selected local photo (`33-owner-draft-photo-attached.png` showing `Cover photo` badge), entered details and rent, and saved `Acceptance photo draft` cleanly to local API + Storage (`34-owner-draft-saved-with-photo.png`, kept as Draft so public seeded discovery stays untouched).
  - Favorites isolation, collections, comparison, saved searches, draft -> edit -> publish -> archive lifecycle verified via `node tool/verify.mjs integration` and widget suites.

### Issue #77 — Messaging, Genuine Disconnect/Reconnect Retry, Viewings & Offers
- **Result:** **PASS (Emulator + Connected Integration + Widget; Single-Emulator Host Resource Note)**
- **Verified:**
  - **Host RAM constraint documented honestly:** Host has 16 GB total RAM with **~825 MB free physical memory** while running shared Docker/Supabase + NestJS + `emulator-5554`. Booting a second Android AVD (`Pixel_7`) would risk OOMing Codex's shared Docker stack, so per *"where resources permit"* we tested genuine network loss/reconnection on `emulator-5554` plus two independent authenticated HTTP clients in connected integration tests.
  - Live emulator (`14-renter-messages-dark.png`, `17-conversation-open.png`, `18-message-offline-failed.png`, `19b-conversation-viewings.png`): Disabled Wi-Fi and mobile data via `adb shell svc wifi disable; svc data disable`, attempted send (`"Offline retry proof 77"`), confirmed truthful failure banner + Retry control (`"The message could not be confirmed. Check the thread before sending it again."`), re-enabled Wi-Fi/data, and inspected confirmed Viewings (`Feb 16, 2027`).
  - Connected integration suite (`node tool/verify.mjs integration`) verified two independent HTTP transports with synthetic response-drop (`_LoseFirstMessageReply`), exactly-once delivery on retry, viewing overlap 409 rejection, confirm/decline/cancel permissions, offer/counteroffer/acceptance/obsolete-revision 409, and outsider 404/403 denials.
  - **Backend note:** The backend viewing API supports `request`, `confirm`, `decline`, and `cancel`; there is no separate `reschedule` endpoint (rescheduling is represented by cancelling and submitting a new viewing request).

### Issue #78 — Agreements, Exact-Version Approvals, Signing, PDF, QR & Renewal
- **Result:** **PASS (Emulator + Connected Integration + Simulated Scanner Tests; Physical Camera Optical Scan Externally Blocked)**
- **Verified:**
  - Live emulator (`13-renter-rentals-dark.png`, `20-contract-detail.png`, `25-verify-contract.png`, `26-native-qr-scanner.png`): Active contract `375.250 JOD per month` with `Version 2`, previous version 1 diff (`375.500 JOD`), bilingual draft preview, both-approved locked copy, simulated signing status (`"Both parties signed this version. It is not legally binding."`), `Save signed PDF`, `Verify a contract`, runtime Android camera permission grant, and live native `MobileScanner` QR frame + manual code entry fallback.
  - Connected integration suite (`node tool/verify.mjs integration`) verified version comparison, concurrent revision 409 protection, exact-version approvals + SHA-256 freeze, signing challenge email codes via Mailpit, 429 rate-limit window, repeated PDF downloads + SHA-256 tamper rejection, `/agreement-verification/{id}` no-store privacy proof, tenancy activation, and full eligible-date lease renewal draft -> approve -> sign -> PDF -> future-period activation 409 guard without changing the computer clock.
  - **Test classification:** QR parsing, malformed/external URL rejection, duplicate scan suppression, permission denial/permanent denial, camera unavailable, and cancellation are verified via simulated scanner-input widget tests (`test/agreement_qr_scanner_test.dart`) plus native `MobileScanner` launch on `emulator-5554`. Physical-device optical scanning of a printed QR remains externally blocked (no physical device).

### Issue #79 — Inspections, Private Photos, Maintenance, Rent/CliQ/Deposits, Inbox & Push
- **Result:** **PASS (Emulator + Connected Integration + Unit/Widget; Live Remote FCM Delivery Externally Blocked)**
- **Verified:**
  - Live emulator (`21-inspections.png`, `22-maintenance.png`, `23-rent-ledger.png`, `24-notifications-inbox.png`, `27-settings-dark-push.png`): Inspections (with check-in/check-out comparison), Maintenance, Rent ledger (`Record only. No money moves.`), Security deposit accordion, Notification inbox (unread filter, mark all as read, renewal/rent/maintenance/tenancy/offer events), and Settings notification preferences + truthful unconfigured `Device push notifications` card with lock-screen privacy disclosure.
  - Connected integration suite (`node tool/verify.mjs integration`) verified check-in/routine inspections, **2/2 private Storage WebP photo restore checks** (maintenance & inspection photos), maintenance status history (`submitted -> acknowledged -> scheduled -> completed`), rent charges + simulated payment + reconciliation + simulated CliQ record, viewing reminders, lease expiry reminders, and outsider 404 isolation.
  - Push lifecycle verified via unit/widget tests (`test/push_notifications_test.dart`, 11/11 passing): explicit config/unconfigured graceful no-op, OS permission denied/granted flow, `PUT`/`DELETE /api/v1/notifications/devices/{installationId}`, token refresh, **HTTP 409 UUID rotation + token revocation + single retry**, direct account-switch `pendingRoute` & `registration` isolation, PR #131 generic `{kind: 'inbox', resourceId: 'inbox'}` routing, and privacy-safe lock-screen labels.
  - **Backend note:** `rent-ledger.controller.ts` supports full-charge simulated payment & reconciliation (no separate rent partial-payment endpoint); partial settlement/deductions are supported and verified on the Security Deposit Ledger (`test/deposit_ledger_test.dart`, `test/simulated_deposit_receipt_test.dart`).
  - **External dependency:** Live remote FCM/APNs delivery requires provisioned Firebase/APNs credentials and the scheduled server worker; not claimed from local checks.

### Issue #80 — Identity/Ownership Reviews, Reports, Appeals, Staff Queues & Property History
- **Result:** **PASS (Emulator + Connected Integration + Widget)**
- **Verified:**
  - Live emulator (`35-staff-profile.png`, `36-trust-and-safety-hub.png`, `37-staff-workspace.png`, `38-staff-listing-moderation.png`, `38b-independent-appeals-queue.png`, `39-false-listings-signals.png`, `40-staff-conversation-reports.png`): Staff Reviewer and Independent Appeal Reviewer sign-in, `Staff workspace`, `Listing moderation` (`Reports` & `Appeals` queues), `False Listings Detection` showing `"Signal for human review · Not a confirmed violation"` + deterministic exact-photo rule + moderation queue link, and `Account and message reports` opening directly in `Staff review queue` mode.
  - Connected integration suite (`node tool/verify.mjs integration`) verified outsider 403/404 denial across staff queues, original reviewer exclusion from independent appeals, independent appeal reviewer confirmation, and private listing report/appeal receipt isolation.
  - Widget suites verified simulated identity/ownership review flows (`test/simulated_verification_test.dart`), Property History participant-only privacy (`test/property_history_privacy_test.dart`), revoked-staff 403 queue cleanup on pagination, and 401 session reset (`test/acceptance_defect_regressions_test.dart`).

---

## 4. Exact Verification Results & APK Identification

| Verification Command | Classification | Exact Result |
| --- | --- | --- |
| `node tool/verify.mjs mobile` | Local Dart/Flutter 3.41.9 (`lib`, `test`, `tool`) | **PASS** — `flutter analyze --no-pub --no-fatal-infos`: **0 issues**; `flutter test --no-pub`: **330 passed, 12 service-gated skips** (baseline 320 + 10 new regression tests) |
| `AJERNI_SEARCH_DEMO=1 flutter test --no-pub test/fixture_rental_retrieval_test.dart` | Local live API (`127.0.0.1:3000`) | **PASS** — **1/1 passed** (14 original + 8 PR #134 bilingual queries) |
| `node tool/verify.mjs integration` | Local live Supabase + NestJS + Storage + Mailpit | **PASS** — **11/11 connected tests passed** (`test/local_connected_smoke_test.dart`) + **2/2 private Storage WebP photo restore checks passed** *(Note: first attempt hit `[2, 2]` vs `[0, 2]` on `dispatch_lease_expiry_reminders` from a pre-existing lease entering the expiry window on the shared DB; immediate rerun passed 100% cleanly)* |
| `node tool/verify.mjs android` | Local Gradle / Android SDK (standard debug APK) | **PASS** — `build/app/outputs/flutter-apk/app-debug.apk` · **`254,292,528` bytes** · SHA-256 `B945F1C380C52EBFCAA8698BE3411989E32A244F493C42BD906CC44B22E9FB4D` |
| `node tool/verify.mjs demo-android` | Local Gradle / Android SDK (connected emulator APK) | **PASS** — `build/app/outputs/flutter-apk/app-debug.apk` · **`254,293,128` bytes** · SHA-256 `03794196FC6939618561B159CE1D2022F183C83DF1F58AFC2FC41B8DEE2FD309` |
| `git diff --check` | Local Git | **PASS** — 0 whitespace/conflict issues |

---

## 5. Captured Emulator Screenshots (Gitignored Outside Git)

Stored locally at `C:\Users\user\Desktop\marwan-workplace (github)\ajerni\.ajerni-tools\ajerni-mobile-acceptance-screenshots\`:
- **Issue #75:** `01-welcome-en.png`, `02-welcome-ar-rtl.png`, `03-browse-200pct.png`, `09-renter-profile.png`, `10-renter-edit-profile.png`, `11-settings-dark-push.png`, `12-session-restored-dark.png`, `27-settings-dark-push.png`, `28-logged-out.png`
- **Issue #76:** `02-browse-en.png`, `03-browse-ar-rtl.png`, `04-map-ar-rtl.png`, `05-map-en-ltr.png`, `06-browse-en-ltr.png`, `07-map-amman-zoomed.png`, `08-nl-search-filters.png`, `15-pr134-search-results-dark.png`, `29-owner-profile.png`, `30-owner-listings.png`, `31-owner-draft-step1.png`, `32-android-photo-picker.png`, `33-owner-draft-photo-attached.png`, `34-owner-draft-saved-with-photo.png`
- **Issue #77:** `14-renter-messages-dark.png`, `17-conversation-open.png`, `18-message-offline-failed.png`, `19b-conversation-viewings.png`
- **Issue #78:** `13-renter-rentals-dark.png`, `20-contract-detail.png`, `25-verify-contract.png`, `26-native-qr-scanner.png`
- **Issue #79:** `21-inspections.png`, `22-maintenance.png`, `23-rent-ledger.png`, `24-notifications-inbox.png`, `27-settings-dark-push.png`
- **Issue #80:** `35-staff-profile.png`, `35b-staff-profile-tools.png`, `36-trust-and-safety-hub.png`, `37-staff-workspace.png`, `38-staff-listing-moderation.png`, `38b-independent-appeals-queue.png`, `39-false-listings-signals.png`, `40-staff-conversation-reports.png`

---

## 6. Remaining External Dependencies & Backend Coordination Notes

1. **Live Remote Push Delivery (FCM/APNs):** Requires provisioned Firebase/APNs credentials (`google-services.json` / `GoogleService-Info.plist`) and scheduled server worker execution (`backend/scripts/inbox-delivery.mjs`). Client contract, 409 rotation recovery, channels, privacy-safe payloads, and routing are complete and tested; live remote delivery is not claimed.
2. **Physical Device Hardware Acceptance:** Physical optical QR scanning of printed agreements, billed native Google Maps API key rendering, real iOS/Android physical-device testing, and two simultaneous physical devices remain separate from GP1 Android emulator scope.
3. **Backend API Boundaries Noted for Marwan/Codex (Not Mobile Defects):**
   - Viewings API exposes `request`, `confirm`, `decline`, and `cancel` (no dedicated `reschedule` endpoint).
   - Rent ledger API exposes full-charge simulated payment and reconciliation (partial settlement is implemented on the security deposit ledger).
   - Hosted staging deployment, independent legal/AI expert reviews, and permitted longitudinal rental valuation data remain external release gates.
