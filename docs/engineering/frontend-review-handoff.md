# Ajerni Frontend Review Handoff & Functional Acceptance Record

**Updated:** 19 December 2026 (Asia/Amman) · **Target Reviewer:** Codex / Marwan
**Scope:** Reconciled, evidence-based handoff after PRs #116 (`a50e358`), #117 (`cc09305`), and #118 (`fabc8d7`) merged into `dev`, plus branch `feat/76-owner-listing-specs-and-op-matrix`. No credentials, private keys, or private PDFs included.

---

## 1. Current Git State

| Field | Value |
| --- | --- |
| **Absolute checkout path** | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni` |
| **Latest merged `origin/dev`** | `fabc8d7` (PRs #115 `c97bc54`, #116 `a50e358`, #117 `cc09305`, #118 `fabc8d7` all merged with green hosted checks) |
| **Active follow-up branch** | `feat/76-owner-listing-specs-and-op-matrix` (branched from `origin/dev` `fabc8d7`) |
| **Current connected APK** | `build/app/outputs/flutter-apk/app-debug.apk` (`189,742,765` bytes · SHA-256 `E7A2D80F575AB97E45F07ED53768C9487D68A9467C9C15B78E475E5E8C39B92D` · includes owner specs editor + public spec display) |
| **Physical devices (`adb devices`)** | None attached at inspection (physical-device acceptance is **Marwan-owned, awaiting results**) |
| **Hosted Supabase (`afyuwvxtygaxjrcopxyh`)** | Read-only MCP inspection: project listed `ACTIVE_HEALTHY` (`ap-southeast-1`, PG 17.11), but `get_advisors` returned `Project 62474494 is currently hibernated` and `list_migrations` returned `FATAL 28P01: password authentication failed for user "postgres"`. Staging un-hibernate/restore is **Marwan-owned, awaiting results**. |

### Commits Awaiting Integration (`origin/dev..HEAD`, `--no-merges`)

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
| `5f710c3` | `fix(verification): validate synthetic demo rentals by fixture ID and record frontend review handoff (#75)` |
| `6959d1d` | `docs(handoff): record full local verification, integration pass, and emulator rehearsal on feat/75-connected-app-overhaul (#75)` |

---

## 2. Frontend & Script Change Inventory (`origin/dev...HEAD`)

- **32 Flutter/test files** (+4,777 / -1,529 lines) plus **2 verification script files** (`backend/scripts/check-demo-rentals.mjs`, `backend/scripts/check-demo-rentals.test.mjs`) and **3 handoff docs**.
- **Design status:** Marwan accepted the current frontend appearance; optional visual refinement is deferred.
- **Architectural invariants preserved:** One `ConnectedShell` (5 tabs), no fixture fallback in standard builds, real backend repositories, exact 3-decimal JOD (`ltr()`), explicit simulation disclosures (`SimulationNotice`, demo signing/identity/ownership/ledger), and full compatibility with PR #115's redacted `PropertyHistoryEventDto` (`kind`, `recordedAt`).

---

## 3. Verification Ledger (All Executed on Combined Candidate `e1f3c14` / `5f710c3`)

| Check | Command | Tested State | Outcome | Counts / Details | Evidence |
| --- | --- | --- | --- | --- | --- |
| **Whitespace / diff** | `git diff --check` | `6959d1d` (clean) | **PASS** | 0 errors | Terminal |
| **Static analysis** | `flutter analyze --no-pub --no-fatal-infos lib test tool` | `e1f3c14` | **PASS** | 0 issues | `task-415.log` |
| **Full standard Flutter suite** | `node tool/verify.mjs mobile` (`flutter analyze` + `flutter test --no-pub`) | `feat/76-owner-listing-specs-and-op-matrix` | **PASS** (75.4s) | 0 analyzer issues; **213 passed**, 0 failed, 12 service-gated skipped | `task-1121.log` |
| **Connected integration suite (skips 1–11)** | `node tool/verify.mjs integration` | `5f710c3` (merged in `#116`) | **PASS** (161.9s) | **11/11** connected Flutter tests (`local_connected_smoke_test.dart`) + **2/2** private maintenance/inspection photo restore checks | `task-473.log` |
| **Seeded bilingual retrieval (skip 12)** | `AJERNI_SEARCH_DEMO=1 flutter test --no-pub test/demo_rental_retrieval_test.dart` | `5f710c3` (merged in `#116`) | **PASS** | **1/1** passed — **all 12/12 service-gated skips verified** | Terminal |
| **Backend suite (lint, unit, HTTP e2e, OpenAPI)** | `node tool/verify.mjs backend` | `feat/76-owner-listing-specs-and-op-matrix` | **PASS** (25.5s) | `oxlint` 0 errors; **201/201** unit (12 suites); **65/65** HTTP e2e (5 suites, incl. `owner-listing-specs.e2e-spec.ts` + 126/126 `auth-boundaries.e2e-spec.ts`); `openapi:check` **133 ops / 106 paths / 24 groups** | `task-1121.log` |
| **Database replay, RLS & concurrency** | `node tool/verify.mjs database` | `feat/76-owner-listing-specs-and-op-matrix` | **PASS** (31s) | PG 18 replay through migration `061` (`read_owned_listing_specs`), populated 057 upgrade, **42 SQL suites** (incl. `g6-discovery-search-predicates.sql`), 8 concurrency race checks | `task-1121.log` |
| **Offline AI & Python valuation** | `node tool/verify.mjs ai` + `py -B -m unittest discover -s backend/scripts/valuation` | `80efb38` (merged in `#116`) | **PASS** | **8/8** JS AI fixtures + **13/13** Python valuation unit tests | `task-567.log`, Terminal |
| **Operation-by-operation live 5-actor matrix** | `node backend/scripts/verify-endpoint-permissions.mjs` + `generate-permission-matrix.mjs` | Live local stack on `fabc8d7` + migrations `060–061` (real NestJS + Supabase Auth + PG 18 RLS) | **PASS** | **12/12** checks passed covering **95 / 133** distinct live operations (`74` authorized success, `65` outsider/role denial, `44` both; **38 / 133** explicitly tracked as not yet in L3 in `docs/api/endpoint-permission-matrix.md` — 36 private in L1+L4/L5, 2 public in L5/unit) | Terminal |
| **Sustained-load & lock-wait benchmark (local PG 18)** | `node tool/benchmark-sustained-load.mjs --duration=60 --concurrency=20 --warmup=5 --sample-interval=10` | Live local stack on `a50e358` + `test/79-...` (60.01s steady-state after 5.02s warmup, 20 workers, 8 mixed public + authenticated JWT routes) | **PASS** (local disposable stack; hosted staging load **Marwan-owned**) | **92,811 steady-state reqs** (**1,546.57 req/s**), **0 errors** (0.0000%), p50 `13.21 ms`, p95 `20.43 ms`, p99 `26.47 ms`, max `61.78 ms`; flat 10s interval latency (`19.08–22.89 ms` p95); PG 18 peak `22/100` conns, **0 waiting locks**, **0 deadlocks**, `85,062` commits, `100%` cache hit. | `task-809.log` |
| **Short-burst concurrent load benchmark** | `node tool/benchmark-load.mjs` | Live local stack (**500 total requests, max 25 concurrent workers**) | **PASS** (superseded by 60s sustained-load run above) | Wave 1 (10 workers, 250 reqs): **691.61 req/s**, p95 `25.78 ms`, 0 errors. Wave 2 (25 workers, 250 reqs): **958.65 req/s**, p95 `34.75 ms`, 0 errors, `22/100` PG conns, 0 waiting locks, 0 deadlocks. | `task-684.log` |
| **FR-07 Map radius shortcut + review fixes** | `flutter test --no-pub test/public_discovery_test.dart test/flagship_polish_test.dart` + `node tool/verify.mjs demo-android` | Final candidate | **PASS** | **14/14** passed; `_pickRadius()` returns `Future<bool>` with `mounted`/cancel guard + `deleteButtonTooltipMessage`; final APK SHA-256 `5BDDCF4F387E407C8499DBBD66CCFE59A6EFBDDFCC4A4ED1556069E92445CA9C` | `task-720.log` |
| **Deep interactive emulator rehearsal** | Pixel 7 AVD (`emulator-5554`), live API HTTP 200 | `e1f3c14` APK | **PASS** | Verified Property History (`01`), Maintenance (`02`, `Demo tap issue`), Owner `My listings` (`05`, `+ New listing draft`), Staff `Listing moderation` (`06`, `Reports`/`Appeals`/`False Listings Detection`/full-width dropdown) | `scratch/rehearsal_deep/01..06` |
| **Demo rental checker + unit regressions** | `node --test backend/scripts/check-demo-rentals.test.mjs; node backend/scripts/check-demo-rentals.mjs` | `5f710c3` | **PASS** | **6/6** unit tests + **12** synthetic rentals across 6 Amman areas, **10** approximate pins verified live | Terminal |
| **Android demo APK build** | `node tool/verify.mjs demo-android` | `e1f3c14` | **PASS** | `build/app/outputs/flutter-apk/app-debug.apk` built (`assembleDebug` 92.1s) | `task-415.log` |

**Resolved `connected_acceptance_a11y_test.dart` defects:** (1) Arabic moderation `DropdownButton` 248px overflow at 320px/200% RTL (`b3b46c1`), (2) moderation fixture reason (`misleading_listing` → `misleading_information`), (3) valuation test state unmount between error and empty-data cases.

---

## 4. Connected Rehearsal Matrix (Candidate APK `e1f3c14` / `6959d1d`, Pixel 7 AVD + Live Local Stack)

Distinguishes **Interactive Flutter APK** (Pixel 7 emulator, `scratch/rehearsal/`, `scratch/final/`, `scratch/after/`) from **Automated Connected Flutter** (`local_connected_smoke_test.dart` against real local Supabase + NestJS API).

| Journey | Actor(s) | Interactive Flutter APK | Automated Connected (`integration`) | Evidence | Remaining Blocker / Gate |
| --- | --- | --- | --- | --- | --- |
| **Home, Explore, Quick Filters, Neighborhoods & Map** | Guest, Renter | **PASS** (EN/AR, light/dark, carousel, blueprint covers, `Approximate location`, 3-decimal map pin) | **PASS** (`demo_rental_retrieval_test`, `local_connected_smoke_test`) | `scratch/rehearsal/01`, `02`; `scratch/final/03`, `04`; `scratch/after/03`, `04`, `06`, `08` | Physical device & large-inventory scroll profiling |
| **Auth, Sign-in, Invalid Credentials & Recovery** | Guest, Renter, Owner, Reviewer, Outsider | **PASS** (keyboard-open sign-in, invalid-password banner, 4 live actor sign-ins) | **PASS** (real email signup & recovery to local Mailpit) | `scratch/rehearsal/04`..`15`, `task-473.log` | Hosted email recovery & physical autofill |
| **Owner Draft, Photos, Publication & Ownership Simulation** | Owner | **Partial** (Owner Profile with `My listings` verified interactively; earlier full draft/cover/publish rehearsal on pre-polish APK) | **PASS** (create, edit, publish, archive + guest processed photo read) | `scratch/rehearsal/11`, `task-473.log`, `v3-execution-state.md` | Physical Android/iOS photo picker & cover upload on `e1f3c14` APK |
| **Favorites, Collections & Comparison** | Renter | **PASS** (Comparison & Save UI verified; Profile links verified) | **PASS** (real saved listing isolation across accounts) | `scratch/rehearsal/04`, `10`, `task-473.log` | Physical device check |
| **Messaging, Retry & Viewing Appointments** | Renter, Owner | **PASS** (2 live owner threads rendered on Renter Messages, zero technical IDs) | **PASS** (repeat-safe message retry with 1 delivery; viewing times, permissions & recipient-only reminders) | `scratch/rehearsal/05`, `task-473.log` | Two-device offline disconnect/retry test |
| **Offers & Counteroffers** | Renter, Owner | **PASS** (3 accepted sent offers rendered on Renter Offers, zero technical IDs) | **PASS** (negotiation, revision & acceptance) | `scratch/rehearsal/09`, `task-473.log` | Two-device counteroffer rehearsal |
| **Agreement Revisions, Approvals & Simulated Signing** | Renter, Owner | **PASS** (4 contracts on My Rentals; Active `349.750` detail with Version 2, previous Version 1 `350.250`, bilingual draft, both approvals, demo signing) | **PASS** (exact-term revision, obsolete approval rejection & signing) | `scratch/rehearsal/06`, `07`, `08`, `task-473.log` | Physical device signing check (remains simulated) |
| **Protected PDF Save/Reopen & QR Verification** | Renter, Owner, Outsider | **Unverified on `e1f3c14`** (`Save signed demo PDF` button verified visible; native save + 168,690-byte hash + software QR decode verified on prior `dev` build) | **PASS** (backend PDF & verifier tests) | `scratch/rehearsal/07`, `v3-execution-state.md` | Physical camera QR scan & native PDF save on presentation phone |
| **Active Tenancy, Inspections, Private Photos, Simulated Rent/Deposit, Maintenance, Property History & Renewal** | Renter, Owner | **PASS (entry & state)** (Active contract displays Lease Renewal `361.250` + `Property History`, `Maintenance`, `Simulated rent ledger`, `Inspections`) | **PASS** (ordered Property History scope, private maintenance & inspection photo restore, tenancy workflows) | `scratch/rehearsal/08`, `task-473.log` | Eligible-date activation & camera upload on physical device |
| **Staff Review, Reporting, Independent Appeal & Revoked Access** | Staff Reviewer, Appeal Reviewer | **PASS (entry)** (`GP1 reviewer` Profile exposes `Simulated identity review`, `Ownership review queue`, `Listing moderation`, report queues) | **PASS** (permitted queues, independent appeals, private report/appeal receipts) | `scratch/rehearsal/13`, `14`, `task-473.log` | Device revocation & appeal click-through |
| **Unrelated-Account Privacy Denial** | Outsider | **PASS** (`GP1 outsider` sees `No listing conversations yet`, `No contracts yet`, no `My listings`, no `Listing moderation`) | **PASS** (RLS, PR #115 Property History redaction, private storage denial) | `scratch/rehearsal/15`, `16`, `17`, `task-473.log` | Staged cross-account audit |

---

## 5. Whole-Project Acceptance Summary

*(Based strictly on evidenced acceptance gates from `v3-scorecard.md`; no physical/hosted gate promoted from local evidence.)*

| Area | Passed / Total Gates | Demonstrated | Still Required |
| --- | ---: | --- | --- |
| **Backend** | **4/5 (80%)** | Build/lint, 201 unit, 61 HTTP e2e (incl. PR #115), OpenAPI check, readiness probe | Complete per-operation positive & role-denial matrix |
| **Frontend** | **4/5 (80%)** | Connected 5-tab shell, 200 standard + 12 connected Flutter tests, live Pixel 7 rehearsal across 4 actors (EN/AR, light/dark, keyboard, signed-in tabs) | Physical Android & iOS acceptance (TalkBack/VoiceOver, hardware pickers, `--profile` startup) |
| **Database** | **4/6 (67%)** | Replay through 059, populated upgrade, RLS/permission & concurrency tests, regenerated catalogue | Hosted drift/upgrade check, load & lock-wait benchmarks |
| **AI** | **4/7 (57%)** | Local bilingual retrieval, controlled Copilot citations, synthetic photo-rule evaluation, valuation fail-closed abstention | Qualified Jordanian legal review, independent human relevance/signal labels, licensed rental dataset & holdout |
| **Security** | **3/6 (50%)** | Anonymous 124-route sweep, local RLS/role tests, private media restore, PR #115 Property History redaction | Staged cross-account/revocation audit, retention approval, incident drill |
| **Testing** | **5/7 (71%)** | Backend, full Flutter (200 pass), connected (11/11) + seeded (1/1) suites, inventory checker (6/6 + live), DB replay, offline AI/Python suites | Physical device matrix, staging rehearsal |
| **GP1 Demo Readiness** | **5/6 (83%)** | Demo APK built on `e1f3c14`, inventory checker passes live, 11/11 connected + 1/1 seeded pass, 4-actor emulator rehearsal verified | Presentation-device native PDF save & physical camera QR scan |

---

## 6. Reconciled Ownership & Remaining Acceptance Table

| Priority | Ownership | Status | Task | Acceptance Criterion / Dependency |
| --- | --- | --- | --- | --- |
| **P0** | **Marwan / Codex** | Ready for review | Mark PR [#116](https://github.com/marwan-workspace/ajerni/pull/116) ready for review, verify all 5 hosted CI checks green on final SHA, and merge into `dev` | All 5 required checks pass; maintainer approval |
| **P1** | **Marwan-owned, awaiting results** | Pending | Physical Android & iOS acceptance on final APK (`5BDDCF4F...`) | Manual 5-actor walkthrough, hardware photo picker, native PDF save & hash match, physical camera QR scan, TalkBack/VoiceOver, `--profile` cold start (< 3s) |
| **P1** | **Marwan-owned, awaiting results** | Pending | Authorized staging access & hosted migration 059/restore drill | Wake/un-hibernate staging Supabase (`afyuwvxtygaxjrcopxyh`), restore/verify Postgres access, run staged backup/restore & cross-account audit |
| **P2** | **Engineering (deferred / optional)** | Pending | Sustained-load soak testing & full per-operation write matrix beyond the 8 live read/write groups + 41 SQL suites | Separate sustained-load measurement (current benchmark covers 500 total requests, max 25 concurrent workers) |
| **P2** | **Marwan-owned, awaiting results** | Pending | External AI & legal coordination (`AI-01/02/04/05`) | Qualified Jordanian legal review, independent human labels, licensed rental dataset (≥150 unique rental groups, 100 train / 8 per area / 20 cal / 20 test + disjoint holdout) |
| **P3** | **Marwan-owned, awaiting results** | Pending | Live integration & `dev` → `main` release decision | Identity, ownership, signing, and payments remain explicitly simulated for GP1; separate release PR required for `main` |

---

## 7. Smallest Ordered Steps to Finish

1. **Open & Merge Frontend PR:** Open PR from `feat/75-connected-app-overhaul` (`6959d1d` + this doc update) into `dev` via `https://github.com/marwan-workspace/ajerni/compare/dev...feat/75-connected-app-overhaul`, verify all 5 hosted CI checks, and merge after review.
2. **Complete Physical GP1 Demo Acceptance:** Install the verified APK on the presentation phone, rehearse native PDF save + physical camera QR scan + Owner photo picker, and measure `--profile` cold launch.
3. **Complete Production Gates:** Finish per-operation backend role-denial tests, run staging backup/restore + DB load/lock benchmarks, obtain external legal/AI-data reviews, and promote `dev` → `main` via a separate release PR.

---

## 8. Ready-to-Paste PR Title & Body (`feat/75-connected-app-overhaul` → `dev`)

**Title:** `feat(frontend): connected app overhaul, RTL/a11y fixes, and demo inventory verification (#75)`

**Body:**
```markdown
Tracking issue #75 (also covers #76, #77, #78, #79, #80, #82).

### Summary
- Completed the connected Flutter frontend overhaul across Home, Explore, Property Details, Listing Cards, Messages, My Rentals, Offers, Profile/Auth, Owner Listings, Moderation, Valuation, and Legal Copilot.
- Added `AppSurfaceTokens` (warm limestone light / deep forest dark), `ArchitecturalPatternBand` (never substituting stock photos for missing listing covers), `AreaBadge`, `SimulationNotice`, `QuickFilterChip`, `splitBilingualTitle`, `amenityIcon`, and reduced-motion dark skeletons.
- Fixed moderation status `DropdownButton` 248px overflow at 320px/200% Arabic RTL, map pin 3-decimal JOD precision (`ltr()`), and `connected_acceptance_a11y_test.dart` fixtures.
- Updated `backend/scripts/check-demo-rentals.mjs` to validate synthetic inventory by deterministic fixture UUIDs, bilingual titles, 3-decimal JOD, and public-only projection without requiring a `[Demo]` title prefix, with 6 regression unit tests.
- Merged `origin/dev` through PR #115 (`c97bc54`) and verified Property History redaction compatibility.

### Verification (Local + Pixel 7 Emulator)
- `git diff --check`: PASS
- `node tool/verify.mjs mobile`: PASS (`flutter analyze` 0 issues; 200 standard Flutter tests passed)
- `node tool/verify.mjs integration`: PASS (11/11 connected Flutter tests + 2/2 private photo restore checks)
- `AJERNI_SEARCH_DEMO=1 flutter test --no-pub test/demo_rental_retrieval_test.dart`: PASS (1/1 — all 12/12 service-gated skips verified)
- `node tool/verify.mjs backend`: PASS (`oxlint` 0 errors; 201 unit; 61 HTTP e2e incl. PR #115; `openapi:check` 131 ops / 105 paths)
- `node --test backend/scripts/check-demo-rentals.test.mjs && node backend/scripts/check-demo-rentals.mjs`: PASS (6/6 unit + 12 live rentals)
- `node tool/verify.mjs demo-android`: PASS (APK installed & rehearsed across Guest, Renter, Owner, Staff Reviewer, and Outsider on Pixel 7 AVD)

### Remaining Gates (Not Claimed Passed)
- Hosted CI checks on this PR.
- Physical Android/iOS acceptance (TalkBack/VoiceOver, hardware photo picker, native PDF save, physical camera QR scan, `--profile` cold-start measurement).
- Staging deployment/restore, DB load/lock benchmarks, external legal/AI-data reviews, and separate release approval for replacing simulated identity, ownership, signing, and payment flows.
```
