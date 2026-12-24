# Marwan's connected features — porting reference

**Historical port inventory at #121.** The status table below describes the original standalone port. For the combined connected design, see [PR #122 integration evidence](docs/engineering/pr121-ci-recovery.md).

Reference for re-adding the backend-backed ("connected") features that Marwan built into Awni's **original frontend** (the fixture/mock screens: `features/auth/welcome_screen.dart`, `auth/login_screen.dart`, `home/home_screen.dart`, `profile/profile_screen.dart`, `rentals/rentals_screen.dart`, `contract/*`, `offer/*`, `core/widgets/app_shell.dart`, `core/router/fixture_router.dart`).

Snapshot: `main` after merging `origin/dev` at `a6d10d6` (PR #120), 19 December 2026. Sources: [endpoint inventory](docs/api/endpoint-inventory.md) (133 operations, 24 groups), [permission matrix](docs/api/endpoint-permission-matrix.md), [migration index](docs/database/migration-index.md), [feature status](docs/engineering/feature-status-matrix.md), plus the code paths cited below. Line numbers are hints and drift.

---

## Round 2: Marwan's `dev` at `68ca9e9` (24 December 2026)

Branch `feat/awni-frontend-on-dev` = Marwan's `dev` backend/docs/android + Awni's frontend from `e42c32e`. Marwan's connected UI was again layered over Awni's screens, so the frontend was restored and his work is ported feature by feature. Read his versions with `git show origin/dev:<path>`. His repositories are reusable as-is; the screens are reference for behaviour only.

| # | Feature in `dev` | Port from (`origin/dev`) | Status |
| - | - | - | - |
| R1 | Viewing appointments (§17) | `lib/src/features/communication/connected_viewings_screen.dart`, `data/repositories/listing_viewings_repository.dart` | ✅ Ported |
| R2 | Rental offers: create/counter/accept/reject/withdraw (§18) | `features/offer/connected_rental_offers_screen.dart`, `data/repositories/rental_offers_repository.dart` | ✅ Ported |
| R3 | Contracts, revisions, approvals (§19) | `features/contract/connected_contracts_screen.dart`, `contract_revision_editor.dart`, `data/repositories/contract_review_repository.dart` | ✅ Ported |
| R4 | Simulated signing, PDF, QR verify incl. camera scanner (§20) | `features/contract/simulated_signing_panel.dart`, `agreement_qr_scanner_screen.dart`, `agreement_preview_panel.dart`, `data/repositories/agreement_verifier.dart` (needs `mobile_scanner`, `flutter_file_dialog`) | ✅ Ported |
| R5 | Lease renewal (§21) | `features/contract/lease_renewal_panel.dart` | ✅ Ported |
| R6 | Property history (§22) | `features/contract/property_history_screen.dart` | ✅ Ported |
| R7 | Tenancy: inspections, maintenance, rent and deposit ledgers (§23) | `features/rentals/connected_*`, `tenancy_forms.dart`, `simulated_*_receipt.dart`, `data/repositories/tenancy_repository.dart`, `deposit_ledger_repository.dart`, `inspection_photos_repository.dart`, `maintenance_*_repository.dart` | ✅ Ported |
| R8 | Moderation: listing reports, appeals, conversation reports, false-listing signals, shared gallery review (§25–27) | `features/moderation/*`, `features/admin/connected_admin_screen.dart`, `features/communication/connected_conversation_reports.dart`, `features/listing/connected_listing_reports.dart` | ✅ Ported |
| R9 | Simulated ownership verification (§14) | inside `features/listing/connected_owner_listings_screen.dart` | ✅ Ported |
| R10 | Natural-language search, Jordanian phrasing, spoken room counts (§6) | `features/listing/listing_search_interpreter.dart`, `public_discovery_screen.dart` | ✅ Ported |
| R11 | Listing comparison (§9) | `features/listing/listing_comparison_screen.dart` | ✅ Ported |
| R12 | Favorite collections (§10) | `features/auth/favorite_collections_screen.dart`, `data/repositories/favorite_collections_repository.dart` | ✅ Ported |
| R13 | Push notifications (optional Firebase) + settings card | `core/notifications/*`, `features/notifications/push_settings_card.dart`, `data/repositories/push_device_repository.dart` (needs `firebase_*`, `flutter_local_notifications`) | ✅ Ported (one switch in Settings; tapping opens the page it is about). Off until a Firebase project is set up, so real delivery is untested |
| R14 | Private profile details (phone, etc.) | `features/profile/edit_profile_screen.dart`, `GET/PUT /profiles/me/details` | ✅ Ported |
| R15 | Theme switcher (dark mode), logout confirmation | `core/theme/theme_controller.dart`, `features/profile/settings_screen.dart` | ⚠️ Partial: logout confirmation ported; dark mode left out so the light design stays unchanged |
| R16 | Unified customer sign-in, staff routing, password confirmation | `features/auth/connected_account_screen.dart`, `market_login_screen.dart` | ✅ Ported |
| R17 | Map upgrades: area map, neighborhood labels | `features/listing/listing_area_map.dart`, `features/home/listings_map_view.dart` | ✅ Ported to the original Google map: homes group when zoomed out, and "Search this area" keeps the homes on screen. The offline area map is left out |
| R20 | Browsing without an account | `core/widgets/members_only.dart`, `core/router/app_router.dart` | ✅ Ported (homes, details, filters and map are open; private pages ask to log in) |
| R21 | Exact rents to the fils (§32) | `data/repositories/jod.dart` | ✅ Ported (listing rents are no longer rounded; whole dinars look the same) |
| R18 | Valuation: rent comparables, bilingual asking ranges, open sale model | `features/valuation/valuation_screen.dart`, `rent_comparables.dart`, `features/listing/listing_prices.dart` | ✅ Ported (sale + rent checked on emulator, EN + AR; comparables panel needs private data) |
| R19 | Copilot: asks for rental context, source-backed wording | `features/copilot/copilot_bubble.dart` | ✅ Ported |

Already fixed on restore: identity verification now calls the renamed `/identity-checks` route (was `/demo-identity`). Other renamed routes (`/ownership-checks`, `/sample-copilot`, `.../document`, `.../signing`, `.../renewal-draft`, `/agreement-verification`) are not called by the restored frontend yet; use the new names when porting.

---

## Porting status (checked against the code, 21 December 2026)

| # | Feature | Status |
| - | - | - |
| 2 | Accounts: sign-in, session restore, refresh | ✅ Done |
| 3 | Email-code registration / password recovery | ✅ Done |
| 4 | Profile provisioning and rename | ✅ Done |
| 5 | Public discovery browse, filters, quick filters, featured | ✅ Done |
| 6 | Natural-language search interpreter | ✅ Ported |
| 7 | Map view, radius, "search this map area" | ✅ Done |
| 8 | Listing detail, gallery and cover photos | ✅ Done |
| 9 | Listing comparison | ✅ Ported |
| 10 | Favorites | ✅ Done, including collections |
| 11 | Saved searches and alerts | ✅ Done |
| 12 | Owner listings: drafts, specs, publish/archive/mark rented/**unpublish** | ✅ Done |
| 13 | Listing photo upload: quarantine, finalize, caption, order, delete | ✅ Done |
| 14 | Simulated ownership verification | ✅ Ported |
| 15 | Simulated identity verification | ✅ Done |
| 16 | Messages / conversations | ✅ Done — real tenant↔owner messaging, replaced the old mock notifications feed |
| 17 | Viewing appointments | ✅ Ported |
| 18 | Rental offers: create, counter, accept, reject, withdraw | ✅ Ported |
| 19 | Contracts from accepted offer, revisions, reviews/approvals | ✅ Ported |
| 20 | Simulation signing, simulation PDF, QR verification, tenancy activation | ✅ Ported |
| 21 | Lease renewal | ✅ Ported |
| 22 | Property history | ✅ Ported |
| 23 | Tenancy: inspections, maintenance, rent ledger, deposit ledger | ✅ Ported |
| 24 | Notifications inbox and preferences | ✅ Done — preferences moved behind a gear icon this round |
| 25 | Listing reports, moderation queue, appeals | ✅ Ported |
| 26 | Conversation (account/message) reports | ✅ Ported |
| 27 | False-listing signals | ✅ Ported |
| 28 | Amman apartment prices / valuation | ✅ Done |
| 29 | Jordan rental legal copilot + fictional source demo | ✅ Done |

Next up per the suggested order in §35: **§16–17 (viewings)** then **§18 (offers)**, since messaging (§16) is already connected and viewings/offers are the next dependency-ordered gap before contracts (§19–20) can be ported.

---

## 0. Architecture overview

```
Flutter app ──HTTPS/JSON──► NestJS/Fastify API  /api/v1/*        (backend/src/**)
     │                          │  SupabaseAuthGuard verifies the user JWT
     │                          ▼
     │                     Supabase PostgreSQL: RLS + SECURITY DEFINER RPCs
     │                     (supabase/migrations/*, private schema ajerni_internal)
     └──HTTPS──► Supabase Auth  /auth/v1/*   (sign-in, refresh, signup/recover OTP)
     └──HTTPS──► Supabase Storage /storage/v1/object/<quarantine bucket>/...  (photo bytes)
```

* **Authorization is enforced in PostgreSQL.** The API forwards the caller's JWT, and RPCs check `auth.uid()` (participants, owners, assigned reviewers). Flutter role checks such as `profile.isLessor` only hide UI.
* **Every private GET** returns `Cache-Control: no-store`. **21 write operations** require an `Idempotency-Key` header. Flutter generates it with `newConnectedCommandKey()` (`lib/src/data/repositories/connected_api.dart`) and reuses the same key when retrying the same command.
* **Money** crosses HTTP as decimal strings with up to 3 fractional digits (fils), e.g. `{"amount":"363.250","currency":"JOD"}`. See §32.
* **Public routes (no token):** `GET /properties`, `GET /properties/{id}`, `GET /properties/{propertyId}/photos[/{photoId}/content]`, `GET /health`, `GET /health/ready`, `GET /demo-agreement-verification/{id}`.

### Flutter plumbing every feature reuses

| Piece | File | Purpose |
| --- | --- | --- |
| `connectedApiUrlProvider` (`AJERNI_API_BASE_URL`) | `lib/src/data/repositories/connected_api.dart:106` | API base URL. Empty means fixture mode. |
| `ConnectedApi.send(method, path, {query, token, publicKey, commandKey, body, upload})` | `connected_api.dart:35` | HTTP client with a 10 s total deadline, no redirects, and `Idempotency-Key` support. HTTP is only allowed for `localhost` / `127.0.0.1` / `10.0.2.2` in debug builds. |
| `readApiObject(response)` / `ConnectedApiException(status)` | `connected_api.dart:96` | Throws on non-2xx and decodes a JSON object. |
| `connectedAuthConfigProvider` (`AJERNI_AUTH_URL`, `AJERNI_SUPABASE_PUBLIC_KEY`) | `connected_account_repository.dart:46` | Accounts are enabled only when the key is `sb_publishable_…` or an anon JWT. |
| `ConnectedAccountRepository.sendAuthenticated(...)` | `connected_account_repository.dart:234` | Adds the bearer token, refreshes it within 30 s of expiry, and treats a 401 as sign-out. A generation counter rejects late responses from an earlier session. |
| `connectedAccountProvider` / `ConnectedAccountController` | `features/auth/connected_account_screen.dart:33-121` | App-wide signed-in state (`ConnectedAccount(profile)`): `signIn`, `restore`, `signOut`, `provision`, `rename`, `favorites`, `setFavorite`, **`runAuthenticated(action)`**. Wrap every private call in `runAuthenticated`: it signs out on 401 and discards responses from a previous session. |
| `connectedSessionRestoreProvider` | `connected_account_screen.dart:38` | Restores the session once at startup. Watched in `app.dart`. |
| `DeviceSessionVault` | `connected_session_vault.dart` | Stores **only the refresh token** in `flutter_secure_storage`, keyed by auth origin + API URL. |
| Router switch | `core/router/app_router.dart` | If `AJERNI_API_BASE_URL` is set, uses the connected router (`/browse/...`). Otherwise uses `fixtureRouter` (debug + `AJERNI_FIXTURES`) or the "configuration unavailable" screen. |

**Porting pattern.** Keep your original screens and widgets. Replace the `Mock*Repository` calls with the connected repository provider plus `ref.read(connectedAccountProvider.notifier).runAuthenticated(() => repo.method(...))`. Map the connected DTOs (`PublicListing`, `RentalOffer`, …) to your widgets, or extend `Listing` with a `fromPublic()` adapter.

---

## 1. Running the local stack on Awni's emulator (exact session commands)

Prerequisites: Docker Desktop running, WSL2, Node on PATH, Flutter at `C:\flutter\src\flutter\bin`. `tool/desktop.ps1` builds a broken PATH when `.ajerni-tools` contains a single folder, so set PATH explicitly in each new PowerShell window:

```powershell
cd C:\Users\awnia\StudioProjects\ajerni_app
$env:PATH = "C:\Users\awnia\StudioProjects\ajerni_app\.ajerni-tools\supabase-cli-3.5.0;C:\Program Files\Docker\Docker\resources\bin;" + $env:PATH

npm run build --prefix backend
node backend/scripts/local.mjs start        # starts/reuses Supabase ajerni-local and applies migrations 001..061
node backend/scripts/local.mjs seed         # 5 synthetic users + [Demo] listings
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership   # keep this window open
```

* Health check: `Invoke-RestMethod http://127.0.0.1:3000/api/v1/health`
* Publishable key: `supabase status --workdir .ajerni-local-supabase` → "Publishable".
* Synthetic logins (owner, renter, outsider, reviewer, appeal) are in **`.ajerni-local-supabase/gp1-fixture-users.json`**, which is git-ignored. Do not commit or share it.
* Mailpit (email OTP codes): http://127.0.0.1:54324

Run the app on the emulator (`10.0.2.2` is the emulator's alias for the host):

```powershell
flutter run -d emulator-5554 `
  --dart-define=AJERNI_API_BASE_URL=http://10.0.2.2:3000/api/v1 `
  --dart-define=AJERNI_AUTH_URL=http://10.0.2.2:54321 `
  --dart-define=AJERNI_SUPABASE_PUBLIC_KEY=<publishable key from supabase status> `
  --dart-define=AJERNI_DEMO_SIGNING=true `
  --dart-define=AJERNI_EMAIL_CODES_ENABLED=true
# optional, to see the identity/ownership simulation tiles:
#  --dart-define=AJERNI_DEMO_IDENTITY=true --dart-define=AJERNI_DEMO_OWNERSHIP=true
```

`node backend/scripts/local.mjs android-config` prints the same defines (see `local.mjs:246-252`).

### Simulation / simulation flags

| Flag | Where | Effect |
| --- | --- | --- |
| `--with-demo-signing` → `AJERNI_LOCAL_DEMO_SIGNING=true` | API (`backend/src/supabase/local-simulated.ts`) | Enables `/demo-signing/*`, `/demo-document/*`, `/demo-agreement-verification/*`, simulation tenancy activation and renewal draft. Requires `AJERNI_LOCAL_SUPABASE=true` and `NODE_ENV=development`. |
| `--with-demo-identity` → `AJERNI_LOCAL_DEMO_IDENTITY` | API | Enables `/demo-identity/*`. |
| `--with-demo-ownership` → `AJERNI_LOCAL_DEMO_OWNERSHIP` | API | Enables `/demo-ownership/*`. |
| `AJERNI_LOCAL_DEMO_NETWORK`, `AJERNI_DEMO_VERIFICATION_BASE_URL` | API (`contracts/simulated-verification-origin.ts`) | Origin for the QR verify URL. The default is the local API origin, and non-loopback origins must be HTTPS. |
| `GEMINI_API_KEY` (only in ignored `backend/.env`) | API (`legal-copilot/rental-copilot.controller.ts:87`) | Optional ranking for the rental copilot. Without it the copilot runs offline. |
| `AJERNI_DEMO_SIGNING` | Flutter: `demoSigningEnabled = kDebugMode && …` (`features/contract/simulated_signing_panel.dart:12`) | Shows the signing, PDF and activation panels. |
| `AJERNI_DEMO_IDENTITY` | Flutter (`connected_account_screen.dart:550`) | Shows the "Simulated identity" tile. |
| `AJERNI_DEMO_OWNERSHIP` | Flutter: `demoOwnershipEnabled` (`auth/simulated_verification_screen.dart:10`) | Shows the ownership check in the listing editor and the admin queue tile. |
| `AJERNI_EMAIL_CODES_ENABLED` | Flutter: `connectedEmailCodesProvider` (`email_codes_repository.dart:7`) | Shows the Create account and Forgot password flows. |
| `kDebugMode && isLocalSourceDemo(apiUrl)` | Flutter (`auth/sample_source_screen.dart:9`) | Rental copilot and fictional-source tiles appear only in debug builds pointed at `http://localhost`, `127.0.0.1` or `10.0.2.2`. |
| `AJERNI_FIXTURES` | Flutter (`app_router.dart` `fixtureModeProvider`) | Debug-only switch to your original mock router when no API URL is set. |

---

## 2. Accounts: Supabase sign-in, session restore, secure storage, refresh (FR-01)

**User sees:** an email + password sign-in on the Account/Profile tab. The session survives an app restart, and sign-out clears it. All roles use the same sign-in.

**Flutter**
* Screen: `features/auth/connected_account_screen.dart`: `_signInForm`, `_submit()`, `_run(...)`. Error keys: `connectedInvalidCredentials` (400/401), `connectedTryLater` (429), `connectedAccountError`.
* Repo: `ConnectedAccountRepository` (`connected_account_repository.dart:87`)
  * `signIn(email, password)` → `POST {AUTH}/auth/v1/token?grant_type=password` with header `apikey`, then `GET /profiles/me`.
  * `restore()` → reads the refresh token from the vault, then `grant_type=refresh_token`.
  * `signOut()` → `POST {AUTH}/auth/v1/logout` and clears the vault.
  * `_activeSession()` refreshes within 30 s of expiry. Concurrent callers share one `_refreshing` future. A rejected refresh (400/401/403) signs out.
* `ConnectedProfile {id, full_name, role ('tenant'|'lessor'|'admin'), is_verified}`. `isLessor => role == 'lessor'`.
* Guards that matter when porting:
  * The generation counter (`_generation`) prevents a slow response from a previous user's session landing in the new session.
  * `TextInput.finishAutofillContext()` on success.
  * The password is masked again on focus loss and when the app goes to the background (`_maskPassword`, `didChangeAppLifecycleState`).

**Backend:** Supabase Auth (GoTrue) itself, plus `GET /api/v1/profiles/me` (`backend/src/profiles/profiles.controller.ts`). `SupabaseAuthGuard` validates the JWT. Tests: `backend/test/auth-boundaries.e2e-spec.ts` (126 private ops return 401 without a token).

**Port into original:** replace `authControllerProvider.continueAsRole` in `login_screen.dart` with `connectedAccountProvider.notifier.signIn`. Keep your logo/eye/"Forgot password?" layout. Gate `/home` on `connectedAccountProvider` and watch `connectedSessionRestoreProvider` in `app.dart`. Your welcome tenant/owner choice becomes a local preference only, because the backend `role` decides permissions.

---

## 3. Email-code registration and password recovery (FR-01)

**User sees:** "Create account" sends a 6-digit code to the email, the user enters it, then signs in. "Forgot password" sends a recovery code, then the user sets a new password.

**Flutter:** `features/auth/connected_email_codes_screen.dart` (`ConnectedEmailCodesScreen(recovery:, initialEmail:)`). It returns the email to the sign-in form, which shows the snackbar `emailCodesSignInReady`. `EmailCodesRepository` (`email_codes_repository.dart`):
* `register` → `POST /auth/v1/signup`. If the reply contains an access token, it is logged out locally.
* `sendConfirmation` → `/auth/v1/resend`.
* `confirmRegistration` → `/auth/v1/verify {type:signup}`.
* `sendRecovery` → `/auth/v1/recover`.
* `resetPassword` → `/auth/v1/verify {type:recovery}`, then `PUT /auth/v1/user {password}`, then logout with `global` scope on success.

A recovery code is single-use: a failure after it is consumed throws `RecoveryCodeConsumed`.

**Backend:** Supabase Auth only, with local email via Mailpit. Profile creation happens afterwards (§4).

**Port:** link your "Sign up" text and the "Forgot password?" link to `ConnectedEmailCodesScreen` (or restyle it). Only show them when `connectedEmailCodesProvider` is true.

---

## 4. Profile provisioning and rename (FR-01)

**User sees:** on first sign-in with no profile, an "Enter full name → Create profile" form. Afterwards an "Edit profile" expander renames the profile.

**Flutter:**
* `ConnectedAccountController.provision(fullName)` → `PUT /profiles/me {fullName}`.
* `rename(actorId, fullName)` → `PATCH /profiles/me` (`_ConnectedProfileEditor` in `connected_account_screen.dart`).

**Backend:** `profiles.controller.ts` / `profiles.service.ts`, RPCs `provision_my_profile` and `rename_my_profile`. Migrations 011 and 036. Max 150 characters. A new profile gets the role `tenant`. Lessor and admin roles are assigned by seed or admin, not by the app.

**Port:** your `edit_profile_screen.dart` calls `rename`. Show a provisioning step after the first sign-in when `account.profile == null`.

---

## 5. Public discovery browse, filters, quick filters, neighborhoods, featured (FR-07, FR-10)

**User sees:** published listings (guests can browse):
* Filters: city, purpose (rent/sale), price range in JOD, neighborhood, amenities, min bedrooms, min bathrooms, area m² range, property type.
* Quick chips: Rent / Sale / Furnished / Under 400 JOD / Parking.
* A neighborhood chip strip, a featured carousel (first 6 results), paging with "Load more", and a "Save current search" button (signed-in only).

**Flutter**
* Screen: `features/listing/public_discovery_screen.dart` (`PublicDiscoveryScreen`): `_load`, `_draft()`, `_apply()`, `_toggleQuickFilter`, `_selectNeighborhood`, `_featuredCarousel`, `_neighborhoodStrip`, `_advancedFilters`. Cards: `public_listing_card.dart` (`PublicListingCard`, `FeaturedListingCard`, `ListingCardCover`, `ListingFacts`).
* Repo: `PublicListingsRepository.browse(PublicListingQuery, {cursor})` → `GET /properties` and `find(id)` → `GET /properties/{id}` (`public_listings_repository.dart:242`). Provider `publicListingsRepositoryProvider` and `publicListingProvider(id)`.
* `PublicListing` fields: `id, title, city, listingPurpose(rent|sale|both), description, coverPhotoId, monthlyRent{amount,currency}, salePrice{…}, neighborhood, amenities[], mapPin{latitudeE2,longitudeE2}, bedrooms, bathrooms, areaSqm, propertyType`.
* `PublicListingQuery.parameters()` sends:
  * `limit=20, cursor`
  * `city, purpose, minPriceJod, maxPriceJod`
  * `neighborhood, amenities (csv)`
  * `centerLatitudeE2, centerLongitudeE2, radiusKm`
  * `minBedrooms, minBathrooms, minAreaSqm, maxAreaSqm, propertyType`
* Client validation (`isValid`):
  * Price filters require a purpose.
  * Area 10–10000 m², radius 1–100 km.
  * Amenities ∈ `parking, elevator, furnished, balcony, air_conditioning`.
  * Types ∈ `apartment, studio, villa, house, duplex, penthouse, office, commercial`.
* A `_generation` counter discards stale page responses.

**Backend:** `GET /api/v1/properties` (public) in `backend/src/properties/properties.controller.ts` / `properties.service.ts`, DTO `dto/listing-discovery.dto.ts`, public projection `dto/public-property.dto.ts`. RPCs:
* `search_available_properties` (026, 033 bilingual neighborhood keys, 059 fils bounds, 060 bed/bath/area/type predicates).
* `search_listing_cards` (058 adds `coverPhotoId`).

Only `available` listings are returned. The private address is never returned. Tests: `supabase/tests/g6-discovery-search-predicates.sql`, `g6-jod-filter-bounds.sql`.

**Port into original `home_screen.dart`:** keep your header, search pill, filter circle and `_ListingCard`. Swap `listingsProvider` for a `FutureProvider` that calls `browse(query)`. Map `PublicListing` → your card. Map `coverPhotoId` to the image via `ListingCover` (§8). The rating, "Verified title" and "Owner · No commission" badges are fixture-only data with no backend field. Your `search_filters_screen.dart` should build a `PublicListingQuery`.

---

## 6. Natural-language search interpreter (FR-10 / AI-05)

**User sees:** "Search in your own words". The user types e.g. "إيجار في عمّان أقل من ٣٥٠ دينار ومفروشة" and taps **Suggest filters**. The filters fill in and explanation messages appear. Nothing is sent to the server until **Search** is pressed.

**Flutter (on-device, deterministic, no LLM):** `features/listing/listing_search_interpreter.dart`.
* `interpretListingSearch(text)` → `ListingSearchSuggestion` with `purpose, city, neighborhood, min/max, amenities, bedrooms/bathrooms/area/type, issues` and `fillEmpty(current)`.
* Handles Arabic/Persian digits, Arabic dual forms (غرفتين), negation ("not furnished"), ranges and "under/over", foreign currency rejection, and spelled JOD.
* UI: `_naturalLanguageSearch()` and `_suggestFilters()` in `public_discovery_screen.dart`.
* Message keys: `listingQueryAmbiguousCity/Budget/Purpose/Neighborhood`, `listingQueryKeptFilters` (existing filters win), `listingQueryReady`, `listingQueryEmpty`.

**Backend:** none beyond §5. Evidence: `docs/engineering/gp1-intelligence-evaluation.md`.

**Port:** pure Dart, so it can be dropped into your search pill or filters screen and its result applied to your `PublicListingQuery`.

---

## 7. Map view, radius, "Search this map area" (FR-07)

**User sees:**
* A List/Map toggle and an offline Jordan map with grouped pins ("2 listings in this area").
* A radius picker (5–100 km), "Search this map area", and the coverage line "N of M loaded listings have a public map pin".
* Only owner-opted-in, coarsened pins appear. Exact addresses never do.

**Flutter:**
* `features/listing/listing_area_map.dart` (`ListingAreaMap(listings, radius, onSearchViewport)`, `pickListingArea(context, initial:, publicPin:)`). It uses `ListingMapPoint(latitudeE2, longitudeE2)` (hundredths of a degree). Valid area: lat 29.00–33.60, lon 34.80–39.60. A pin is public only when both values are even (`hasPublicPin`).
* Owner side: `features/listing/owner_listing_discovery_screen.dart` (neighborhood, amenities and opt-in pin), via `ListingDiscoveryRepository.read/save` (`listing_discovery_repository.dart:95`) → `GET/PUT /properties/mine/{id}/discovery`.

**Backend:**
* `GET /properties` radius params.
* `GET|PUT /properties/mine/{id}/discovery` (`properties.controller.ts`).
* RPCs `read_owned_listing_discovery`, `set_owned_listing_discovery` and `search_available_properties`. Table `ajerni_internal.listing_discovery` (migration 026).

**Port:** your `_MapPlaceholder` in `home_screen.dart` becomes `ListingAreaMap(listings: items, radius: query.radius, onSearchViewport: (r) => apply(query.copyWith radius))`.

---

## 8. Listing detail, gallery and cover photos (FR-06)

**User sees:** the listing detail with a photo gallery, prices, facts (beds/baths/area/type), amenities and an approximate location. Action buttons: Save, Message owner, Make offer, Report, Compare.

**Flutter:**
* `PublicListingDetailScreen(id)` (end of `public_discovery_screen.dart`), `listing_detail_summary.dart`, `listing_prices.dart`.
* `connected_listing_gallery.dart`: `ListingCover(listingId, photoId)`, `PublicListingGallery`, `OwnerListingGallery`.
* Repo `ListingGalleryRepository` (`listing_gallery_repository.dart:18`), provider `listingGalleryRepositoryProvider`:
  * `list(propertyId, owner:)`
  * `read(...)` → `GET /properties/{id}/photos[/{photoId}/content]` (`image/webp`)

**Backend:**
* `GET /properties/{id}` (public) and the public gallery (`properties/listing-gallery.controller.ts`, `PublicListingGalleryController`).
* RPCs `list_listing_photos`, `read_listing_photo` (024), cover projection (058).
* Drafts and archived photos are never public.

**Port:** your `listing_details_screen.dart` loads `publicListingProvider(id)` and shows `PublicListingGallery(id)` in place of `ListingImagePlaceholder`. Keep your stash-restored local photos only for fixture mode.

---

## 9. Listing comparison

**User sees:** a "Compare" chip on cards (max 3). A bottom action opens a side-by-side table: price, beds, baths, area, type, amenities and city. The selection clears when the account changes.

**Flutter:** `features/listing/listing_comparison_screen.dart`:
* `listingComparisonProvider` (`ListingComparisonSelection` Notifier, max 3)
* `ListingComparisonChip`
* `ListingComparisonAction` (the bottomNavigationBar of discovery)
* `ListingComparisonScreen`

It refetches each id via `publicListingsRepository.find`. Route: `/browse/compare`.

**Backend:** public `GET /properties/{id}` only.

**Port:** add the chip to your `_ListingCard` and a "Compare" button to your home screen. Add route `/compare`.

---

## 10. Favorites and favorite collections (FR-08)

**User sees:** a heart/save button on listings. The "Saved listings" screen has named collections (create/rename/delete), with add/remove per listing.

**Flutter:**
* `ConnectedSaveListingButton` and `ConnectedFavoritesScreen` (`connected_account_screen.dart:625, 998`).
* `_confirmedFavorites` Notifier: the UI shows "saved" only after the server confirms.
* `favorite_collections_screen.dart`.
* Repos:
  * `ConnectedAccountRepository.favorites({cursor})` → `GET /favorites`.
  * `setFavorite(id, saved:)` → `PUT|DELETE /favorites/{id}`.
  * `FavoriteCollectionsRepository` (`favorite_collections_repository.dart`, provider `favoriteCollectionsProvider`):
    * `list({propertyId})` → `GET /favorites/collections`
    * `listings(id)` → `GET /favorites/collections/{id}/listings`
    * `save(id, name)` → `PUT /favorites/collections/{id}`
    * `delete(id)`
    * `setListing(id, listingId, saved)` → `PUT|DELETE /favorites/collections/{id}/listings/{propertyId}`

**Backend:** `properties/property-favorites.controller.ts`.
* RPCs `read_property_favorites`, `save_property_favorite`, `remove_property_favorite` (016).
* `list_favorite_collections`, `save_favorite_collection`, `delete_favorite_collection`, `read_favorite_collection`, `set_favorite_collection_item` (025).
* Self-scoped by `auth.uid()`.

**Port:** your `_FavoriteButton` (currently local `setState`) calls `setFavorite`. The bookmark icon on your profile and home opens `ConnectedFavoritesScreen` or a restyled copy (route `/browse/account/saved`).

---

## 11. Saved searches and alerts (FR-08)

**User sees:** "Save current search" (name dialog). "Saved searches" list with re-run, enable/disable alerts and delete. When alerts are on, new matching listings create inbox notifications.

**Flutter:**
* `connected_saved_searches_screen.dart` (`ConnectedSavedSearchesScreen`, `showSavedSearchForm(context, ref, query)`).
* `SavedSearchesRepository` (`saved_searches_repository.dart`):
  * `list` → `GET /saved-searches`
  * `save(id, name, filters)` → `PUT /saved-searches/{id}`. Only the city/purpose/price filters are saved; area filters (neighborhood/amenities/radius/specs) are blocked from saving.
  * `remove` → DELETE
  * `setAlerts(id, enabled)` → `PUT /saved-searches/{id}/alerts`
* Re-run navigates to `/browse` with `extra: (owner: profileId, filters: query)`.

**Backend:** `saved-searches/saved-searches.controller.ts`. RPCs `read_saved_searches`, `put_saved_search`, `remove_saved_search`, `set_saved_search_alerts`. Trigger `notify_saved_search_match` (020, 021, 057 fils).

**Port:** add "Save search" to your home header or filters screen. Add a "Saved searches" tile to your profile.

---

## 12. Owner listings: drafts, specs editor, publish/archive/mark rented (FR-05)

**User sees (lessor only):**
* "My listings" with status chips (`draft, available, reserved, rented, sold, archived`).
* Create/edit draft fields: title, city, private address, description, purpose, rent/sale price.
* Specs editor: bedrooms, bathrooms, area, type.
* Discovery settings (§7), photos (§13), ownership check (§14).
* Actions: Publish, Archive (draft/available only), Mark rented (reserved only).

**Flutter:**
* `features/listing/connected_owner_listings_screen.dart` (`ConnectedOwnerListingsScreen`, `_detail`, `_editor`, `_LessorPage`). Route `/browse/account/listings`.
* `OwnerListingsRepository` (`owner_listings_repository.dart:91`):
  * `list({cursor,status})` → `GET /properties/mine`
  * `get(id)` → `GET /properties/mine/{id}`
  * `save(OwnerDraft,{id})` → `POST /properties` or `PUT /properties/drafts/{id}`
  * `publish` → `POST /properties/drafts/{id}/publish`
  * `archive` → `POST /properties/mine/{id}/archive`
  * `markRented` → `POST /properties/mine/{id}/mark-rented`
* `OwnerDraft.toJson()` validation:
  * Title ≤ 200, city ≤ 100, address ≤ 500, description ≤ 4000.
  * Rent/sale must parse via `parseJodFils`.
  * `normalizePrice` converts Arabic digits and the Arabic decimal separator `٫`.
* Specs: `ListingDiscoveryRepository.readSpecs/saveSpecs` → `GET|PUT /properties/mine/{id}/specs` (`OwnedListingSpecs`).
* Errors:
  * 403 → `ownerForbidden` ("requires a lessor…").
  * `ownerVerificationRequired` → "Verify your lessor profile before publishing".

**Backend:** `properties.controller.ts` / `properties.service.ts`.
* RPCs `publish_property` (002), `read_owned_properties`, `archive_owned_property` (015), `mark_owned_property_rented` (046), `read_owned_listing_specs` / `set_owned_listing_specs` (061).
* Creating a draft requires the `lessor` role (403 otherwise).
* Tests: `backend/test/owner-listing-specs.e2e-spec.ts`, `test/owner_listing_specs_test.dart`.

**Port:** your `my_listings_screen.dart` and `create_listing_screen.dart` (owner home FAB, edit icon) call `OwnerListingsRepository`. The owner home stat cards in the recording map to `list().items.length` plus pending offers (§19).

---

## 13. Listing photo upload: quarantine, finalize, caption, order, delete (FR-06)

**User sees (lessor):** pick a photo with the native picker. It uploads, gets processed into WebP, then supports caption, reorder, delete and "first photo = cover".

**Flutter:**
* `OwnerListingGallery` (`connected_listing_gallery.dart:210`) with `image_picker`.
* `ListingGalleryRepository.add(propertyId, bytes, contentType)`:
  1. `POST /properties/mine/{id}/photo-uploads` (Idempotency-Key) returns the upload id.
  2. `ConnectedAccountRepository.uploadListingPhoto` uploads the bytes to Supabase Storage `POST /storage/v1/object/listing-photo-quarantine/{propertyId}/{uploadId}.jpg|png` (`x-upsert: false`).
  3. `GET …/photo-uploads/{uploadId}` (receipt).
  4. `PUT /properties/mine/{id}/photos/{uploadId}/finalize` returns `ListingPhoto`.
* `caption` → `PUT …/photos/{photoId}/caption`, `order(ids)` → `PUT …/photos/order`, `remove` → DELETE.

**Backend:**
* `properties/listing-photos.controller.ts` (reserve/receipt) and `listing-gallery.controller.ts` (owner gallery).
* RPCs `reserve_listing_photo`, `listing_photo_receipt` (022), `finish_listing_photo`, `set_listing_photo_caption`, `order_listing_photos`, `delete_listing_photo`, `close_stale_listing_photo_uploads` (024).
* Fingerprints for false-listing signals (053).
* The API re-encodes images (JPEG/PNG in, WebP out). Quarantine buckets are not publicly readable.

**Port:** the "Upload a permitted test photo" step in your `create_listing_screen.dart` calls `ListingGalleryRepository.add`.

---

## 14. Simulated ownership verification (FR-03)

**User sees:**
* Lessor: in the listing editor, "Ownership check" with scenario buttons (`sample_match` etc.) and status (pending/approved/rejected).
* Admin/assigned reviewer: an "Ownership review queue" with approve/reject.

This is fully simulated: no real documents are involved.

**Flutter:** `SimulatedVerificationScreen.ownership(actor, listingId)` and `.ownershipQueue(actor)` (`auth/simulated_verification_screen.dart`). Calls go through `sendAuthenticated` with paths:
* `demo-ownership/listings/{id}` (GET status, POST `{scenario}`)
* `demo-ownership/reviews` (GET queue)
* `demo-ownership/reviews/{id}` (PUT `{decision}`)

Gate: `demoOwnershipEnabled` (`kDebugMode && AJERNI_DEMO_OWNERSHIP`). The queue tile is shown only for `profile.role == 'admin'`.

**Backend:** `properties/simulated-ownership.controller.ts`, requires `--with-demo-ownership`. RPCs `read_demo_ownership`, `submit_demo_ownership`, `list_demo_ownership_queue`, `review_demo_ownership` (048). Reviewers come from `ajerni_internal.ownership_reviewers` (assignment-based, revocable).

**Port:** add a "Verify ownership" row to your owner listing detail when the flag is on.

---

## 15. Simulated identity verification (FR-02)

**User sees:** "Simulated identity" with scenario submission and status. An assigned reviewer gets a queue to approve or reject.

**Flutter:** `SimulatedVerificationScreen.identity(actor)`. Paths: `demo-identity/me` (GET, POST `{scenario}`), `demo-identity/reviews` (GET), `demo-identity/reviews/{id}` (PUT `{decision}`). Gate: `kDebugMode && AJERNI_DEMO_IDENTITY`.

**Backend:** `profiles/simulated-identity.controller.ts`, requires `--with-demo-identity`. RPCs `read_demo_identity`, `submit_demo_identity`, `list_demo_identity_queue`, `review_demo_identity` (047).

**Port:** your existing `verify/verify_identity_screen.dart` (photo ID, selfie, phone UI) can call `POST demo-identity/me {scenario:'sample_match'}` and poll status. Keep the "simulation" wording.

---

## 16. Messages / conversations with safe retry (FR-09)

**User sees:**
* "Message owner" on a listing opens a private thread with property context.
* An inbox list of conversations and a thread with paging.
* If sending fails because the network dropped, the message stays as "retry", and Retry delivers it exactly once.
* A report button on the conversation (§26).

**Flutter:**
* `features/communication/connected_messages_screen.dart` (`ConnectedContactButton`, `ConnectedMessagesScreen(id)`). Routes `/browse/account/messages[/:id]`. It is also the Messages tab.
* `ListingMessagesRepository` (`listing_messages_repository.dart:77`):
  * `open(propertyId)` → `POST /conversations {propertyId}`
  * `list` → `GET /conversations`
  * `get(id)`
  * `messages(id,{cursor})` → `GET /conversations/{id}/messages`
  * `send(id, MessageSubmission)` → `POST /conversations/{id}/messages` with an **Idempotency-Key that is kept for the retry**
* 429 means rate limited.

**Backend:** `messaging/messaging.controller.ts` / `messaging.service.ts`. RPCs `open_listing_conversation` and `send_listing_message` (004, 038 rate limit). Notification trigger `notify_listing_message` (008). Only participants (inquirer and owner) can read.

**Port:** wire your Messages tab (`notifications_screen.dart` branch in `fixture_router`) to `ConnectedMessagesScreen` or a restyled list. Your "Message owner" button calls `ConnectedContactButton` logic.

---

## 17. Viewing appointments (FR-09)

**User sees:** from a conversation, request a viewing (date/time + note). The owner confirms or declines. Either side can cancel. Reminders go to the inbox.

**Flutter:**
* `communication/connected_viewings_screen.dart` (`ConnectedViewingsScreen(conversationId:|viewingId:)`). Routes `/browse/account/messages/:id/viewings`, `/browse/account/notifications/viewings/:id`.
* `ListingViewingsRepository` (`listing_viewings_repository.dart:61`):
  * `request(ViewingSubmission)` → `POST /viewings` (Idempotency-Key)
  * `list(conversationId)` → `GET /viewings/conversation/{id}`
  * `get(id)`
  * `decide(id, ViewingAction)` → `POST /viewings/{id}/{confirm|decline|cancel}`

**Backend:** `viewings/viewings.controller.ts`. RPCs `request_listing_viewing` and `decide_listing_viewing` (005), `dispatch_viewing_reminders` (012). The listing must be available (015).

**Port:** add "Request a viewing" to your listing details or thread screen.

---

## 18. Rental offers: create, counter, accept, reject, withdraw (FR-13)

**User sees:**
* A renter makes an offer (monthly rent JOD, start date, optional end date, note).
* The owner can accept, reject or counter. Counters alternate, and each revision is numbered.
* The renter can withdraw while the offer is open.
* An "outcome uncertain" retry keeps the same revision and key.

**Flutter:**
* `features/offer/connected_rental_offers_screen.dart` (`ConnectedOfferButton`, `ConnectedRentalOffersScreen(id)`). Routes `/browse/account/offers[/:id]`.
* `RentalOffersRepository` (`rental_offers_repository.dart:140`):
  * `list` → `GET /offers`, `get(id)` → `GET /offers/{id}`
  * `send(RentalOfferCommand)`:
    * `.create(propertyId, terms)` → `POST /offers`
    * `.counter(id, revision, terms)` → `POST /offers/{id}/counter {expectedRevision,…}`
    * `.decide(id, revision, accept|reject|withdraw)` → `POST /offers/{id}/{action} {expectedRevision}`
  * Each command owns its Idempotency-Key.
* Model:
  * `RentalOffer {id, bidderId, lessorId, status(pending|countered|accepted|rejected|cancelled), revision, acceptedRevision, revisions[]}`
  * `RentalOfferRevision {revision, proposerId, monthlyRentJod, startsOn, endsOn, notes}`
  * `mayRespond(actor)` (open, participant, not the last proposer) and `mayWithdraw(actor)` (open, bidder).
* `RentalOfferTerms.toJson()` requires rent > 0 (fils), end date after start, notes ≤ 2000.

**Backend:** `offers/offers.controller.ts` / `offers.service.ts`. RPC `write_rental_offer` (003, 057). Tables `rental_offers`, `offer_revisions`, `offer_events`. Trigger `notify_offer_event`. A 409 means the revision is stale.

**Port:** your `make_offer_screen.dart`, `owner_offer_screen.dart` and `counter_offer_screen.dart` map one-to-one onto `create`, `decide` and `counter`. Your `rentals_screen.dart` "Offers" tab uses `list()`.

---

## 19. Contracts from accepted offer, revisions, reviews/approvals (FR-14, FR-17)

**User sees:**
* After acceptance, "Open agreement draft" creates the contract.
* "My contracts" list and a contract detail with a bilingual preview and the frozen terms.
* Either party can propose a revised version (rent, dates, clauses). The diff is visible.
* Each party approves or rejects the **current** version. An approval of an old version cannot approve changed terms.

**Flutter:**
* `features/contract/connected_contracts_screen.dart` (`OpenAcceptedOfferDraft`, `ConnectedContractsScreen(id)`). Routes `/browse/account/contracts[/:id]`. It is also the "My rentals" tab.
* Supporting widgets: `contract_revision_editor.dart`, `agreement_preview_panel.dart`.
* `ContractReviewRepository` (`contract_review_repository.dart:204`):
  * list → `GET /contracts`, `get(id)` → `GET /contracts/{id}`
  * `openDraft(offerId)` → `POST /contracts/from-offer`
  * `propose(id, terms)` → `POST /contracts/{id}/versions` (Idempotency-Key)
  * `reviews(id, versionId)` → `GET …/versions/{v}/reviews`
  * `record(id, versionId, decision)` → `POST …/reviews`
* Model: `RentalContract {tenantId, lessorId, versions…}`, `includes(actor)`.

**Backend:**
* `contracts/contracts.controller.ts` / `contracts.service.ts`, `contract-reviews.controller.ts`.
* RPCs `draft_contract_from_offer` (006/051), `propose_contract_version` (028/057), `record_contract_version_review` (007).
* `snapshot_rental_agreement_preview` (040), `freeze_agreement_review_copy` (041).

**Port:** your `create_contract_from_listing_screen.dart` should start from an accepted offer (`openDraft`) instead of a listing. Your `review_contract_screen.dart` shows `RentalContract` terms. Keep your Arabic clauses and PDF only as fixture/demo, or render server preview text.

---

## 20. Simulation signing, simulation PDF, QR verification, tenancy activation (FR-18, FR-19, FR-20)

**User sees:**
* After both parties approve the same version, each requests a **simulated signing code**. The code arrives by local Mailpit email and is confirmed in the app.
* Issue the agreement PDF and save it through Android file handling.
* The QR in the PDF opens the verification page, which compares a SHA-256 digest (matches the original, rejects a modified copy).
* The lessor can then **activate** the tenancy (409 if too early).

**Flutter:** `features/contract/simulated_signing_panel.dart` (`DemoSigningPanel`, gate `demoSigningEnabled`). `ContractReviewRepository`:
* `demoSigningStatus` → `GET /contracts/{id}/versions/{v}/demo-signing`
* `requestDemoCode` → `POST …/demo-signing/challenges {digest}`
* `confirmDemoSignature` → `POST …/demo-signing/confirm`
* `issueDemoPdf` → `POST …/demo-document` returns `(id, sha256)`
* `downloadDemoPdf` → `GET …/demo-document/content` (`application/pdf`)
* `activateDemoTenancy` → `POST …/demo-signing/activate`

Saving uses `flutter_file_dialog`.

**Backend:**
* `contracts/simulated-signing.controller.ts`, `simulated-document.controller.ts` (also the public `GET /demo-agreement-verification/{id}` HTML).
* RPCs:
  * `issue_demo_signing_challenge`, `confirm_demo_signing_challenge`, `read_demo_signing_status` (042)
  * `reserve_…`, `issue_…`, `read_…`, `verify_demo_agreement_document` (043)
  * `activate_demo_tenancy`, `prepare_demo_renewal` (051)
* 429 means challenge rate limited. Requires `--with-demo-signing`.

**Port:** your `sign_contract_screen.dart` (code entry) and `signed_contract_screen.dart` (PDF + verify) call these. Your stash `lib/src/core/services/contract_pdf_service.dart` builds a local PDF. In connected mode prefer the server PDF so the QR digest verifies. Your `verify_contract_code_screen.dart` maps to the public verify URL.

---

## 21. Lease renewal (FR-20)

**User sees:** on an active contract, the renewal state shows the window and current proposal. Either party proposes new terms, and the other agrees or declines. Once agreed, "Prepare successor draft" opens a new contract version flow. Expiry reminders appear in the inbox.

**Flutter:** `features/contract/lease_renewal_panel.dart`. `ContractReviewRepository`:
* `renewal(id)` → `GET /contracts/{id}/renewal`
* `proposeRenewal(id, …)` → `POST …/renewal` (Idempotency-Key)
* `respondToRenewal(id, proposal, agree)` → `PUT …/renewal/{proposal}`
* `prepareDemoRenewal(id, proposal)` → `POST …/renewal/{proposal}/demo-draft`, only when `demoSigningEnabled`

**Backend:** `contracts.controller.ts`. RPCs `read_lease_renewal`, `propose_lease_renewal`, `respond_to_lease_renewal` (045/056/057), `guard_renewal_revision` (052), `dispatch_lease_expiry_reminders` (044).

**Port:** add a "Renew" section to your signed contract or rentals "Active" card.

---

## 22. Property history (FR-25)

**User sees:** a private history (acknowledged inspections and completed repairs) for the participants of a tenancy. Other tenancies are excluded.

**Flutter:** `features/contract/property_history_screen.dart` (`PropertyHistoryScreen`) → `ContractReviewRepository.propertyHistory(id)` → `GET /contracts/{id}/property-history`.

**Backend:** RPC `read_tenancy_property_history` (049). DTO `contracts/dto/property-history.dto.ts`. Test `backend/test/property-history-permissions.e2e-spec.ts`.

**Port:** add a "Property history" button to your contract detail.

---

## 23. Tenancy: inspections, maintenance, rent ledger, deposit ledger (FR-21, FR-23, FR-24)

All four are keyed by `contractId`. Shared screen: `features/rentals/connected_tenancy_screen.dart` (`ConnectedTenancyScreen(area:, contract:, item:)`). Routes `/browse/account/tenancy/:area[?contract=]` and `/:item`. Forms are in `tenancy_forms.dart` (`TenancyForm`). Generic repo: `TenancyRepository` (`tenancy_repository.dart:136`, `TenancyArea.maintenance|rent|inspections` → endpoints `maintenance`, `rent-ledger`, `inspections`):
* `list(area, contractId)`
* `get(area, id)`
* `send(TenancyCommand(area, id:, action:, body:))` (Idempotency-Key)

### 23a. Handover inspections + photos + review
* **User:** submit findings (room, item, condition, note) with photos. The other party acknowledges or disagrees with a note. The comparison view shows move-in against move-out.
* **Flutter:**
  * `connected_inspection_photos.dart`, `connected_inspection_review.dart`, `connected_inspection_comparison.dart`.
  * `InspectionPhotosRepository` (`list`, `read`, `add`, `finish`): reserve via `POST /inspections/{id}/evidence-uploads`, then storage `inspection-evidence-quarantine` (`uploadInspectionPhoto`), then `PUT /inspections/{id}/photos/{photoId}/finalize`.
  * `TenancyRepository.inspectionReview` / `respondToInspection` → `GET|PUT /inspections/{id}/review {decision: acknowledged|disagreed, note}`.
* **Backend:** `inspections/*.controller.ts`.
  * RPCs `submit_handover_inspection` (009), `reserve_inspection_evidence` / `inspection_evidence_receipt` (010)
  * `list/read/finish_inspection_photo` (027), `read_inspection_review` / `respond_to_inspection` (030)

### 23b. Maintenance + photos + coordinator assignment
* **User:** the tenant submits a request (title, description, priority) with photos. Status advances through scheduled, in progress, completed or cancelled, with history. Either party assigns the coordinator (lessor, tenant or unassigned).
* **Flutter:**
  * `connected_maintenance_photos.dart`: `MaintenancePhotosRepository` (`list`, `add` → `POST /maintenance/{id}/photos`, `read`).
  * `connected_maintenance_assignment.dart`: `MaintenanceAssignmentRepository.read/assign` → `GET|PUT /maintenance/{id}/assignment`. Enum `MaintenanceCoordinator {lessor, tenant, unassigned}`.
  * Submit and advance via `TenancyRepository.send` → `POST /maintenance` and `POST /maintenance/{id}/status`.
* **Backend:** `maintenance/*.controller.ts`. RPCs `submit_maintenance_request` / `advance_maintenance_request` (017), photos (032), `list_maintenance_assignments` / `assign_maintenance_coordinator` (034).

### 23c. Simulated rent ledger (CliQ demo, reconcile)
* **User:** the lessor creates a rent charge (JOD, due date). The tenant runs "simulate payment" or "simulate CliQ". The lessor reconciles. A receipt panel shows the exact JOD amount. **No real money moves.**
* **Flutter:** `simulated_rent_receipt.dart`. `TenancyRepository.send`:
  * `POST /rent-ledger`
  * `POST /rent-ledger/{id}/simulate-payment`
  * `POST …/simulate-cliq`
  * `POST …/reconcile`
  * `TenancyItem.rent` requires `mode == 'simulated'`.
* **Backend:** `rent-ledger/rent-ledger.controller.ts`. RPCs `create_rent_charge`, `record_simulated_rent_event` (018), `record_cliq_demo_payment` (035).

### 23d. Simulated deposit ledger
* **User:** record deposit events (held, deduction, refund) and view the balance and receipts. Amounts are integer fils.
* **Flutter:** `connected_deposit_ledger.dart`, `simulated_deposit_receipt.dart`. `DepositLedgerRepository.read(contractId,{before})` → `GET /deposit-ledger/{contractId}` and `record(...)` → `POST /deposit-ledger/{contractId}/events` (Idempotency-Key).
* **Backend:** `rent-ledger/deposit-ledger.controller.ts`. RPCs `read_simulated_deposit`, `record_simulated_deposit` (031).

**Port:** your `rentals_screen.dart` "Active" tab gets per-contract buttons (Inspections, Maintenance, Rent, Deposit) that push `ConnectedTenancyScreen`, or restyled equivalents using `TenancyRepository`.

---

## 24. Notifications inbox and preferences (FR-26)

**User sees:** an inbox covering offer events, messages, viewings and reminders, contract reviews, maintenance, saved-search matches, renewals and lease expiry. Filter to unread only, mark one or all read, and set optional-delivery preferences (e.g. viewing reminders).

**Flutter:** `features/notifications/connected_inbox_screen.dart` (`ConnectedInboxScreen`, `_kindLabel`). Route `/browse/account/notifications`. `PrivateInboxRepository` (`private_inbox_repository.dart:68`):
* `list({unreadOnly, cursor})` → `GET /notifications?unread=`
* `getPreferences` / `savePreferences` → `GET|PUT /notifications/preferences`
* `markAllRead(throughId)` → `POST /notifications/read-all`
* `markRead(id)` → `POST /notifications/{id}/read`

**Backend:** `notifications/notifications.controller.ts`. RPCs `read_notification` (008), `read_my_notification_preferences` / `set_my_notification_preferences` (037), `read_notifications_through` (039). Triggers are spread over 008, 017, 021, 044 and 051.

**Port:** your existing `notifications_screen.dart` (mock `NotificationRepository`) calls `PrivateInboxRepository`. Your bell icon opens it.

---

## 25. Listing reports, moderation queue, appeals (FR-04, FR-27)

**User sees:**
* Any signed-in user reports a listing (reason + details) and sees "My listing reports".
* The affected owner can appeal a decision.
* An assigned reviewer gets a moderation queue (decide). An **independent** appeal reviewer decides appeals. Conflict-of-interest and revoked-reviewer requests are denied.

**Flutter:**
* `connected_listing_reports.dart` (`ConnectedReportListingButton`, `ConnectedListingReportsTile`).
* `ListingReportsRepository`:
  * `listMine` → `GET /listing-reports`
  * `submit` → `POST /listing-reports` (Idempotency-Key)
  * `appeal(id)` → `GET /listing-reports/{id}/appeal`
  * `submitAppeal(id, grounds)` → `PUT …/appeal`
* `moderation/listing_moderation_screen.dart` (`ListingModerationTile`, shown only if `hasAccess()`).
* `ListingModerationRepository`:
  * `hasAccess` → `GET /moderation/listing-reports/access`
  * queue → `GET /moderation/listing-reports`
  * `decide` → `POST /moderation/listing-reports/{id}/decision`
  * Appeals: `GET /moderation/listing-report-appeals`, `POST …/{reportId}/decision`

**Backend:** `listing-reports/listing-reports.controller.ts`, `listing-report-appeals.controller.ts`. RPCs `submit_listing_report`, `list_listing_report_queue`, `decide_listing_report` (013), appeal RPCs (014), `has_listing_moderation_access` (023). Reviewer assignments live in `ajerni_internal.listing_report_reviewers`.

**Port:** add a report button to your listing details. Your `admin/admin_home_screen.dart` (mock `AdminRepository`) becomes the moderation queue, gated by `hasAccess()` instead of the dev admin login.

---

## 26. Conversation (account/message) reports (FR-04)

**User sees:** report a conversation or account from the thread, plus "Account and message reports" listing your own reports. Assigned reviewers get a queue with decision and rationale.

**Flutter:** `communication/connected_conversation_reports.dart` (`openConversationReport(...)`, `ConversationReportsScreen(actor)`). `ConversationReportsRepository`:
* `submit` → `POST /conversation-reports` (Idempotency-Key)
* `mayReview` → `GET /conversation-reports/review-access`
* `list` → `GET /conversation-reports` or `/queue`
* `decide(id, decision, rationale)` → `PUT /conversation-reports/queue/{id}`

**Backend:** `conversation-reports/*.controller.ts`. RPCs `submit_conversation_report`, `has_conversation_report_review_access`, `list_conversation_reports`, `decide_conversation_report` (029).

---

## 27. False-listing signals (AI-01)

**User sees (staff only):** a list of listings that share exact photo fingerprints with others, as a review aid. Nothing changes visibility automatically.

**Flutter:** `moderation/false_listing_signals_screen.dart` → `ListingModerationRepository.falseListingSignals()` → `GET /moderation/listing-reports/false-listing-signals`.

**Backend:** RPC `list_false_listing_signals` (050, 053 fingerprints). See `docs/engineering/g3-false-listings-detection.md`.

---

## 28. Amman apartment prices / valuation (FR-11, AI-04)

**User sees:** the "Amman apartment prices" tile. Choose a mode (reference median / sale model / rent model when available), neighborhood, bedrooms, and for model modes area m² and condition. The result is a JOD estimate or interval, or "insufficient data", with attribution to the Dawarna Rent Index (CC BY 4.0).

**Flutter:** `features/valuation/valuation_screen.dart` (`ValuationScreen(actor)`). It calls `sendAuthenticated` inline:
* `GET /valuation/areas` returns `[{mode, neighborhood, bedrooms…}]`.
* `POST /valuation/estimate {mode, neighborhood, bedrooms, [condition, areaSqm]}`. Arabic digits are accepted.

**Backend:** `valuation/valuation.controller.ts`, `property-valuation.ts`. RPC `ajerni_market_snapshot` (054, a private versioned JSONB snapshot). Training and import scripts are in `backend/scripts/valuation/*` (Python, offline). The service never infers rent from a sale. Missing evidence returns `insufficient_data`. See [amman-valuation.md](docs/engineering/amman-valuation.md).

**Port:** add a "Price estimate" entry to your profile or owner home, or a card on listing details.

---

## 29. Jordan rental legal copilot + fictional source demo (AI-02)

**User sees:** "Jordan rental copilot": one general question (≤ 240 characters, Arabic or English) with sample chips. The answer is fixed bilingual summaries with citations (Civil Code 43/1976 article and page, GAM lease registration). Mode is `local`, `gemini-ranked` or `unsupported`. Off-topic questions are refused. "Legal Copilot · Fictional demo" shows a separate fictional handbook lookup.

**Flutter:**
* `features/auth/rental_law_screen.dart` (`RentalLawScreen(actor)`) → `POST /legal-copilot/ask {language: 'en'|'ar', question}`.
* `features/auth/sample_source_screen.dart` (`DemoSourceScreen(actorId)`) → `POST /demo-copilot/lookup`.
* Both tiles are gated by `kDebugMode && isLocalSourceDemo(apiUrl)`.

**Backend:**
* `legal-copilot/rental-copilot.controller.ts` + `rental-scope.ts`. It normalizes the question, checks scope and abstains on unknown words.
* Optional Gemini structured output picks one ID among eligible sources, one attempt with a 6 s timeout. The question text is never sent to the model.
* Budget RPC `ajerni_reserve_copilot_call` (055): 12 calls per account per day and 100 overall.
* `legal-copilot/simulated-copilot.controller.ts` is stateless and fictional.

See [jordan-copilot.md](docs/engineering/jordan-copilot.md).

**Port:** add an "Ask about renting law" entry to your profile.

---

## 30. Account hub (profile tiles) — what Marwan added

`ConnectedAccountScreen` signed-in hub (`connected_account_screen.dart` ~ lines 445-620):

| Section | Tiles |
| --- | --- |
| Header | Avatar + name (`_AccountProfileHeader`), Edit profile (§4) |
| Your activity | Saved listings (§10), Saved searches (§11), Notifications (§24), Offers (§18), My contracts (§19), Messages (only when not inside the shell), My listings (lessor only, §12) |
| Property tools | Amman apartment prices (§28), Jordan rental copilot (§29, debug + local) |
| Trust and safety | Simulated identity (§15, flag), Ownership review queue (§14, admin + flag), My listing reports (§25), Account and message reports (§26), Listing moderation (§25, if `hasAccess`) |
| Footer | Sign out |

**Port:** add these as `_MenuTile`s in your `profile_screen.dart` under your Tenant/Owner switch and language card. Show the lessor-only tiles when `profile.isLessor`.

---

## 31. Health / readiness

`GET /api/v1/health` (liveness) and `GET /api/v1/health/ready` (readiness; checks the Supabase public data API) in `backend/src/health/health.controller.ts`. Tests: `backend/test/health.e2e-spec.ts`. These are not used in the app. They are useful for a startup "backend reachable?" check.

## 32. JOD fils precision (cross-cutting)

* HTTP amounts are decimal strings with ≤ 3 fractional digits. Rent supports 10 integer digits and sale 12.
* Flutter helpers in `lib/src/data/repositories/jod.dart`: `parseJodFils(value, {allowSalePrice})` returns integer fils or null, plus formatting. `OwnerDraft.normalizePrice` converts Arabic digits.
* DB: migration 057 adds numeric scale 3 and range checks across properties, saved searches, offers, contracts, renewals and rent charges. Migration 059 fixes the search bounds. Deposits stay integer fils.
* **Port:** use `parseJodFils` for every price input in your forms and show amounts as returned (e.g. `363.250 JOD`).

## 33. Permission matrix and verification tooling

* `docs/api/endpoint-permission-matrix.md`: all 133 operations had a live authorized success. 102 also had a live outsider or wrong-role denial (synthetic users, not a release).
* Scripts:
  * `backend/scripts/verify-endpoint-permissions.mjs` (5-actor live run)
  * `generate-permission-matrix.mjs`
  * `docs/api/inventory.mjs` (`--check` for drift)
  * `tool/verify.mjs backend|mobile|database|integration|ai`
  * `tool/benchmark-*.mjs`
* SQL fixtures for every RLS rule live in `supabase/tests/*.sql`.

---

## 34. Connected routes (for reference when adding routes to your router)

From `core/router/app_router.dart`:

* `/browse` (`ConnectedShell`, optional `extra:(owner, filters)`)
* `/browse/:id` (listing detail)
* `/browse/compare`
* `/browse/account` (Account hub)
* Under `/browse/account`:
  * `saved` and `searches`
  * `listings` (lessor)
  * `contracts[/:id]`
  * `offers[/:id]`
  * `notifications` and `notifications/viewings/:id`
  * `messages[/:id]` and `messages/:id/viewings`
  * `tenancy/:area[?contract=]` and `tenancy/:area/:item`

In your `fixture_router.dart` style, add equivalent `GoRoute`s (e.g. `/contracts/:id`, `/offers/:id`, `/tenancy/:area`) pointing at your restyled screens. Keep the IDs and the `runAuthenticated` calls the same.

---

## 35. Suggested porting order (dependency-ordered)

1. **Connected config + auth**: dart-defines, `connectedAccountProvider`, session restore, your login screen calling `signIn`, sign-out, profile provisioning/rename (§2–4). Also email codes (§3).
2. **Public discovery** on your tenant home: `browse()`, filters screen → `PublicListingQuery`, quick chips, featured, paging (§5). Then the NL interpreter (§6).
3. **Listing detail + gallery/cover photos** (§8), **favorites/collections** (§10), **comparison** (§9).
4. **Map + radius** in your Map toggle (§7). **Saved searches + alerts** (§11).
5. **Owner side**: owner home stats, My listings, draft editor, specs, publish/archive/mark rented (§12), photo upload (§13), discovery opt-in (§7), ownership simulation (§14).
6. **Messages + viewings** (§16–17) in your Messages tab.
7. **Offers / counter / accept** (§18) into your make/owner/counter offer screens.
8. **Contracts**: draft from offer, revisions, approvals (§19). Then **simulated signing + PDF + QR + activation** (§20).
9. **Tenancy**: inspections, maintenance, rent ledger, deposit (§23). **Property history** (§22). **Renewal** (§21).
10. **Notifications inbox + preferences** (§24) replacing the mock notifications.
11. **Trust & safety**: listing reports/appeals, conversation reports, moderation queue, false-listing signals, identity simulation (§15, 25–27), replacing the mock admin.
12. **AI/tools**: valuation (§28), rental copilot + fictional demo (§29).
13. Final pass: JOD formatting everywhere (§32), Arabic/RTL and 200% text checks, and re-run `flutter test` plus `tool/verify.mjs mobile`.
