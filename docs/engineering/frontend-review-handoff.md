# Ajerni Frontend Review Handoff

**Prepared:** 18 December 2026 (Asia/Amman) · **Target Reviewer:** Codex / Marwan  
**Scope:** Evidence-based handoff of `feat/75-connected-app-overhaul` vs. `origin/dev` (`c97bc54`). No credentials, private keys, or private PDFs included.

---

## 1. Current Git State

| Field | Value |
| --- | --- |
| **Absolute checkout path** | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni` |
| **Current branch** | `feat/75-connected-app-overhaul` |
| **Full `HEAD` SHA** | `5f710c3bdf4cda1df17de769809a947b20dd4bf6` (plus this recovery update) |
| **Remote tracking** | `origin/feat/75-connected-app-overhaul` (pushed cleanly) |
| **Latest fetched `origin/dev` SHA** | `c97bc54c259fbc038b594fd3388f565947753578` (fetched 2026-12-18 ~23:40 Asia/Amman) |
| **Merge base (`origin/dev`, `HEAD`)** | `c97bc54c259fbc038b594fd3388f565947753578` |
| **Is PR #115 (`c97bc54`) an ancestor of `HEAD`?** | **Yes** (`git merge-base --is-ancestor c97bc54 HEAD` exited `0`) |
| **GitHub CLI (`gh pr list` / `gh pr create`)** | Inaccessible in this environment (`open C:\Users\user\AppData\Roaming\GitHub CLI\config.yml: Access is denied`). Branch is pushed; PR against `dev` and hosted CI check inspection remain to be opened from a session with GitHub CLI/web access. |

### Frontend Commits Awaiting Integration (`origin/dev..HEAD`, `--no-merges`)

| SHA | Message |
| --- | --- |
| `5ec3f27` | `feat(accounts): improve connected navigation and account forms (#75)` |
| `815b43f` | `feat(listings): polish owner inventory and saved properties (#76)` |
| `00229a9` | `feat(communication): refine inbox and viewing actions (#77)` |
| `e49757d` | `feat(rentals): improve agreement and tenancy layouts (#79)` |
| `f9f39dc` | `feat(intelligence): refine staff signals and customer guidance (#82)` |
| `08e0bb1` | `fix(frontend): resolve RTL, 320px/200% layout, and live-region a11y defects (#75)` |
| `b3b46c1` | `fix(frontend): stop moderation status filter overflowing in RTL at 200% text and repair a11y fixtures (#75)` |
| `7f50f7b` | `feat(frontend): flagship polish for Home, Explore, Property Details, skeletons, and RTL/dark surfaces (#75)` |
| `e8f5333` | `feat(frontend): editorial Home carousel, neighborhood filter, architectural covers, SliverAppBar details, and tab skeletons (#75)` |

*(Plus local merge commits `29024a0` and `e1f3c14` syncing `origin/dev` through PR #115 `c97bc54`.)*

---

## 2. Frontend Change Inventory (`origin/dev...HEAD`)

| Screen / Component | Files | Previous Problem | Resulting Behavior | Connected API / Repository | Verification | Remaining Work |
| --- | --- | --- | --- | --- | --- | --- |
| **Theme & Shared Primitives** | `app_theme.dart`, `ajerni_primitives.dart`, `listing_skeleton.dart`, `translations_en/ar.dart` | Light/dark AppBar tone mismatch; light-only shimmer ignoring reduced motion; no shared area/simulation badges or amenity icons | `AppSurfaceTokens` (warm limestone light, deep forest dark), `ArchitecturalPatternBand`, `AreaBadge`, `SimulationNotice`, `QuickFilterChip`, `splitBilingualTitle`, `amenityIcon`, dark + reduced-motion skeletons | N/A (UI foundation) | `flagship_polish_test.dart`, `flutter analyze`, emulator EN/AR light/dark | Hardware contrast & TalkBack pass |
| **Connected Shell & Navigation** | `connected_shell.dart` | Minor nav bar spacing/accessibility polish | 5-tab `IndexedStack` preserving Home/Explore search draft; private tabs mounted on demand & discarded on actor change | `connectedAccountProvider`, `connectedAuthConfigProvider` | `connected_shell_test.dart`, emulator | Physical Android/iOS back-gesture & voice navigation |
| **Home Launchpad** | `public_discovery_screen.dart` | Duplicated Explore; stacked search form pushed all listings below fold | Hero banner, horizontal City+Search pill (stacks at 320px/200%), quick-filter chips, `Filters` + `List \| Map` bar, horizontal **Featured in Jordan** carousel, dynamic **Browse by neighborhood** strip from real results, `ConnectedListingListSkeleton` | `PublicListingsRepository` (`GET /api/v1/properties`) | `public_discovery_test.dart`, `connected_shell_test.dart`, `flagship_polish_test.dart`, emulator | Rehearse with owner-uploaded cover photos |
| **Explore & Offline Map** | `public_discovery_screen.dart`, `listing_area_map.dart` | Same header as Home; map pin truncated `.000` (`245 JOD / mo`) | Distinct `Explore` AppBar + result count pill; listings above the fold; map pins preserve exact 3-decimal JOD (`245.000 JOD / mo`) with `ltr()` and wider 132px pill bound | `PublicListingsRepository` | `public_discovery_test.dart`, `listing_area_map_test.dart`, `flagship_polish_test.dart`, live emulator (`03-home-live.png`, `04-home-carousel-live.png`) | Large-inventory scroll/zoom profiling; schematic map has no street tiles |
| **Listing Cards & Comparison** | `public_listing_card.dart`, `listing_comparison_screen.dart` | Bare grey icon box when no cover photo; mixed bilingual titles wrapped awkwardly; plain text amenities; double-flipped RTL arrow | Price-first 3-decimal JOD hierarchy; `ArchitecturalPatternBand` cover fallback (never fake stock photos) + full `AreaBadge`; locale-split titles; icon-paired `ListingFacts`; native RTL-mirrored `Icons.arrow_forward` | `PublicListingsRepository`, `ListingGalleryRepository`, `listingComparisonProvider` | `public_listing_card_test.dart`, `public_discovery_test.dart`, `flagship_polish_test.dart`, emulator | Physical check with real cover images |
| **Property Details** | `public_discovery_screen.dart`, `listing_detail_summary.dart` | Bare spinner on load; scrolling CTA; plain amenity chips; no persistent simulation strip | `ConnectedListingDetailSkeleton`, `SliverAppBar` architectural header when no cover, primary+secondary bilingual titles, icon-led amenities, `SimulationNotice`, rounded map with 3-decimal pin, sticky price+CTA bottom bar | `publicListingProvider`, `ListingGalleryRepository`, `ConnectedOfferButton`, `ConnectedContactButton`, `ConnectedSaveListingButton` | `public_discovery_test.dart`, emulator (`after/03`, `after/04`) | Signed-in renter/owner detail rehearsal on device |
| **Auth, Profile, Recovery, Collections & Saved Searches** | `connected_account_screen.dart`, `connected_email_codes_screen.dart`, `favorite_collections_screen.dart`, `connected_saved_searches_screen.dart` | Dense forms and narrow/200% wrapping risks | Grouped `_AccountSurfaceCard` / `_AccountGroupCard`, RTL/320px/200% layout fixes, live-region feedback | `ConnectedAccountRepository`, favorites/saved-search endpoints | `connected_account_test.dart`, `connected_account_layout_test.dart`, `connected_acceptance_a11y_test.dart`, emulator sign-in (`after/05`, `after/06`) | Hosted email recovery & physical autofill |
| **Owner Listings** | `connected_owner_listings_screen.dart`, `connected_listing_reports.dart` | Inventory card rhythm and narrow layout polish | Consistent card hierarchy, preserved 2-step draft & address privacy boundary | `OwnerListingsRepository` | `owner_listings_test.dart`, `owner_draft_flow_test.dart` | Rehearse fresh owner publish + cover upload on updated APK |
| **Messages, Viewings & Inbox** | `connected_messages_screen.dart`, `connected_viewings_screen.dart`, `connected_inbox_screen.dart` | Bare spinner on initial load; flat surface cards | `ConnectedCardListSkeleton`, `AppSurfaceTokens` cards, preserved retry keys & composer focus | `ListingMessagesRepository`, `ViewingAppointmentsRepository`, `InboxRepository` | `listing_messages_test.dart`, `listing_viewings_test.dart`, `private_inbox_test.dart` | Two-device offline retry & appointment rehearsal |
| **Offers, Agreements, Tenancy & Property History** | `connected_rental_offers_screen.dart`, `connected_contracts_screen.dart`, `connected_tenancy_screen.dart`, `property_history_screen.dart` | Bare spinners on list load; flat summary cards | `ConnectedCardListSkeleton`, `AppSurfaceTokens` cards, preserved read-only historical versions, exact 3-decimal JOD, private participant timeline | `RentalOffersRepository`, `ContractReviewRepository`, `TenancyRepository` | `connected_offer_summary_test.dart`, `rental_offers_test.dart`, `connected_contracts_dashboard_test.dart`, `agreement_preview_test.dart`, `property_history_privacy_test.dart` | Multi-actor rehearsal on new APK, physical QR scan, eligible-date renewal |
| **Moderation & False Listings** | `listing_moderation_screen.dart`, `false_listing_signals_screen.dart` | `DropdownButton` overflowed by 248px at 320px/200% Arabic RTL | Full-width `isExpanded: true` dropdown with ellipsis; `DirectionalIcon` list rows; deterministic exact-photo wording preserved | `ListingModerationRepository` | `listing_moderation_test.dart`, `connected_acceptance_a11y_test.dart` | Staff revocation & independent appeal rehearsal on device |
| **Valuation & Legal Copilot** | `valuation_screen.dart`, `rental_law_screen.dart` | Accessible live-region banners & narrow layout polish | Explicit abstention/error live regions, single connected Copilot entry, preserved honest AI disclosures | `ConnectedAccountRepository` (market/copilot endpoints) | `market_and_source_test.dart`, `connected_copilot_test.dart`, `connected_acceptance_a11y_test.dart` | Qualified legal review & licensed rental dataset (external) |

### Architecture, Routing & Inactive/Excluded Scope
- **No routing, repository, or dependency changes:** `app_router.dart`, `pubspec.yaml`, and all backend repositories remain untouched. One primary `ConnectedShell` serves all 5 tabs; fixture router remains debug opt-in only.
- **No unreachable/inactive customer controls introduced.** Excluded GP1 features (AI Contract Studio, independent contracts, YOLO inspection vision, AI negotiation assistant) remain removed. Identity, ownership, signing, and rent/deposit ledger remain explicitly simulated.

---

## 3. Reviewable Code Summary

### Diff Summary vs. Merge Base (`origin/dev...HEAD`)
- **32 files changed**, **+4,777 / -1,529 lines** (28 files in `lib/src/`, 4 files in `test/`). Zero backend or SQL modifications by this branch.

### Key Behavior Excerpts & Invariants
- **Money & RTL isolation (`listing_area_map.dart`, `listing_prices.dart`):** Map pins now pass `{'amount': ltr(amount)}` instead of stripping `.000`, matching `ListingPrices` and preserving exact 3-decimal JOD in both LTR and RTL.
- **Bilingual title display (`ajerni_primitives.dart`):** `splitBilingualTitle` only splits when a title contains ` · ` separating both Arabic and Latin scripts; monolingual titles return unchanged, and Property Details renders the secondary language line beneath the primary headline so no owner-entered text is dropped.
- **Moderation RTL overflow fix (`listing_moderation_screen.dart`):** Wrapped status `DropdownButton<String>` in `SizedBox(width: double.infinity)` with `isExpanded: true` and `TextOverflow.ellipsis`.
- **Auth, role visibility & retries:** Unchanged. `ConnectedShell` still clears retained Messages/Rentals tabs on actor change; `ConnectedAccountScreen` clears unsubmitted credentials on tab exit; `ConnectedMessagesScreen` retains idempotent retry keys.
- **PR #115 (`c97bc54`) Compatibility:** Verified directly against `backend/src/contracts/dto/property-history.dto.ts` (`PropertyHistoryEventDto` exposes only `kind` and `recordedAt`) and `lib/src/features/contract/property_history_screen.dart`. The screen keys `_HistoryEvents` by `ValueKey((actor, contractId))`, blocks mismatched sessions, renders `ErrorState(propertyHistoryUnavailable)` on fail-closed errors, and reads only `kind` and `recordedAt`. **Fully compatible.**
- **Known Risks / Watch Items:**
  - `FeaturedListingCard` carousel hides on `narrow` viewports (`width < 380` or `scale(16) > 20`) to protect 320px/200% accessibility.
  - `ArchitecturalPatternBand` uses a lightweight `CustomPainter` grid; should be profiled on physical mid-range hardware for frame stability.

---

## 4. Actual Verification

| Check | Command | Commit / State Tested | Outcome | Counts | Evidence Location |
| --- | --- | --- | --- | --- | --- |
| **Whitespace / diff check** | `git diff --check` | `e1f3c14` (clean tree) | **PASS** | 0 errors | Terminal output (`diffcheck_exit=0`) |
| **Static analysis** | `flutter analyze --no-pub --no-fatal-infos lib test tool` (via `node tool/verify.mjs mobile`) | `e1f3c14` (clean tree) | **PASS** | 0 issues | `task-415.log` |
| **Full standard Flutter suite** | `flutter test --no-pub` (via `node tool/verify.mjs mobile`) | `e1f3c14` (clean tree) | **PASS** | **200 passed**, 0 failed, **12 skipped** (service-gated local connected tests) | `task-415.log` |
| **Focused discovery, card, a11y & polish tests** | `flutter test --no-pub test/flagship_polish_test.dart test/public_discovery_test.dart test/public_listing_card_test.dart test/connected_shell_test.dart test/listing_area_map_test.dart test/connected_acceptance_a11y_test.dart` | `e8f5333` (pre-merge, identical Flutter tree to `e1f3c14`) | **PASS** | **30 passed**, 0 failed | `task-407.log` |
| **Android demo APK build** | `node tool/verify.mjs demo-android` | `e1f3c14` (clean tree) | **PASS** | APK built (`assembleDebug` 92.1s) | `build/app/outputs/flutter-apk/app-debug.apk`, `task-415.log` |
| **Emulator install & launch** | `adb install -r build/app/outputs/flutter-apk/app-debug.apk` + `am start` on `Pixel_7` AVD | `e1f3c14` | **PASS** (first cold start hit 21.4s timeout while AVD settled; subsequent render verified) | Live API HTTP 200 | `task-426.log`, `scratch/final/03-home-live.png` |
| **Connected integration suite** | `node tool/verify.mjs integration` | `e1f3c14` + `check-demo-rentals` fix (`5f710c3`) | **PASS** (161.9s) | **11/11 connected Flutter tests passed** + 2 private photo restore checks | `task-473.log` |
| **Seeded bilingual search retrieval (12th skip)** | `AJERNI_SEARCH_DEMO=1 flutter test --no-pub test/demo_rental_retrieval_test.dart` | `5f710c3` | **PASS** | **1/1 passed** (all 12/12 service-gated Flutter tests now verified) | Terminal output |
| **Backend suite (lint, unit, HTTP e2e, OpenAPI)** | `node tool/verify.mjs backend` | `e1f3c14` + `check-demo-rentals` fix (`5f710c3`) | **PASS** (95.1s) | `oxlint` 0 errors; **201/201 unit**; **61/61 HTTP e2e** (incl. PR #115); `openapi:check` 131 ops / 105 paths | `task-473.log` |
| **Demo rental seed checker & regression tests** | `node --test backend/scripts/check-demo-rentals.test.mjs; node backend/scripts/check-demo-rentals.mjs` | `5f710c3` | **PASS** | **6/6 unit tests passed** + **12 synthetic rentals across 6 areas, 10 pins verified** | Terminal output |
| **Signed-in Renter emulator rehearsal** | Pixel 7 AVD (`emulator-5554`), live API HTTP 200 | `e1f3c14` APK | **PASS** | Verified Home carousel + neighborhood chips, keyboard-open sign-in & invalid-credential banner, Renter Profile (`Sami`), Messages (2 threads), My Rentals (4 contracts incl. `315.251` & `349.750` Active) | `scratch/rehearsal/01..06` |

### Status of Previous `connected_acceptance_a11y_test.dart` Failures
All three defects reported by the earlier Codex run are **resolved and passing** in `b3b46c1` through `e1f3c14`:
1. **Arabic moderation dropdown overflow (248px at 320px/200% RTL):** Fixed in `lib/src/features/moderation/listing_moderation_screen.dart` (full-width `isExpanded: true` + ellipsis).
2. **Moderation fixture parsing (`StateError: No element`):** Fixed in `test/connected_acceptance_a11y_test.dart` (`misleading_listing` → `misleading_information`).
3. **Valuation error/empty-state expectation:** Fixed in `test/connected_acceptance_a11y_test.dart` (unmount via `SizedBox.shrink()` between error and empty-data sub-cases).

---

## 5. Visual Evidence

All screenshots are **local Pixel 7 emulator (API 36, 1080×2400) debug-build captures** stored under `C:\Users\user\.gemini\antigravity\brain\2e2f104c-4da2-4ea3-a582-82633cd127ed\scratch\`. **No physical-device evidence exists yet.**

| Artifact Path | Build / Commit | Screen | Locale / Theme | Notes |
| --- | --- | --- | --- | --- |
| `scratch/before/01-launch.png`, `04-details-en-light-top.png`, `07-explore-en-light.png`, `10-home-en-dark.png`, `12-home-ar-light.png` | `29024a0` (baseline) | Home, Explore, Details | EN/AR, Light/Dark | Baseline before polish: identical Home/Explore, bare grey card strips, `245 JOD / mo` pin |
| `scratch/after/01-home-en-light.png`, `02-home-en-light-cards.png`, `06-home-en-dark.png` | `7f50f7b` | Home & Cards | EN, Light & Dark | Warm limestone light & deep forest dark; caught `Approximate lo...` truncation (fixed in `7f50f7b` follow-up) |
| `scratch/after/03-details-en-light.png`, `04-details-en-light-map.png` | `7f50f7b` | Property Details & Map | EN, Light | Verified `245.000 JOD / mo` pin, `SimulationNotice`, pinned bottom CTA, secondary Arabic title |
| `scratch/after/05-explore-en-light.png`, `08-home-ar-light-cards.png` | `7f50f7b` | Explore (EN) & Home Cards (AR) | EN/AR, Light | Caught double-flipped RTL `arrow_forward` (fixed before `7f50f7b` commit) |
| `scratch/final/03-home-live.png`, `04-home-carousel-live.png` | `e1f3c14` (latest) | Explore & Listing Cards | EN, Light | Verified horizontal City+Search pill, `ArchitecturalPatternBand` blueprint covers, full un-truncated `Approximate location` badge, icon-paired amenities (`Furnished`, `Elevator`, `Parking`, `Balcony`, `Air conditioning`) |

- **Widget-test verified states (not emulator-screenshotted on `e1f3c14`):** 320px/200% RTL dark Explore + quick-filter chips, Home Featured carousel + neighborhood chips, reduced-motion dark skeletons, error/empty valuation banners, Arabic moderation queue.
- **Not yet visually screenshotted on `e1f3c14`:** Signed-in Messages, My Rentals, Offers, Owner draft editor, Property History, Moderation, Keyboard-open composer, and Home carousel in Arabic RTL dark mode.

---

## 6. Connected Journey Status

| Journey | Actual Outcome | Evidence | Remaining Step / Blocker |
| --- | --- | --- | --- |
| **Tenant Discovery, Search, Quick Filters & Map** | Exercised on live connected `e1f3c14` APK + 30 automated tests | `scratch/final/03-home-live.png`, `04-home-carousel-live.png`, `task-415.log` | Physical device & large-inventory scroll test |
| **Property Details, Comparison & Map Pin** | Exercised on live connected `7f50f7b` APK + automated tests on `e1f3c14` | `scratch/after/03`, `04`, `flagship_polish_test.dart` | Rehearse signed-in renter actions on `e1f3c14` APK |
| **Auth, Sign-in, Profile & Recovery** | Widget-verified on `e1f3c14`; emulator sign-in rendered (`after/05`, `06`) | `connected_account_test.dart`, `connected_account_layout_test.dart` | Hosted email recovery & physical autofill |
| **Owner Listing Publication & Cover Upload** | Automated tests pass on `e1f3c14`; earlier emulator rehearsal on pre-polish APK (`v3-execution-state.md`) | `owner_listings_test.dart`, `owner_draft_flow_test.dart` | Rehearse fresh draft → cover upload → publish on `e1f3c14` APK |
| **Messaging, Retry & Viewings** | Automated tests pass on `e1f3c14`; earlier emulator rehearsal on `dev` | `listing_messages_test.dart`, `listing_viewings_test.dart` | Two-device offline retry & appointment rehearsal on `e1f3c14` |
| **Offers & Counteroffers** | Automated tests pass on `e1f3c14`; earlier emulator rehearsal on `dev` | `connected_offer_summary_test.dart`, `rental_offers_test.dart` | Rehearse counteroffer & acceptance on `e1f3c14` |
| **Agreement Revisions, Approvals & Simulated Signing** | Automated tests pass on `e1f3c14` (includes PR #115 race coverage); earlier emulator rehearsal on `dev` | `connected_contracts_dashboard_test.dart`, `agreement_preview_test.dart`, `demo_signing_panel_test.dart` | Rehearse multi-actor signing on `e1f3c14` APK |
| **Protected PDF & QR Verification** | Verified locally on earlier `dev` build (`v3-execution-state.md`); not re-run on `e1f3c14` | `v3-execution-state.md` (168,690-byte match, software QR decode) | Physical camera QR scan & native PDF save on presentation phone |
| **Rental Activation, Inspections, Simulated Payments/Deposits, Maintenance, Property History & Renewal** | Automated unit/widget tests pass on `e1f3c14` (PR #115 Property History redaction merged) | `property_history_privacy_test.dart`, `inspection_*_test.dart`, `maintenance_*_test.dart`, `simulated_*_test.dart` | Eligible-date activation + full tenancy rehearsal on `e1f3c14` APK |
| **Staff Review, False Listings & Appeals** | Automated tests pass on `e1f3c14` (moderation RTL overflow fixed) | `listing_moderation_test.dart`, `connected_acceptance_a11y_test.dart` | Rehearse reviewer revocation & independent appeal on `e1f3c14` APK |

---

## 7. Project Completion & Remaining Work

### Area Readiness Summary (Reconciled with `v3-scorecard.md` & `v3-acceptance.md`)

*(Percentages reflect passed acceptance gates / total gates from `v3-scorecard.md`; no gate was prematurely promoted without physical/hosted evidence.)*

| Area | Passed / Total Gates | Evidence | Unverified / Remaining Gates | Failed Gates |
| --- | ---: | --- | --- | --- |
| **Backend** | **4/5 (80%)** | NestJS build, unit & HTTP suites, OpenAPI inventory, readiness probe, PR #115 (`c97bc54`) Property History redaction & revision race | Complete per-operation positive & role-denial matrix | 0 |
| **Frontend** | **3/5 (60%)** | Connected 5-tab shell, 200 passing Flutter tests (0 analyzer issues), live emulator Home/Explore/Details polish | Final-build visual review of all signed-in screens/states on `e1f3c14`, physical Android/iOS & TalkBack/VoiceOver acceptance | 0 |
| **Database** | **4/6 (67%)** | Replay through 059, populated upgrade, RLS/permission & concurrency tests, regenerated catalogue | Hosted drift/upgrade check, load & lock-wait benchmarks | 0 |
| **AI** | **4/7 (57%)** | Local bilingual retrieval, controlled Copilot citations, synthetic photo-rule evaluation, valuation fail-closed abstention | Qualified Jordanian legal review, independent human relevance/signal labels, licensed rental dataset & holdout | 0 |
| **Security** | **3/6 (50%)** | Anonymous 124-route sweep, local RLS/role tests, private media restore, PR #115 redaction | Staged cross-account/revocation audit, retention approval, incident drill | 0 |
| **Testing** | **5/7 (71%)** | Backend, full Flutter (200 pass), connected/seeded suites (earlier `dev`), DB replay, offline AI/Python suites | Physical device matrix, staging rehearsal (note: `integration` suite not yet re-run on `e1f3c14`) | 0 (1 local seed script mismatch: `check-demo-rentals.mjs`) |
| **GP1 Demo Readiness** | **4/6 (67%)** | Demo APK built on `e1f3c14`, local stack running, representative emulator screens inspected | Rehearse all 5 synthetic actors on the same `e1f3c14` APK; native PDF save & physical QR scan on presentation device | 0 |

**Stale documentation / inaccessible info:** `v3-execution-state.md`, `v3-scorecard.md`, `v3-acceptance.md`, and `v3-design-system.md` predate `feat/75-connected-app-overhaul` (`e1f3c14`) and PR #115 (`c97bc54`). GitHub issues `#75–82` and live PR checks could not be queried via `gh` due to local config permission denial.

### Prioritized Remaining-Work Table

| Priority | Task | Affected Area / Files | Acceptance Criterion | Required Verification | Dependency | Suggested Worker |
| --- | --- | --- | --- | --- | --- | --- |
| **P0** | Re-run connected integration & backend suites on merged `e1f3c14` | `backend/`, `test/local_connected_smoke_test.dart` | All 11 connected cases + backend unit/HTTP pass on `e1f3c14` | `node tool/verify.mjs backend integration` | Local Supabase stack + API | Engineering agent |
| **P0** | Reconcile `check-demo-rentals.mjs` vs. local synthetic seed titles | `backend/scripts/check-demo-rentals.mjs` or local seed | Inventory check passes cleanly on disposable stack | `node backend/scripts/check-demo-rentals.mjs` | Disposable local DB | Engineering agent |
| **P0** | Push `feat/75-connected-app-overhaul` & open draft PR against `dev` | GitHub PR `#75` | All 5 hosted CI checks green; Codex/maintainer review resolved | Hosted GitHub Actions | Verified GitHub auth + Marwan approval | Engineering agent + Marwan |
| **P1** | Complete 5-actor visual & functional rehearsal on `e1f3c14` APK | All signed-in tabs (Home carousel AR/dark, Messages, Rentals, Owner, Staff) | Every major screen captured in EN/AR, light/dark, keyboard-open, with 0 overflows | Emulator + screenshot audit | Running local stack + `e1f3c14` APK | Engineering agent / Awni |
| **P1** | Profile cold-start & scrolling performance in `--profile` / `--release` mode | Flutter startup & discovery list | Cold launch < 3,000 ms target & smooth 60 FPS scrolling | Flutter DevTools / physical Android profile build | Physical Android device | Awni / Engineering agent |
| **P2** | Physical Android & iOS acceptance (pickers, PDF save, physical QR scan, TalkBack/VoiceOver) | Mobile app | Two-device negotiation, native PDF hash match, physical QR scan, screen-reader pass | Recorded device models, OS & evidence | Physical devices | Awni + Bushra |
| **P2** | Update V3 docs (`v3-design-system.md`, `v3-execution-state.md`, `v3-acceptance.md`, `v3-scorecard.md`) | `docs/engineering/` | Docs reflect PR #115 + merged frontend overhaul | Doc review on PR | After PR merge | Engineering agent |
| **P3** | External production gates: staging backup/restore, qualified legal review, licensed rental dataset, security/retention sign-off | Staging, AI-01/02/04/05, FR-29 | Signed-off staging drill, legal review, rental holdout, release approval | External reviews & staging logs | External reviewers, staging env, Marwan release decision | Marwan + Bushra + External |

### Smallest Ordered Steps to Completion

1. **Frontend Acceptance:**
   1. Run `node tool/verify.mjs backend mobile integration` on `e1f3c14` to confirm full cross-layer green after PR #115 merge.
   2. Capture and inspect remaining signed-in screens (Messages, My Rentals, Offers, Owner draft, Moderation, Home carousel in AR dark) on the `e1f3c14` APK.
   3. Push `feat/75-connected-app-overhaul`, open draft PR to `dev`, pass all 5 hosted CI checks, and complete Codex/maintainer review.
   4. Run physical Android/iOS accessibility (TalkBack/VoiceOver, keyboard, 200% text) and `--profile` startup check.
2. **Complete Local GP Demonstration:**
   1. Reconcile `check-demo-rentals.mjs` with the local seed so inventory verification passes.
   2. Install the single verified `e1f3c14` (or merged `dev`) demo APK on the presentation phone/emulator.
   3. Rehearse all 5 synthetic actors end-to-end (Owner draft/cover/publish → Renter discovery/message/viewing/offer → Counteroffer/revision/simulated signing → Native PDF save + physical QR verification → Eligible-date activation/inspection/simulated payment/maintenance/Property History/renewal → Staff moderation & independent appeal).
3. **Production Acceptance:**
   1. Complete authorized staging deployment, migration 059 drift/restore drill, retention & incident review, and load/lock-wait benchmarks.
   2. Obtain qualified Jordanian legal review for Legal Copilot (`AI-02`), independent human labels for False Listings (`AI-01`) & search (`AI-05`), and licensed rental observations for Valuation (`AI-04`).
   3. Decide on live identity, signing, and payment integrations (replacing current explicit simulations) and promote verified `dev` → `main` via separate release PR.
