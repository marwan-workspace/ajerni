# Ajerni — Awni Final Frontend Restoration & Integration Handoff

Prepared for independent final review and backend/acceptance integration by Codex.

## Final frontend restoration and verification (`5b7a37c`)

22 December 2026. This section records the completed visual restoration, photographic demonstration seeding, full 38-screen EN/AR/dark/accessibility verification, and local CI passes on **PR #122** (`feat/76-connected-design-integration`, final code commit `5b7a37ce1b4e91fe219567683abbdda3616271d0`), starting from Codex's verified checkpoint `9b768032eb7675a7412c213697459b25d74b88e2` against Awni's original visual reference (`PR #121` at `e42c32e340ec9d3c6908d9c19cac7738ae499f2c`). PR #122 remains open and unmerged pending independent Codex review; PR #121, backup branches, `dev`, and `main` remain untouched.

### Scoped Commits Added Since `9b76803`
- `35a749d` — `feat(fixtures): populate connected demonstration listing galleries (#76)`: Added 9 original watermark-free Amman architectural photos (`backend/scripts/listing-photos/amman_*.jpg` + `PROVENANCE.md`) and idempotent local-only seed script `backend/scripts/seed-listing-photos.mjs` using real authenticated `owner` upload -> quarantine -> finalize -> caption -> order pipeline with unique SHA-256 variants (`14/14` eligible owner listings populated, `48` total unique WebP gallery photos, `0` failed uploads, `0` False Listings Detection duplicate-hash signals; second run confirmed `uploadedNow: 0`, `skippedExistingListings: 14`).
- `53099d0` — `fix(marketplace): keep Copilot clear of listing text and align details spec row with Awni (#76)`: Anchored `CopilotBubbleLayer` at the bottom-trailing edge (`right` in LTR, `left` in RTL) with `bottomInset` (`80` on Owner Home above `+` FAB) and edge-snapping; removed nested pill borders inside Property Details ivory `GlassSurface` spec bar.
- `055e497`, `cb4321e`, `ae3a62e` — `fix(owner): restore photo-first listing creation with idempotent upload retry (#76)`: Restored Awni's top photo-first picker on `_OwnerDraftEditor` with local photo queue, cover promotion, remove, injectable test picker, and duplicate-free authenticated upload retry after draft creation; existing-draft gallery mounts inside a top `ExpansionTile` so editing specs avoids unsolicited HTTP calls.
- `c574961`, `5b7a37c` — `fix(communication)` & `fix(auth)`: Restored 1:1 Awni branding, floating directional back arrow, password visibility toggle, and rust pill `FilledButton` on `ConnectedEmailCodesScreen` (preserving 100% compatibility with `connected_signup_recovery_test.dart`); resolved real property titles & cover thumbnails in `ConnectedMessagesScreen`; restored Awni `Message owner` tonal pill and `Make an offer` stadium pill; added real 16:9 `ListingCover` photos to `ConnectedFavoritesScreen`; unified Account hub Valuation entry onto Awni's `price_estimate_screen.dart`; added focused regression tests in `test/listing_photos_copilot_and_auth_test.dart`.

### Complete 38-Screen Parity Inventory
See [docs/engineering/awni-final-parity-matrix.md](awni-final-parity-matrix.md) for the complete 38-screen (`S01`–`S38`) inventory reconciled against `e42c32e`:
- **14 `VE-FV`** (visually equivalent and functionally verified)
- **15 `VE-CA`** (visually equivalent with justified connected additions)
- **9 `ID-BR`** (intentionally different due to approved scope/privacy/backend rules: `S08` approximate map fallback, `S11` Messages/Notifications split, `S23`/`S24` unified participant offer timeline, `S25` decoupled simulated identity, `S26` independent contracts excluded, `S27`/`S28`/`S29` versioned agreement + inline simulated signing/PDF)
- **0 `PR` / 0 `BL-EXT` / 0 missing / 0 failed**

### Private Visual Evidence & PDF Reports
Stored privately under `ajerni documents/V3 Overhaul/11 Screenshots/Awni Final Integration/08 Final Gemini Restoration/`:
- `01 Original Reference/`: **76 PNGs** (38 EN + 38 AR from `e42c32e`)
- `02 Connected Final/`: **76 PNGs** (38 EN + 38 AR from connected candidate with bundled `DM Sans`, `IBM Plex Sans Arabic`, `MaterialIcons`, and real Amman property photos)
- `03 English Comparisons/`: **38 PNGs** (`S01`–`S38`)
- `04 Arabic Comparisons/`: **38 PNGs** (`S01`–`S38`)
- `05 Dark Mode/`: **31 PNGs**
- `06 Accessibility/`: **8 PNGs** (`A01`–`A08`: 320px/200% EN & AR, dark mode, keyboard open, 840px large viewport, error state)
- `07 Live Emulator/`: **8 verified live `Pixel_7` emulator PNGs** (`01_welcome_live.png`–`08_login_live.png` against local `10.0.2.2:3000` API and Supabase Storage; note: authenticated login form typing via `adb shell input text` hit an Android 37 preview AVD IME ANR, so authenticated live multi-actor journeys were verified via `node tool/verify.mjs integration` and physical-device walkthrough remains Marwan-owned)
- `08 Reports/`:
  - `Ajerni-Full-38-Screen-Comparison.pdf` (80 pages: cover, TOC, 76 EN/AR comparisons, live emulator gallery)
  - `Ajerni-Executive-12-Screen-Review.pdf` (20 pages, page-by-page visually inspected)
- `09 APK/`: `ajerni-connected-5b7a37c-debug.apk` (`234,019,326` bytes, SHA-256 `490E83C9B1EC63A7276BA391FCBF54F337649D0BA407F387D22DCAB168F07A47`)

### Local Verification Results on Final Code Commit `5b7a37c`
| Suite | Command | Result | Details |
|---|---|---|---|
| Static hygiene | `git diff --check` | **PASS** | Clean |
| Mobile (`analyze` + `test`) | `node tool/verify.mjs mobile` | **PASS** | `flutter analyze`: `0 issues`; `flutter test`: **266 passed, 12 service-gated skips, 0 failed** |
| Backend | `node tool/verify.mjs backend` | **PASS** | `oxlint`: 0 warnings/errors; **201/201 unit**, **67/67 e2e HTTP**, **135 OpenAPI ops** across 108 paths & 24 groups |
| AI offline fixtures | `node tool/verify.mjs ai` | **PASS** | **8/8 passed** |
| Connected integration | `node tool/verify.mjs integration` | **PASS** | **11/11 connected Flutter tests**, **2/2 private photo restores** (`maintenance` + `inspection`), Auth/PostgREST/NestJS/RLS/reminders/appeals/Storage |
| Seeded bilingual search | `AJERNI_SEARCH_DEMO=1 flutter test test/fixture_rental_retrieval_test.dart` | **PASS** | **1/1 passed** (completing all 12/12 conditional Flutter tests) |
| Simulation inventory | `node backend/scripts/check-fixture-rentals.mjs` | **PASS** | 12 synthetic rentals, 6 areas, 10 approximate pins, pagination, JOD & combined filters |
| Connected Android APK | `node tool/verify.mjs demo-android` | **PASS** | `app-debug.apk` built cleanly; SHA-256 `490E83C9B1EC63A7276BA391FCBF54F337649D0BA407F387D22DCAB168F07A47` |

---

## Connected preview review

22 December 2026. This section supersedes the original restoration claims below. Review #122 at code commit 9ada2b4 against #121 e42c32e. The connected layout differs from the original. No visual sign-off or merge has occurred.

- #75 and #76. Connected roles come from the current profile. Only a lessor can choose both marketplace views. Saved searches route lessors to Explore, preserve tenant browsing and cannot transfer another account's filters.
- #76. The connected preview uses the original detail header structure and price hierarchy, the actual gallery count, a save action, and exact fils. Neighborhood filters follow the first card on phones. The draggable Copilot can still overlap text. The connected editor creates a private draft before adding photographs. The fixture-only lease term predicate, arbitrary ratings, verification labels and independent contract entry were not copied.
- #78. The code or QR reference checks an issued record. A separate local file comparison checks PDF bytes up to 1 MiB against the public verifier form digest. The client rejects unrelated origins and does not upload the PDF. Do not expose contract or participant identifiers through a new public endpoint. Native file selection still needs physical-device acceptance.
- Local Flutter suite passed 263 tests after correcting the tenant route and typography fallback. The 12 conditional cases ran separately during integration, including 11 connected tests plus the bilingual search test. Both photo restores passed. These local results do not certify hosted staging, legal accuracy or physical devices.
- Private evidence under ajerni documents/V3 Overhaul/11 Screenshots/Awni Final Integration/07 Codex Review includes 15 comparisons per language at 412 by 915 with synthetic Flutter widget data. Different account states are identified. No pixel-perfect claim is supported for the full 36-screen inventory. The Messages tab in the original fixture opens Notifications, while connected messages and notifications have distinct entries.
- Continue with reviewer acceptance for layout differences, matching-state checks on remaining detail screens, the Android device workflow and the outstanding external gates for #75 through #82. Check the latest hosted checks using gh pr checks 122. Leave dev and main unchanged pending review.

## Historical handoff at 8e1fe39

## 1. Git & Branch Checkpoint

| Field | Value |
|---|---|
| Authoritative repository | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni` |
| Integration worktree | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni\.ajerni-tools\pr121-ci-recovery` |
| Integration branch | `feat/76-connected-design-integration` |
| Open Pull Request | PR #122 (`OPEN`, draft — **not merged**; PR #121 **not closed**; `main` untouched) |
| Starting checkpoint SHA | `7a431bbca83ae2c74fac9eaa0f89f87bbbd9c27a` |
| Frontend restoration code commit SHA | `ef593f16f99c4364200becbbfd69e89ac56f89e3` |
| Final SHA | Follow-up handoff commit immediately on top of `ef593f16f99c4364200becbbfd69e89ac56f89e3` (see PR #122 head) |
| Original Awni visual source of truth | `e42c32e340ec9d3c6908d9c19cac7738ae499f2c` (preserved at `backup/76-before-reconnect`) |
| Connected development baseline | `a6d10d6f2ca0f58479d938649b62cdcf5f04d97a` (`origin/dev`) |
| Connected parity fallback | `a77c0ac` (preserved at `backup/76-connected-parity`) |
| Contributor identity preserved | `marwanshashtari <marwanshashtari5@gmail.com>` |

### Strict Ownership Compliance
Zero files were modified outside the permitted visual Flutter scope (`backend/`, `supabase/`, `lib/src/data/repositories/`, `lib/src/core/providers/`, `.github/workflows/`, and database migrations are completely untouched).

### Changed Files Since `7a431bb`
1. `lib/src/core/router/app_router.dart` — Wired `/browse/filters` (`SearchFiltersScreen.connected`), `/browse/account/settings` (`SettingsScreen(connected: true)`), `/browse/account/verify-contract` (`VerifyContractCodeScreen(connected: true)`), and `/browse/account/copilot` (`CopilotScreen(actor: actor)`).
2. `lib/src/core/widgets/connected_shell.dart` — Replaced `RentalLawScreen` floating-bubble push with Awni's `_CopilotSheet(actor: actor)` + full-screen `CopilotScreen(actor: actor)`, and mounted Awni's `price_estimate_screen.dart` (`prices.ValuationScreen`) on the Prices tab (Tab 3).
3. `lib/src/features/listing/search_filters_screen.dart` — Added `SearchFiltersScreen.connected(...)` restoring Awni's full-screen filter layout, sliders, chips, dark theme, natural-language `interpretListingSearch(...)`, exact 3-decimal JOD inputs, property type/beds/baths/amenities, and area radius picker while omitting unsupported fixture-only lease-term filters.
4. `lib/src/features/listing/public_discovery_screen.dart` — Added `Key('open-advanced-filters')` action launching `/browse/filters` and applying returned `ConnectedFilterResult` (`query` + `phrase`), while retaining inline controls for existing tests.
5. `lib/src/features/listing/listing_area_map.dart` — Styled `_PickListingArea` with Awni's `GlassAppBar` and dark-safe `AppColors.sand` background while preserving approximate residential location privacy and honest fallback when `AJERNI_NATIVE_MAP` / `MAPS_API_KEY` are absent.
6. `lib/src/features/copilot/copilot_bubble.dart` — Restored Awni's conversational `CopilotScreen`, `_CopilotSheet` (with full-screen expand), and draggable `CopilotBubbleLayer` backed by real `POST /api/v1/legal-copilot/ask` via `connectedAccountProvider.notifier.runAuthenticated`, strict official-domain/PDF citation validation, refusal handling, dark-mode surfaces, and account-switch state clearing (`ValueKey(actor)` + `_sameActor`).
7. `lib/src/features/valuation/price_estimate_screen.dart` — Upgraded Awni's Prices screen with `actor` isolation (`_sameActor`), `connectedAccountProvider.notifier.runAuthenticated`, full dark-mode contrast, and `ltr(...)` isolation on JOD/dates/areas while keeping Dawarna attribution and honest `insufficient_data` abstention.
8. `lib/src/features/profile/settings_screen.dart` — Added `SettingsScreen(connected: true)` wired to real `PrivateInboxRepository.getPreferences()` / `savePreferences(...)` (`viewingReminders`, `savedSearchAlerts`, `paymentDueReminders` + master toggle), dark-mode styling, and real About info dialogs (zero local-only fake persistence toggles).
9. `lib/src/features/contract/verify_contract_code_screen.dart` — Added `VerifyContractCodeScreen(connected: true, initialCode: ..., client: ...)` calling `GET <connectedApiUrl>/agreement-verification/:id` and failing closed unless HTTP 200 returns a valid 64-hex SHA-256 digest.
10. `lib/src/features/profile/profile_screen.dart` — Restored `Verify a contract` tile routing to `/browse/account/verify-contract` while preserving all connected account, owner, tenant, reporting, verification, and staff links.
11. `lib/src/features/contract/simulated_signing_panel.dart` — Added an explicit entry point to `/browse/account/verify-contract?code=<contractId>` once both simulated signatures are recorded.
12. `test/connected_marketplace_flows_test.dart` — Added 5 focused regression tests covering all 5 newly restored connected screens (3-decimal JOD preservation, NL search, Copilot source validation + refusal + account isolation, Prices dark mode + `valuation/areas`/`estimate`, Settings real `InboxPreferences` persistence + localized labels, and fail-closed SHA-256 contract verification).
13. `docs/engineering/awni-final-frontend-handoff.md` — This handoff document.

---

## 2. Complete Screen-by-Screen Parity Matrix (All 36 Original Awni Screens)

| Category | Original Screen (`e42c32e`) | Original File | Original Route | Current Integrated Screen | Current File | Current Route | Visual Differences | Missing Interactions | Connected Functionality | Remaining Work |
|---|---|---|---|---|---|---|---|---|---|---|
| Auth | Welcome | `features/auth/welcome_screen.dart` | `/welcome` | `WelcomeScreen(connected: true)` via `_WelcomeGate` | `features/auth/welcome_screen.dart` | `/welcome` | Preserved hero photo, gradient, logo, role buttons | None | Restores session via `connectedSessionRestoreProvider`, routes to `/login`, `/admin-login`, `/browse` | None (frontend) |
| Auth | Login (Tenant / Owner) | `features/auth/login_screen.dart` | `/login` | `MarketLoginScreen` | `features/auth/market_login_screen.dart` | `/login` | Awni glass/card auth form adapted for real Supabase email+password, registration, recovery, and role selection | None | Real Supabase Auth sign-in, sign-up, password reset, email code recovery, session persistence | None (frontend) |
| Auth | Admin Login | `features/auth/admin_login_screen.dart` | `/admin-login` | `AdminLoginScreen` | `features/auth/admin_login_screen.dart` | `/admin-login` | Preserved original layout and dark support | None | Real Supabase staff login with backend role guard (`admin`/`moderator`) | None (frontend) |
| Auth | Email Codes / Recovery | `features/auth/connected_email_codes_screen.dart` | `/login` sub-flow | `ConnectedEmailCodesScreen` | `features/auth/connected_email_codes_screen.dart` | via `MarketLoginScreen` / `ConnectedAccountScreen` | Preserved | None | Real OTP / verification / recovery flows | None (frontend) |
| Marketplace | Home / Explore Shell | `features/home/home_screen.dart` | `/home` | `ConnectedShell` + `PublicDiscoveryScreen` | `core/widgets/connected_shell.dart`, `features/listing/public_discovery_screen.dart` | `/browse` (redirect from `/home`) | Floating glass nav bar, Awni card proportions, featured strip, owner/tenant switcher | Fixture-only synthetic ratings removed (by rule) | Real `GET /api/v1/properties`, pagination, highlights, favorites, compare, owner shortcut | None (frontend) |
| Marketplace | Full-Screen Filters | `features/listing/search_filters_screen.dart` | `/filters` | `SearchFiltersScreen.connected` | `features/listing/search_filters_screen.dart` | `/browse/filters` | Added NL search input, Purpose chips, City/Neighborhood, exact 3-decimal JOD fields alongside Awni sliders/chips/sticky bar | Lease-term chips omitted in connected mode (unsupported by backend) | Real `interpretListingSearch(...)`, `PublicListingQuery` filtering, radius picker | Optional backend `leaseMonths` filter (see §4) |
| Marketplace | Interactive Map | `features/home/listings_map_view.dart` | Home map toggle | `ListingAreaMap` + `ListingsMapView` | `features/listing/listing_area_map.dart`, `features/home/listings_map_view.dart` | Toggle in `/browse` & `/browse/filters` | Uses approximate Jordan map by default; switches to Google Maps price pills + `Search this map area` when `AJERNI_NATIVE_MAP=true` | Native street tiles gated because `MAPS_API_KEY` is absent in `android/local.properties` | Approximate public coordinates, radius search, pin selection, privacy preserved | Supply authorized `MAPS_API_KEY` if native tiles desired |
| Marketplace | Property Details & Gallery | `features/listing/listing_details_screen.dart`, `connected_listing_gallery.dart` | `/listing/:id` | `PublicListingDetailScreen` + `ConnectedListingGallery` | `features/listing/public_discovery_screen.dart`, `connected_listing_gallery.dart` | `/browse/:id` | Awni full-bleed gallery, card hierarchy, sticky action bar, fullscreen viewer | Fake reviews/ratings omitted (by rule) | Real details, favorites, compare, message owner, request viewing, submit offer, report listing | None (frontend) |
| Owner | Create Listing | `features/listing/create_listing_screen.dart`, `connected_listing_editor_screen.dart` | `/create-listing` | `ConnectedListingEditorScreen` | `features/listing/connected_listing_editor_screen.dart` | via `/browse/account/listings` | Awni form styling with real specs (`bedrooms`, `bathrooms`, `areaSqm`, `propertyType`), amenities, 3-decimal JOD, photo upload, cover picker, approximate pin | None | Real draft creation, editing, photo upload, cover selection, ownership simulation, publish | None (frontend) |
| Owner | My Listings | `features/profile/my_listings_screen.dart`, `features/listing/connected_my_listings_screen.dart` | `/my-listings` | `ConnectedOwnerListingsScreen` | `features/listing/connected_owner_listings_screen.dart` | `/browse/account/listings` | Awni card list with status badges and quick actions | None | Draft, edit, publish, unpublish-to-edit, archive, restore archived listing, ownership verification | None (frontend) |
| Communication | Messages List | `features/messages/messages_screen.dart` | `/messages` | `ConnectedMessagesScreen` | `features/communication/connected_messages_screen.dart` | Tab 2 & `/browse/account/messages` | Awni card list styling in `ConnectedShell` | None | Real conversations, unread state, actor isolation | None (frontend) |
| Communication | Conversation Thread | `features/messages/conversation_screen.dart` | `/conversation/:id` | `ConnectedMessagesScreen(id: ...)` | `features/communication/connected_messages_screen.dart` | `/browse/account/messages/:id` | Awni bubble/composer layout | None | Real messaging, failed-send idempotent retry (single delivery), viewing shortcut | None (frontend) |
| Communication | Viewings | Embedded in messages/inbox | N/A | `ConnectedViewingsScreen` | `features/communication/connected_viewings_screen.dart` | `/browse/account/messages/:id/viewings`, `.../notifications/viewings/:id` | Styled in Awni card/chip tokens | None | Request, confirm, decline, cancel viewings with device-time formatting | None (frontend) |
| Communication | Notifications & Inbox | `features/notifications/notifications_screen.dart`, `inbox_screen.dart` | `/notifications` | `ConnectedInboxScreen` | `features/notifications/connected_inbox_screen.dart` | `/browse/account/notifications` | Awni list cards + unread filter | None | Real inbox items, mark read / mark all read, deep links to viewings/offers/contracts | None (frontend) |
| Rental Journey | Make / Owner / Counter Offer | `features/offer/make_offer_screen.dart`, `owner_offer_screen.dart`, `counter_offer_screen.dart` | `/offer/...` | `ConnectedRentalOffersScreen` | `features/offer/connected_rental_offers_screen.dart` | `/browse/account/offers`, `/browse/account/offers/:id` | Unified connected offer workspace styled in Awni tokens | None | Submit offer, counteroffer, negotiation history, accept/reject/withdraw with idempotency | None (frontend) |
| Rental Journey | Create / Review / Sign / Signed Contract | `features/contract/create_contract_from_listing_screen.dart`, `review_contract_screen.dart`, `sign_contract_screen.dart`, `signed_contract_screen.dart` | `/contract/...` | `ConnectedContractsScreen` + `DemoSigningPanel` | `features/contract/connected_contracts_screen.dart`, `simulated_signing_panel.dart` | `/browse/account/contracts`, `/browse/account/contracts/:id` | Bilingual agreement cards, version diff, explicit simulated-signing disclosure, link to Verify Contract | Independent contracts excluded per approved scope | Accepted-offer agreement creation, versioned revisions, obsolete-approval guard, simulated signing, protected PDF download/save, QR hash | None (frontend) |
| Rental Journey | Verify Contract Code | `features/contract/verify_contract_code_screen.dart` | `/verify-contract` | `VerifyContractCodeScreen(connected: true)` | `features/contract/verify_contract_code_screen.dart` | `/browse/account/verify-contract` | Identical Awni centered card, icon badge, input, and verification result card | None | Calls real `GET /api/v1/agreement-verification/:id`; fails closed unless valid 64-hex SHA-256 is returned | Optional JSON endpoint (see §4) |
| Rental Journey | My Rentals & Tenancy Ops | `features/rentals/rentals_screen.dart` | `/rentals` | `RentalsScreen` + `ConnectedTenancyScreen` | `features/rentals/rentals_screen.dart`, `connected_tenancy_screen.dart` | Tab 1 & `/browse/account/tenancy/:area` | Awni segmented control (Active / Pending / Past) + cards | None | Real active tenancies, offers, contracts, rent/deposit simulated ledgers, inspections, private photos, maintenance, Property History, renewals | None (frontend) |
| Intelligence | Legal Copilot (Bubble + Sheet + Full Screen) | `features/copilot/copilot_bubble.dart` | Overlay + `/copilot` | `CopilotBubbleLayer` + `_CopilotSheet` + `CopilotScreen(actor: ...)` | `features/copilot/copilot_bubble.dart` | Floating bubble on `ConnectedShell` + `/browse/account/copilot` | Identical draggable bubble, conversational chat bubbles, suggestion chips, source cards, dark mode | None | Real `POST /api/v1/legal-copilot/ask`, strict official-domain/PDF citation check, refusal handling, disclosure, actor-switch clearing | None (frontend) |
| Intelligence | Prices / Valuation | `features/valuation/price_estimate_screen.dart` | Tab 3 | `prices.ValuationScreen(actor: ...)` | `features/valuation/price_estimate_screen.dart` | Tab 3 in `ConnectedShell` | Identical Awni layout with full dark-mode support and `ltr(...)` JOD/date isolation | None | Real `GET /api/v1/valuation/areas` & `POST /api/v1/valuation/estimate`, sale estimates, Dawarna neighborhood rent medians, honest `insufficient_data` notice | None (frontend) |
| Profile | Profile Hub | `features/profile/profile_screen.dart` | Tab 4 | `ProfileScreen` | `features/profile/profile_screen.dart` | Tab 4 & `/browse/account` | Preserved Awni grouped tiles + `Verify a contract` tile + dark mode | None | Real user profile, role-gated owner/admin rows, saved listings, saved searches, settings, verification, reports, appeals, logout | None (frontend) |
| Profile | Edit Profile | `features/profile/edit_profile_screen.dart` | `/edit-profile` | `EditProfileScreen` | `features/profile/edit_profile_screen.dart` | `/browse/account/edit` | Preserved Awni form | None | Real profile update persisted to backend | None (frontend) |
| Profile | Saved Listings & Collections | `features/profile/saved_listings_screen.dart` | `/saved-listings` | `ConnectedFavoritesScreen` | `features/listing/public_discovery_screen.dart` | `/browse/account/saved` | Awni card styling + collection selector | None | Real favorites, collections, comparison entry | None (frontend) |
| Profile | Saved Searches | `features/profile/saved_searches_screen.dart` | `/saved-searches` | `ConnectedSavedSearchesScreen` | `features/listing/connected_saved_searches_screen.dart` | `/browse/account/searches` | Awni list cards + apply-search handoff | Area/spec predicates cannot be saved until backend supports them | Real saved-search list, run search, delete | Optional backend saved-search area/spec support (see §4) |
| Profile | Settings | `features/profile/settings_screen.dart` | `/settings` | `SettingsScreen(connected: true)` | `features/profile/settings_screen.dart` | `/browse/account/settings` | Identical Awni `InfoCard` switches + About rows + dark mode | Fixture-only unbacked toggles removed (no fake persistence) | Real `PrivateInboxRepository.getPreferences()` / `savePreferences(...)` (`viewingReminders`, `savedSearchAlerts`, `paymentDueReminders` + master switch) | None (frontend) |
| Verification | Identity / Ownership Simulation | `features/verify/verify_identity_screen.dart`, `identity_simulated_screen.dart` | `/verify-identity` | `IdentityDemoScreen` + `ConnectedAccountScreen` verification panel | `features/verify/identity_simulated_screen.dart`, `features/auth/connected_account_screen.dart` | `/browse/account/identity` (debug flag) & `/browse/account` | Awni verification card with explicit simulation disclosure | None | Real simulated identity & ownership submission/status | None (frontend) |
| Admin | Admin Dashboard & Moderation | `features/admin/admin_home_screen.dart` | `/admin` | `ConnectedAdminScreen` | `features/admin/connected_admin_screen.dart` | `/browse/account/admin` | Awni cards + tabs + dark mode + 320px/200% Arabic safe | None | Real staff queues: identity/ownership review, reports, moderation, appeals, False Listings Detection exact-photo signals | None (frontend) |

---

## 3. Restoration Summary

### Original Screens Fully Restored in Connected Operation
- **Welcome & Role Selection** (`WelcomeScreen(connected: true)` + `BrandRevealScreen`)
- **Full-Screen Advanced Filters** (`SearchFiltersScreen.connected` at `/browse/filters`)
- **Floating Draggable Copilot Bubble, Sheet & Full-Screen Conversational Chat** (`CopilotBubbleLayer`, `_CopilotSheet`, `CopilotScreen` at `/browse/account/copilot`)
- **Prices / Valuation Tab** (`price_estimate_screen.dart` mounted on Tab 3 in `ConnectedShell`)
- **Settings Screen** (`SettingsScreen(connected: true)` at `/browse/account/settings`)
- **Contract Verification Screen** (`VerifyContractCodeScreen(connected: true)` at `/browse/account/verify-contract`, reachable from Profile and signed `DemoSigningPanel`)
- **Profile, Edit Profile, Admin Login, Rentals Shell, Property Gallery, and Floating Glass Navigation Shell**

### Original Screens Adapted for Real Backend Requirements
- **Search Filters (`SearchFiltersScreen.connected`)**: Keeps Awni's full visual layout while adding real Natural-Language filter suggestion, Purpose chips (`All`/`Rent`/`Sale`), City/Neighborhood inputs, exact 3-decimal JOD min/max fields, and omitting the fixture-only `Lease term` chips because `GET /api/v1/properties` has no `leaseMonths` query parameter.
- **Settings (`SettingsScreen(connected: true)`)**: Preserves Awni's exact `InfoCard` layout and switch design while binding switches strictly to real persisted `InboxPreferences` (`viewingReminders`, `savedSearchAlerts`, `paymentDueReminders` + master switch) instead of local-only toggles.
- **Map (`ListingAreaMap` + `ListingsMapView`)**: Preserves approximate location privacy and provides an honest interactive approximate Jordan map fallback whenever `AJERNI_NATIVE_MAP=true` / `MAPS_API_KEY` are not supplied.
- **Authentication, Offers, Messaging, Contracts, Tenancy & Admin**: Connected workflows (`MarketLoginScreen`, `ConnectedMessagesScreen`, `ConnectedRentalOffersScreen`, `ConnectedContractsScreen`, `ConnectedTenancyScreen`, `ConnectedAdminScreen`) preserve all Marwan backend business rules, idempotent retries, participant/role isolation, exact 3-decimal JOD, and explicit simulation labels inside Awni's visual language.

---

## 4. Exact Backend Dependencies Requested from Codex

No frontend blocker prevented completing this restoration, but the following optional backend/config improvements are recorded cleanly for Codex:

1. **Structured JSON Contract Verification Endpoint (Recommended):**
   - Current behavior: `VerifyContractCodeScreen(connected: true)` calls `GET /api/v1/agreement-verification/:id`, which returns HTML, and extracts the 64-hex SHA-256 digest fail-closed.
   - Requested interface: `GET /api/v1/agreement-verification/:id` honoring `Accept: application/json` (or `GET /api/v1/agreement-verification/:id/json`) returning:
     ```json
     {
       "verified": true,
       "contractId": "uuid",
       "sha256": "<64-hex>",
       "versionNumber": 2,
       "status": "signed",
       "signedAt": "2026-12-22T00:00:00Z",
       "simulated": true
     }
     ```
2. **Optional Lease-Term Filter Predicate:**
   - If Marwan wants Awni's `6 / 12 / 24 months` lease-term chips enabled in connected `SearchFiltersScreen`, add optional `leaseMonths?: number` validation/filtering to `GET /api/v1/properties`. Until then, the chips remain intentionally hidden in connected mode so no filter is silently ignored.
3. **Optional Saved-Search Area & Specification Predicates:**
   - `public_discovery_screen.dart` currently disables saving a search when area/radius filters are active because `POST /api/v1/saved-searches` only persists city, purpose, and price range. Extend saved-search schema if area/spec persistence is desired.
4. **Optional Native Street Map Tiles:**
   - `android/local.properties` currently has no `MAPS_API_KEY`. Supplying an authorized key and building with `--dart-define=AJERNI_NATIVE_MAP=true` immediately activates `ListingsMapView` (Google Maps price pills + `Search this map area`) with zero additional code changes.

---

## 5. Verification Results (Executed on `ef593f1`)

| Check | Command | Outcome | Counts / Details |
|---|---|---|---|
| Patch hygiene | `git diff --check` | **PASS** | 0 whitespace/conflict issues |
| Restored screens unit/widget suite | `flutter test --no-pub test/connected_marketplace_flows_test.dart` | **PASS** | **5 / 5 passed**, 0 failed |
| Full mobile verification | `node tool/verify.mjs mobile` (`flutter-3.41.9`) | **PASS** | `flutter analyze --no-pub --no-fatal-infos lib test tool`: **0 issues**; `flutter test --no-pub`: **253 passed**, 0 failed, 12 service-gated skips |
| Android debug APK build | `node tool/verify.mjs android` (`flutter-3.41.9`) | **PASS** | Built `build\app\outputs\flutter-apk\app-debug.apk` (`234,000,380` bytes), SHA-256: `325E95E430DAD52BF4045D333B7DFC3555B41BE1416BB0DE43197A00B8C67D74` |
| Connected `demo-android` APK | `node tool/verify.mjs demo-android` | **BLOCKED (env)** | Local Docker Desktop engine was stopped during this run (`Docker is not ready`); rerun once Docker + local Supabase stack are started |
| Translation key audit | PowerShell audit of all `context.t(...)` literals in modified files against `translations_en.dart` & `translations_ar.dart` | **PASS** | 0 missing EN/AR keys (caught and fixed 5 keys: `listingQueryHint`→`listingQueryText`, `mapChooseCenter`→`mapChooseRadiusCenter`, `inboxPref*`→`inboxViewingReminders`/`inboxSavedSearchAlerts`/`inboxPaymentDueReminders`) |

---

## 6. Visual Verification & Screenshot Evidence

All screenshots are real Flutter-rendered PNGs stored privately (Git-ignored) under:
`C:\Users\user\Desktop\marwan-workplace (github)\ajerni\ajerni documents\V3 Overhaul\11 Screenshots\Awni Final Integration\`

Rendered with `DM Sans`, `IBM Plex Sans Arabic`, and `MaterialIcons-Regular.otf` from pinned `flutter-3.41.9`:
- **`01 Original Awni/`**: `admin.png`, `copilot.png`, `filters.png`, `login.png`, `profile.png`, `rentals.png`, `settings.png`, `verify_contract.png`, `welcome.png`
- **`02 Integrated/`**: `admin.png`, `copilot.png`, `discovery.png`, `filters.png`, `login.png`, `owner_home.png`, `prices.png`, `profile.png`, `rentals.png`, `settings.png`, `verify_contract.png`, `welcome.png`
- **`03 Side By Side/`**: `admin.png`, `copilot.png`, `filters.png`, `login.png`, `profile.png`, `rentals.png`, `settings.png`, `verify_contract.png`, `welcome.png`
- **`04 Arabic/`**: `copilot_ar.png`, `filters_ar.png`, `login_ar.png`, `prices_ar.png`, `profile_ar.png`, `rentals_ar.png`, `settings_ar.png`, `verify_contract_ar.png`, `welcome_ar.png`
- **`05 Dark Mode/`**: `admin_dark.png`, `copilot_dark.png`, `filters_dark.png`, `login_dark.png`, `prices_dark.png`, `profile_dark.png`, `rentals_dark.png`, `settings_dark.png`, `verify_contract_dark.png`
- **`06 Accessibility/`**: `copilot_keyboard_open.png`, `discovery_large_840.png`, `filters_320_200_en.png`, `prices_error_state.png`, `profile_320_200_ar.png`, `rentals_320_200_ar_dark.png`, `settings_320_200_ar.png`

### Defects Caught & Fixed via Visual Inspection
1. Fixed a `0.334px` `RenderFlex` overflow on `SearchFiltersScreen` Price Range & Size header rows by switching `Row` to `Wrap(alignment: WrapAlignment.spaceBetween)`.
2. Caught and replaced 5 raw translation key names in `settings_screen.dart` and `search_filters_screen.dart` and verified zero raw keys in both `03 Side By Side\settings.png`, `04 Arabic\settings_ar.png`, `03 Side By Side\filters.png`, and `06 Accessibility\filters_320_200_en.png`.

---

## 7. Known Limitations & Outstanding Visual Differences

- **Monospace font in Flutter widget-test PNG captures**: `VerifyContractCodeScreen` renders the 64-hex SHA-256 digest with `fontFamily: 'monospace'`, which uses Android's system Roboto Mono on real devices/emulators (appears as fallback blocks only in headless widget-test PNG renders where system monospace isn't bundled).
- **Native Map Tiles**: Street map tiles require an authorized `MAPS_API_KEY` and `AJERNI_NATIVE_MAP=true`; without them, the approximate Jordan map is used honestly with full privacy preservation.
- **Physical Device & Connected Rehearsal**: Marwan owns physical-device inspection; Codex owns backend/auth/role verification, connected integration verification against local Docker Supabase, and final PR #122 review/merge.

---

## 8. GitHub Check Status (PR #122)

Pushed to `origin/feat/76-connected-design-integration` for PR #122 (`https://github.com/marwan-workspace/ajerni/pull/122`). Live hosted check results are reported in the final PR comment and response after watching `gh pr checks 122`.
