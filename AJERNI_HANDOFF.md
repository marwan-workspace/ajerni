# Ajerni — current engineering and workspace handoff

## GP1 review · 26 December 2026

PR [#150](https://github.com/marwan-workspace/ajerni/pull/150) on `fix/137-gp1-regression-and-intelligence` extends #149 (`e166604`). Check the PR head and merge state before resuming. Preserve the separate public-data presentation folder. The older build and counts below are historical.

- Local verification at `3b22bd9` passed 262 standard Flutter tests. The 12 service-dependent cases passed separately (11 connected plus one bilingual retrieval test with 31 queries in isolated catalogs). The connected suite needed an isolated rerun after timeouts. Both private photo restores passed. See [restored coverage](docs/testing/restored-coverage.md).
- 347 backend unit and 67 HTTP tests passed. See [endpoint checks](docs/api/endpoint-permission-matrix.md) for the 143 operations. No database migration or API contract change.
- See [valuation](docs/engineering/amman-valuation.md), [Copilot](docs/engineering/jordan-copilot.md) and [photo signals](docs/engineering/g3-false-listings-detection.md). Monthly rent by area is a reference. Individual rent training, independent evaluation, qualified source review and hosted release checks remain open under #81, #82 and #137.
- Recover with `git fetch origin`, `git status -sb`, `gh pr view 150` and `gh pr checks 150`. On a clean checkout of the reviewed code run `. ./tool/desktop.ps1` and `node tool/verify.mjs mobile`. Use isolated local services for connected checks. Never reset the shared presentation data.

## GP1 final checkpoint · 24 December 2026

Product code is on `dev` at `c55c81a` after #143 and #144. Read the [acceptance record](docs/engineering/gp1-final-engineering-acceptance.md) for results, the Android build and recovery steps, and the [completion checklist](docs/engineering/gp1-completion-checklist.md) for the feature table and remaining work (#81, #82, #137). The Flutter, backend, integration, search and database checks passed locally, and the emulator rehearsal is complete. Legal review, independent evaluation, permitted rental data and hosted checks remain open. The API used in the rehearsal was built from `b772793`. Rebuild it from `dev` before the live demonstration to include the Copilot prompt and the corrected Arabic PDF. Older notes below are historical.

## GP1 rent comparisons · 24 December 2026

Branch feat/82-gp1-comparable-rents from ecc7d6a (#82, AI-04). See docs/engineering/amman-valuation.md for private setup. The connected local API matched all 29 benchmark medians and 11 optional ad groups. Verified 297 backend unit, 67 HTTP, 10 AI fixture and 30 Python tests. No change to the individual rental abstention. Check GitHub for final mobile and integration results. Older progress notes below are historical.

PR #134 merged at d1e13d1. Branch fix/82-valuation-acceptance updates repeated rental imports, later sale evaluation, Copilot routing and blind referral scoring. See docs/engineering/amman-valuation.md, jordan-copilot.md and g3-false-listings-detection.md. Verify with node tool/verify.mjs backend ai and python -B -m unittest discover -s backend/scripts/valuation. Keep private data out of Git. Monthly estimates remain disabled without an eligible later holdout.

PRs #131 and #132 merged into dev at 647eb86 and e7f5c66. The follow-up branch feat/82-bilingual-search-and-review adds migration 071 and an optional gallery filter. See [review evidence](docs/engineering/g3-false-listings-detection.md), [sale evaluation](docs/engineering/amman-valuation.md), [search](docs/engineering/g6-bilingual-search-overnight-evaluation.md) and [Copilot](docs/engineering/jordan-copilot.md). Verify with node tool/verify.mjs backend ai mobile integration after preparing the local stack. Independent evaluation, licensed rental observations and staging remain open.

[Backend review through migration 070](docs/engineering/backend-final-handoff.md) covers 139 API operations, optional device alerts and AI evaluation. This is an earlier checkpoint.

## Private route verification · #79

PR #129 merged into dev at 8f6af25. The follow-up branch
`test/79-private-route-boundaries` verifies all 137 operations against local
synthetic fixtures. All 130 protected operations returned 401 without a session.
Among those operations, 104 have outsider or role denial evidence, 22 have
account isolation or reviewer capability checks, and four shared tools
returned success for two authenticated callers. Seven routes are public.
These results do not establish hosted acceptance or exhaustive isolation.

With the matching API and local seed running, run
`node backend/scripts/verify-endpoint-permissions.mjs --write-json=.ajerni-local-supabase/l3-matrix-results.json`
then `node backend/scripts/generate-permission-matrix.mjs .ajerni-local-supabase/l3-matrix-results.json`.
Allow at least one minute between signing challenges for the same test actors.
The runner creates local synthetic records. Never point it at live data.

## Rental record naming · #79 · migration 069

Branch `refactor/79-rental-naming` starts at `ddd9b74`. Use the matching backend
after the database upgrade. See the [rollout and recovery guide](docs/database/README.md).
Local verification passed 217 unit tests, 67 HTTP tests, 280 Flutter tests,
11 connected tests, one bilingual seeded search, 8 AI fixtures, 13 Python
valuation tests and 8 listing-script checks. The 12 environment-dependent
Flutter tests ran separately. Disposable PostgreSQL 18 replay, concurrency
and isolated restore passed. The five-account local matrix recorded success
for 137 operations and separate denial evidence for 104 of 130 private operations.
Both debug APK builds passed. Hosted rollout and physical-device testing remain separate.

The API now publishes identity-checks, ownership-checks, sample-copilot,
renewal-draft, signing, document and agreement-verification paths. Historical
migrations, stored decisions, consent versions, RPC names, local environment
flags and legacy URL readers retain compatibility strings. Simulated signing,
identity, ownership and payments remain explicitly identified.

## 23 December 2026 · GP emulator review

Read the [execution record](docs/engineering/v3-execution-state.md) and
[naming guide](docs/engineering/naming.md) first. PRs #121–124, #126 and #127
merged into dev. #125 was superseded. For #128 check the current merge status
before resuming. Its Android source checkpoint is d8d89f5.

Use the Android emulator for the graduation rehearsal. Keep the separate
release and independent review requirements in #75–82 open until evidenced.
Use synthetic accounts only. Earlier merge instructions below are historical.

## 22 December 2026 · Review checkpoint

Start with [the connected frontend integration](docs/engineering/pr121-ci-recovery.md) and PR #122. Check its latest head and merge state before resuming. It incorporates Awni's #121 through e42c32e, restores the connected flows and regression tests and updates the local schema through 066. Earlier APKs, operation counts and merge instructions below predate this branch.

## Resume V3 before earlier milestones

19 December 2026 (latest) · PRs [#115](https://github.com/marwan-workspace/ajerni/pull/115) (`c97bc54`), [#116](https://github.com/marwan-workspace/ajerni/pull/116) (`a50e358`), [#117](https://github.com/marwan-workspace/ajerni/pull/117) (`cc09305`), [#118](https://github.com/marwan-workspace/ajerni/pull/118) (`fabc8d7`), and [#119](https://github.com/marwan-workspace/ajerni/pull/119) (`6b1754b`) are all merged into `dev` with green hosted checks. Follow-up branch `test/79-full-op-coverage-and-staging-checks` completes **133 / 133** live OpenAPI operation coverage (`15/15 PASS`, 133 authorized success, 102/126 outsider/role denial, 0 uncovered), passes the isolated disposable PG 18 `001–061` backup/restore drill (65s), records live read-only hosted Supabase inspection (`afyuwvxtygaxjrcopxyh`), and prepares the gitignored Android phone USB-reverse config (`.ajerni-local-supabase/android-phone-demo.json`) and APK (`.ajerni-local-supabase/ajerni-phone-debug.apk`, SHA-256 `83958E5D8540EA41A18218ED3F05EE0674CF901049E75D8A6A4CCFBAA53C9B49`) for Marwan's physical-device rehearsal. See [frontend-review-handoff.md](docs/engineering/frontend-review-handoff.md), [issues-75-82-reconciliation.md](docs/engineering/issues-75-82-reconciliation.md), and [v3-execution-state.md](docs/engineering/v3-execution-state.md). All 8 issues (#75–#82) remain open pending Marwan-owned physical-device, hosted staging, and external legal/AI-data gates.

18 December 2026 (historical) · `feat/75-connected-app-overhaul` pushed with `origin/dev` (`c97bc54`, PR #115) merged; later integrated via PR #116 (`a50e358`).

18 December 2026 · PRs #101–108 merged through 27bc0a1. Run `gh pr list --state all --head fix/78-agreement-review-layout` to locate the agreement history changes through 5e34227. Fetch and resume from the latest verified dev merge. Check the local 13 Final Handoff folder for the matching APK and verification record. Use [the acceptance table](docs/engineering/v3-acceptance.md), [scorecard](docs/engineering/v3-scorecard.md), [design review](docs/engineering/v3-design-system.md) and [recovery guide](docs/deployment/v3-recovery.md). The private APK, checksum, screen captures and engineering review live under `ajerni documents/V3 Overhaul/` in the Desktop checkout. Rehearse remaining roles and presentation hardware before claiming demonstration acceptance. The release decision remains open.

Start with the [active execution record](docs/engineering/v3-execution-state.md). The authoritative checkout is the consolidated Desktop folder. Keep the Documents copy for recovery. Fetch origin and compare the named branches and PR heads before editing. The December 13 release and earlier setup below describe past work. Do not restore a previous snapshot over newer local data.

Use the connected Android build and migrations through 059 together. Local synthetic records were preserved during forward upgrade. Check the [rollout notes](docs/engineering/jod-fils.md) before running older code. The standard app no longer falls back to the fixture router. Keep the credential-bearing development APK private. [Local demonstration](docs/engineering/gp1-rehearsal.md) · [Release gates](docs/deployment/runtime.md) · [Current API](docs/api/endpoint-inventory.md)

See the [V3 execution record](docs/engineering/v3-execution-state.md) for the 17 December baseline, active work and verification gates. Earlier checkpoints below are historical.

**Updated:** 13 December 2026 (Asia/Amman) · **Orchestrator:** Marwan

This handoff supersedes the historical Phase A instructions in the file's Git history. Transfer the repository deliberately to the separate Business workspace; do not merge ChatGPT personal and Business workspaces.

## Current repository state

[PR #96](https://github.com/marwan-workspace/ajerni/pull/96) brought the verified `dev` tree to `main` at [7bc1e26](https://github.com/marwan-workspace/ajerni/commit/7bc1e264d89e3dd5afd562a206d6b9fa7e8e361d) on 13 December 2026. The [post-merge build](https://github.com/marwan-workspace/ajerni/actions/runs/49092319123) passed. GitHub marked all 25 tracked Dependabot alerts fixed and showed zero open at verification. No release tag or deployment was created.

Development checkpoint · 13 December 2026 · [#93](https://github.com/marwan-workspace/ajerni/pull/93) at [1e9dd7b](https://github.com/marwan-workspace/ajerni/commit/1e9dd7bc2a7e983c3027cc7336f5a7e3abf2b739). Read the [GP1 acceptance record](docs/engineering/gp1-acceptance-2026-12-13.md) first. [#87](https://github.com/marwan-workspace/ajerni/pull/87) and [#88](https://github.com/marwan-workspace/ajerni/pull/88) integrated the [Amman market pilot](docs/engineering/amman-valuation.md) and the [Jordan rental copilot](docs/engineering/jordan-copilot.md). The model snapshot and optional backend-only Gemini key are provisioned separately. Migration 056 fixes pending renewal permissions. The current simulation still uses simulated signing, identity, ownership and payments. Follow local setup on a disposable database only.

### Earlier checkpoints

- Checkout: `C:\Users\user\Desktop\marwan-workplace (github)\ajerni`
- [PR #84](https://github.com/marwan-workspace/ajerni/pull/84) merged into `dev` at [99b7fe4](https://github.com/marwan-workspace/ajerni/commit/99b7fe4401b0eff6c3b5262c8010a028afdf6955). The [post-merge checks](https://github.com/marwan-workspace/ajerni/actions/runs/48976053679) passed. PRs [#73](https://github.com/marwan-workspace/ajerni/pull/73) and [#83](https://github.com/marwan-workspace/ajerni/pull/83) are merged. Work on `fix/79-prototype-reliability` follows that baseline. Read the [Reliability review](docs/engineering/reliability-review.md) before resuming.
- Verified integration commit `99b7fe4401b0eff6c3b5262c8010a028afdf6955` and release branch `main` at `92d1f5fed5edfaf406367cd4106c067a7d4efeda`. Fetch and check live state before any write.
- The following historical stack was integrated through #84. Keep the original commits and authors.

| Branch and commit | Delivered work |
| --- | --- |
| `fix/gp1-connected-rehearsal` · `d1d1e447e5e963a8fa986c7a05c2965c3d7b1af2` | Faster Docker preflight; connected runner passed. |
| `feat/gp1-simulated-identity-integration` · `09b65295630f0d9490f749dc2fed2affdeacd718` | Existing simulated identity draft integrated; synthetic submissions/reviewer checks. |
| `feat/gp1-simulated-ownership` · `ca9fc721f56c4526aea531cf6c5f73bb2c739442` | Owner-linked simulated ownership review; does not mutate profile verification or listing status. |
| `feat/gp1-private-property-history` · `c5c7f86b0463a8c29a386fef71ae4ac80dd217c4` | Private agreement timeline, acknowledged inspections/completed repairs only. |
| `feat/gp1-false-listings-detection` · `343d2f6e0b4e11dd67867918f8a7af85a3e44593` | Human-reviewed exact-photo reuse rule; not an AI model. |
| `feat/gp1-legal-copilot-fixtures` · `991effe45497e330025fb71de8a15a3c9a8822e8` | Four offline tests with fictional bilingual fixtures; not Jordanian legal sources or app integration. |
| `feat/gp1-valuation-fixtures` · `93a2e7c26bf1e5dff0167120421e0e587332bdbd` | Four synthetic estimate/holdout tests; not a deployed valuation feature or real-market result. |
| `fix/gp1-qr-lan-verification` · `a5e940d8b3419a4e814d24de35bab4a09e5ef2d0` | Configurable simulation PDF QR origin; initial LAN mode superseded by 48f1763. |

Earlier ancestors include `2436c88a61a9685161e1505cde7cb0577f7be1de`, `ab1ce574ddeb030d9576efc2a4acbf7c1a05092b`, and `3666295d1866e6a0c0451be4b7bc8b96c92d6ef1` for local setup, account recovery UI, and Android plugin registration/agreement wording.

The approved merge contains all three PR heads. Keep credentials and ignored demonstration files local. Verify the Git author and GitHub account before publishing. Start the local services using [demo commands](docs/engineering/gp1-rehearsal.md).

## Latest connected rehearsal on 12 December 2026

The [Pixel 7 rehearsal](https://github.com/marwan-workspace/ajerni/blob/408c61b2173640744b48e026bbce19dfeed119ab/docs/engineering/pixel-rehearsal-2026-12-12.md) used two builds from [#85](https://github.com/marwan-workspace/ajerni/pull/85) with the disposable database through 053. Owner and renter completed a counteroffer, an exact-version revision to 363.250 JOD, two simulated signatures and two identical native saves. The host browser verified the QR and rejected a changed file. The rental starts on 22 December. Keep the activation guard in place. Use a separate eligible synthetic agreement for an earlier activation rehearsal.

The renter and owner also saw their respective simulated review outcomes. The applicant and staff refresh fixes are in [#86](https://github.com/marwan-workspace/ajerni/pull/86). Combining 4712c37 and 408c61b locally passed analysis, 115 Flutter tests, the Android simulation build and 11 separate connected tests. The combined Pixel build reopened the owner's listing and refreshed the decision. The full journey used the earlier two builds. Check the live PR heads and required reviews before integration. Continue at the next unverified step below.

## Prior emulator evidence before migration 051

Docker Desktop/Engine `29.10.1`, Supabase CLI `3.5.0`, the six-service disposable stack, and the simulation API were restarted. Five services reported healthy; PostgREST was running without a reported health status. Host `GET /api/v1/health` passed. Android emulator `emulator-5558` (API 36) installed the existing ignored APK.

- Synthetic owner signed in and opened the existing reserved listing and My Contracts.
- Synthetic renter signed in separately on the same emulator and opened the **same** contract `4375c4ad`.
- Both accounts saw version 2 / accepted revision 2 / `352.750 JOD` monthly, both approvals and both demo-signature confirmations. The agreement remains labelled Draft because simulated signing does not activate a real tenancy.
- This was a read-only participant check of an existing state. It did not repeat publishing, negotiation, revision or signing. Prior screenshots cover listing/offer entry and prior connected API tests cover counteroffer, stale approval, both codes, idempotency and outsider denial.
- Android's native Downloads picker saved `ajerni-demo-agreement.pdf`. SHA-256 `9d9cc725a160237e6095514a7f00499c58f6a80f7a961b4745efc770bd1d08fe` matched the expected issued-file metadata.
- Google Play services/System UI showed a transient not-responding dialog; waiting restored the emulator. The browser/QR page did not reach a readable result. Earlier automated verifier tests are separate evidence; **physical QR scanning is still open**.
- No physical device, staging, production, or hosted-CI acceptance was run this session.

New ignored screenshots/PDF are in `ajerni documents/engineering/gp1-android-rehearsal/`: `10-resumed-current-screen.png`, `12-renter-session.png`, `12-renter-contract.png`, `ajerni-demo-agreement-resumed.pdf`. `11-android-verifier.png` shows an incomplete browser attempt, not a pass.

## Previous automated evidence (not rerun now)

Prior results on this feature code: backend lint/build/OpenAPI, 22 unit + 39 HTTP tests; Flutter analysis and 90 tests; Android debug build; isolated PostgreSQL migration/permission/retry/concurrency replay through migration 050; 11 connected smoke cases; four fictional Legal Copilot fixture tests and four synthetic valuation tests. See the per-feature runbooks and the local-only `ajerni documents/engineering/gp1-prototype-handoff-2026-12-11.md`. These are not fresh tests from this resume. No staging/hosted-CI/physical-device evidence is claimed.

## Current system and scope

- Flutter mobile → NestJS/Fastify `/api/v1` → Supabase Auth, PostgreSQL/RLS, and Storage. Do not follow the obsolete FastAPI direction in the historical handoff.
- Rental agreements originate from accepted rental offers and structured bilingual templates. Signing, identity/ownership checks, rent and deposit ledger are simulated; no legal signature, live civic call or payment processing is claimed.
- Manual inspections remain. YOLO, independent contracts, AI Contract Studio and AI negotiation assistant were removed.
- Rename FraudShield to **False Listings Detection**. Current exact-photo rule is deterministic and staff-reviewed, not a model or automatic enforcement.
- Rename Property Passport to **Property History**: a private participant timeline, not AI or cross-tenancy sharing. Sharing policy needs approval.
- Natural-language search is deterministic. The original fictional source simulation remains isolated from the local Jordan rental information pilot. The experimental sale model and monthly area benchmarks are separate. A property-level rent model still needs authorized observations.
- The resumed PDF was issued before the QR-origin fix and embeds `127.0.0.1`, which points to the scanning device. Host browser verification can use laptop loopback. For a phone, use adb reverse for an existing PDF or a trusted verifier-only HTTPS proxy before issuing a new PDF; repeat-safe issuance will not rewrite an already-issued PDF.

## Tracked source-of-truth docs

- [Architecture](docs/engineering/current-architecture.md)
- [Requirements and GP1 scope](docs/engineering/project-requirements.md)
- [Feature status matrix](docs/engineering/feature-status-matrix.md)
- [Technical decisions](docs/engineering/technical-decisions.md)
- [Database reference](docs/engineering/database-reference.md)
- [Resume audit](docs/engineering/gp1-resume-audit-2026-12-11.md)
- [Private-LAN QR rehearsal instructions](docs/engineering/local-backend.md#optional-phone-qr-rehearsal-on-a-private-lan)
- [Local backend runbook](docs/engineering/local-backend.md) · [Local verification](docs/engineering/local-ci.md) · [OpenAPI](docs/api/openapi.json) · [Historical feature versions](docs/engineering/feature-versions.md)

## Local setup and commands

Tools are under ignored `.ajerni-tools/`: Node 24.24.0, Flutter 3.41.9, Supabase CLI 3.5.0, Docker Engine 29.10.1, Android SDK, PostgreSQL tools 18. Follow `docs/engineering/local-ci.md` and `local-backend.md`; don't copy local keys.

```powershell
. ./tool/desktop.ps1
node tool/verify.mjs backend mobile database ai
node backend/scripts/local.mjs start
node backend/scripts/local.mjs seed
node tool/verify.mjs integration
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership
# Stop the API before stopping the stack when finished.
```

Host API/Auth aliases: `127.0.0.1`; Android emulator aliases: `10.0.2.2`; Mailpit: `127.0.0.1:54324`. Use the ignored .ajerni-local-supabase/gp1-fixture-users.json for generated accounts. Keep it out of commits. Use the simulation guide for startup and emulator state.

## Remaining steps, in order

1. Marwan and Awni should rehearse activation on the updated emulator build. Host match and mismatch have passed. Physical QR acceptance remains open.
2. Awni + Bushra: physical Android/iOS sign-in/recovery, RTL/LTR, photo picker, PDF save/open, QR scan, large text and screen reader. Record device models and OS. No physical evidence exists yet.
3. Review the fixes for [#79](https://github.com/marwan-workspace/ajerni/issues/79) against the current `dev` head. Follow the [branch rules](docs/governance/automation.md). Solo merges to `dev` require an up-to-date PR, resolved threads and all five checks. For `main`, use a separate promotion PR from `dev` under the same solo merge gates.
4. Bushra and Marwan should confirm independent appeals and loss of reviewer access on a device. Keep Property History private to the current tenancy unless a sharing policy is approved.
5. Before wider use, validate the cited legal editions and summaries with a Jordanian reviewer and obtain reviewed bilingual evaluation questions. Validate valuation permissions, later holdouts and monthly rent comparables. Search needs representative labeled bilingual queries/listings.
6. Complete staging migration/backup/restore, retention, security, accessibility and performance gates. Keep evidence by environment.

## Fresh-session start

1. Open this Desktop checkout in VS Code. Run `git status -sb`, `git log --oneline --decorate -10`, `git branch --contains HEAD`, `git diff --check`.
2. Read [AGENTS.md](AGENTS.md), this file, and tracked docs above. Preserve `.ajerni-tools/` and ignored simulation artifacts locally; don't copy credentials to Business.
3. Use the execution record above to resume at the first unverified step. Check active account and destination before remote actions.

## Team

- **Marwan:** orchestration, API/backend, SQL, authorization, integration and release decisions.
- **Awni:** Flutter, mobile integration, Arabic/English UX and device acceptance.
- **Bushra:** acceptance, privacy/security evidence, AI evaluation and graduation evidence.

This assignment is not permission to rewrite existing authorship.
