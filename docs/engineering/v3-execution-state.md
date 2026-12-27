# Ajerni V3 execution record

## Sale valuation · 27 December 2026

On `feat/82-basic-sale-valuation` from `a197b10`, FR-11 / AI-04 (#82).
PRs #150–152 merged into dev. See [form-specific replay and recovery](amman-valuation.md#local-replay-and-recovery).
The local backend and AI checks passed with 356 unit, 67 HTTP, 10 AI fixture
and 50 separately executed Python tests. The local API reproduced 32 sale
responses, 29 rent references and denial without authentication. No schema,
mobile or submission file changes. Individual rent, independent market data
and hosted release acceptance remain separate. Check the branch PR and its
current CI results before integration.

## GP1 review · 26 December 2026

PR [#150](https://github.com/marwan-workspace/ajerni/pull/150) on `fix/137-gp1-regression-and-intelligence` extends #149 (`e166604`). Check the PR head and merge state before resuming. Preserve the separate public-data presentation folder. The older build and counts below are historical.

- Local verification at `3b22bd9` passed 262 standard Flutter tests. The 12 service-dependent cases passed separately (11 connected plus one bilingual retrieval test with 31 queries in isolated catalogs). The connected suite needed an isolated rerun after timeouts. Both private photo restores passed. See [restored coverage](../testing/restored-coverage.md).
- 347 backend unit and 67 HTTP tests passed. See [endpoint checks](../api/endpoint-permission-matrix.md) for the 143 operations. No database migration or API contract change.
- See [valuation](../engineering/amman-valuation.md), [Copilot](../engineering/jordan-copilot.md) and [photo signals](../engineering/g3-false-listings-detection.md). Monthly rent by area is a reference. Individual rent training, independent evaluation, qualified source review and hosted release checks remain open under #81, #82 and #137.
- Recover with `git fetch origin`, `git status -sb`, `gh pr view 150` and `gh pr checks 150`. On a clean checkout of the reviewed code run `. ./tool/desktop.ps1` and `node tool/verify.mjs mobile`. Use isolated local services for connected checks. Never reset the shared presentation data.

## GP1 final checkpoint · 24 December 2026

Product code is on `dev` at `c55c81a` after #143 and #144. Read the [acceptance record](gp1-final-engineering-acceptance.md) for results, the Android build and recovery steps, and the [completion checklist](gp1-completion-checklist.md) for the feature table and remaining work (#81, #82, #137). The Flutter, backend, integration, search and database checks passed locally, and the emulator rehearsal is complete. Legal review, independent evaluation, permitted rental data and hosted checks remain open. Older progress notes below are historical.

## GP1 rent comparisons · 24 December 2026

Branch feat/82-gp1-comparable-rents from ecc7d6a (#82, AI-04). See docs/engineering/amman-valuation.md for private setup. The connected local API matched all 29 benchmark medians and 11 optional ad groups. Verified 297 backend unit, 67 HTTP, 10 AI fixture and 30 Python tests. No change to the individual rental abstention. Check GitHub for final mobile and integration results. Older progress notes below are historical.

## GP1 language and evaluation follow-up · 24 December 2026

Branch feat/82-rental-research-audit from 2843e65 (#81, #82, #137). Copilot recognizes repair questions comparing landlord and tenant in Arabic or English. Arabic bedroom and bathroom expressions with attached prepositions now apply their count filters. The connected search fixture checks 31 queries including fractional budget boundaries. Backend 295 unit and 67 HTTP checks, 10 AI fixtures, 26 Python tests and 58 focused Flutter tests passed. See the valuation and photo review records below for limitations. Verify current integration on GitHub.

## AI verification · 24 December 2026

Branch feat/82-independent-ai-validation from a5d8f91 (#81, #82). Backend 288 unit and 67 HTTP, 10 AI fixtures, 26 Python tests and disposable PostgreSQL replay with restore passed. See jordan-copilot.md, amman-valuation.md and g3-false-listings-detection.md for dated results and remaining evidence. Recheck GitHub for integration status. No model publication, production change or private data committed.

PR #134 merged at d1e13d1. Branch fix/82-valuation-acceptance updates repeated rental imports, later sale evaluation, Copilot routing and blind referral scoring. See docs/engineering/amman-valuation.md, jordan-copilot.md and g3-false-listings-detection.md. Verify with node tool/verify.mjs backend ai and python -B -m unittest discover -s backend/scripts/valuation. Keep private data out of Git. Monthly estimates remain disabled without an eligible later holdout.

## Connected catalogue and evaluation follow-up (#76, #81, #82)

PR #133 merged into dev at f75e676. On feat/76-catalogue-evaluation, the local seed adds six synthetic Amman apartments in a second ID range without changing the original twelve benchmark IDs. Seed once with node backend/scripts/local.mjs seed. With the local API running, use node backend/scripts/seed-listing-photos.mjs --extension-only and node backend/scripts/check-fixture-rentals.mjs --extension. The first run added 18 photos and the second added zero. These images are reused illustrative assets. Do not include these homes in valuation research.

Set AJERNI_SEARCH_DEMO=1 and run flutter test --no-pub test/fixture_rental_retrieval_test.dart. The 14 existing and eight new queries matched their expected subsets via the local API. This measures membership by fixture family, not independent ranking relevance. The backend verification group now checks the local Copilot response against 12 expected matches, 12 refusals and 16 article/page references with provider access disabled. Legal applicability still needs qualified review.

Local market revision 59ce7b14 replaced a094e3f21, keeping the index identical. An authenticated check returned a sale estimate (22,764.57 JOD MAE on 89 supported test rows), a Khalda rent benchmark and an abstention for individual rent. A wider training sweep improved cross-validation but worsened test MAE to 22,999.63 JOD and was discarded. The reused test set is historical comparison evidence. A fresh later holdout remains necessary. Only the local instance changed. No observations or model artifacts are stored in Git.

PRs #131 and #132 merged into dev at 647eb86 and e7f5c66. The follow-up branch feat/82-bilingual-search-and-review adds migration 071 and an optional gallery filter. See [review evidence](g3-false-listings-detection.md), [sale evaluation](amman-valuation.md), [search](g6-bilingual-search-overnight-evaluation.md) and [Copilot](jordan-copilot.md). Verify with node tool/verify.mjs backend ai mobile integration after preparing the local stack. Independent evaluation, licensed rental observations and staging remain open.

[Backend review through migration 070](backend-final-handoff.md) covers 139 API operations, optional device alerts and AI evaluation. This is an earlier checkpoint.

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
after the database upgrade. See the [rollout and recovery guide](../database/README.md).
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

## 23 December 2026 | Staff appeal review #80 / PR #128

- Base dev dbf26b3. #127 declines unsupported delivery timing questions in
  both languages. Local checks passed 205 unit and 67 HTTP tests. Ten local
  routing probes produced four matches and six refusals. This does not
  establish legal accuracy.
- #128 separates the evidence, decision and rationale on narrow screens.
  The initial regression measured zero gap. Nine focused Flutter tests
  passed on d8d89f5, including keyboard insets and mixed-script content.
  The earlier emulator build ffa9911 revealed punctuation reversal in
  English evidence under Arabic UI. Use d8d89f5 or a later build.
- The emulator retry produced one persisted message visible to the owner
  API client. A separate synthetic reviewer confirmed a dismissal after
  original-reviewer and outsider denials. These are automated checks.
- At the 23 December review the earliest of nine local successor drafts
  started 1 January 2027. Recheck eligibility before signing or activation.
  Never move the clock or substitute a synthetic date for acceptance evidence.
- Recovery commands from the appropriate Desktop worktree are
  `git status -sb`, `git fetch origin`, `gh pr view 128` and
  `node tool/verify.mjs mobile`. Keep local accounts and APKs outside Git.

## 23 December 2026 | Emulator GP acceptance on dev 34b5e87 with #79 test correction

GP target is the Android emulator. Physical devices, staging and independent
reviews remain separate release evidence. No production deployment.

- Medium Phone API 36, emulator APK 4023673 (same tree as dev), local Docker
  and API ready. Guest browsing → renter login → private profile editor passed.
  Force-stop and relaunch restored the signed-in shell with 19 homes. Verified
  name, phone and city fields again from Profile after relaunch.
- Found a corrupted synthetic renter name. The permission script read fullName
  instead of full_name and ignored its failed cleanup. Restored the seed name
  through the local API. The focused five-actor profile check passed with
  read-back after rename and restoration. Full live rerun passed
  15/15 groups with 137 successes and 104 role or outsider denials. A rapid
  repeat returned 429 on signing. Allow a full minute between runs. No
  corrupted profile names remained after the successful rerun.
- Backend verifier passed (201 unit, 67 HTTP, build, lint and OpenAPI).
  Python valuation tests passed 13/13. Prices tab shows the rental limitation.
- Local sale CSV evaluation on 1,327 sale ads from one date reproduced the
  active weights and 24 segments. Supported 89/160 test rows, MAE 23,085.81
  JOD versus 26,560.12 baseline. Zero rental observations. No dataset,
  model upload or replacement. Individual rent still needs permitted dated
  rental groups and a later holdout.
- Next rehearsal should cover two-client reconnect, verification and renewal,
  and reviewer journeys. Keep physical release checks distinct from GP scope.

## 22 December 2026 | dev after #122

GitHub recorded both #121 and #122 as merged. Merge c39f9c8 contains e42c32e
and 9cd5754. The source tree matched the reviewed APK and the dev checks passed.
Marwan approved the visual review. No main promotion or hosted migration.

- Replayed the [permission matrix](../api/endpoint-permission-matrix.md)
  locally with synthetic accounts. All 15 groups passed, 137/137 operations
  succeeded, and 104/130 private operations also recorded an outsider or role
  denial. Do not treat the remaining 26 as failed or fully tested denials.
- Seeded bilingual search passed on the 12-rental subset across six areas and
  ten approximate pins. Independent relevance judgments are still needed.
- Android API 36, Medium Phone, read-only emulator. Debug APK SHA-256
  `654C9D183169AF2177E54B9D14E60B3D52A9C8B96811153CAF7A7818337D45E1`.
  Streaming installation failed during boot. Non-streaming installation worked.
  Launch timing timed out before the UI appeared. No startup target claimed.
  Observed English welcome, Arabic switch, 19 listings, an Arabic detail with
  three gallery photos, 11 mapped listings, English map and list with photos.
  This guest walkthrough does not establish signed-in device acceptance.
- 35 of 44 issue-body checklist items marked complete across #75–82.
  Nine remain open across eight issues. Physical-device, staging, independent
  review and permitted-data requirements are preserved in the GitHub issues.
  Read older records below as historical evidence.


## 22 December 2026 | Bilingual refinements on PR #122

Continue from the current draft head on `feat/76-connected-design-integration`.
The earlier integrated review below is historical. Do not merge without Marwan's
visual approval. The refreshed private report is under Awni Final Integration /
12 Refined Review / Ajerni-38-comparisons.pdf. It contains 38 pairs per language,
including earlier unchanged captures. S28 is the real signing panel in isolation
with synthetic inputs. It uses inbox delivery and consent, not a fake SMS flow.

- #75, #76, API checkpoint `fb41ea1`. Deploy migrations 067 and 068 before the
  updated server. Optional phone and city stay private. The owner inventory
  uses authorized cover bytes even for non-public listings. No gallery was seeded.
- #78, #79, #80. Signing, evidence and ledger actions retain their existing
  restrictions. Labels describe effects in both languages. Personal listing
  reports are separate from the staff queues. Existing documents remain intact.
- Local checks passed on the candidate. PostgreSQL 18 replay through 068, backend
  201 unit and 67 HTTP tests, OpenAPI (137 operations, 109 paths), Flutter
  analysis, 279 standard tests, 11 separate connected tests and both private
  photo restores. The standard run skips 12 environment-dependent cases.
  The separate seeded search was last verified at the previous review.
- The full permission matrix has not been remeasured for 137 operations.
  New private details checks ran in the disposable integration suite. Hosted CI,
  physical device, hosted migrations and staging are separate gates.


## 22 December 2026 | Integrated review of PR #122

Review candidate `f16539e` combines the customer experience branch at
`a2745b0` with the independent fixes and naming pass. Recovery worktree
`.ajerni-tools/review75`, local branch `fix/76-integrated-review`.
Review the current PR head before resuming. Neither visual approval nor
promotion to dev has been given. Earlier screenshot exceptions in the
[baseline review](independent-connected-review.md) describe an older set.

- FR-01 / #75. Password recovery enforces the same eight-character minimum
  before consuming an OTP. The abandoned grant and disposed theme controller
  regressions now have tests. Connected staff routing uses the authenticated
  profile. Server assignments still govern individual operations.
- #76, #79, #82. Local simulation galleries stop on failed slots. Repeated source
  photos are retained without artificial variations. No existing gallery
  was reseeded. See the [naming guide](naming.md) for compatibility boundaries.
- Verified locally with Node 24, Flutter and disposable Supabase. Backend
  passed 201 unit and 67 HTTP tests, lint, build and OpenAPI validation
  (135 operations, 108 paths). PostgreSQL replay through 066 and eight
  concurrency cases passed. Eight AI fixtures and 13 Python tests passed.
  Two standalone photo-seeding tests passed.
- Mobile analysis clean with 277 passing tests. The 12 service-dependent
  skips passed separately (11 connected tests and one bilingual search suite).
  Both private photo restores passed. The isolated checkout lacks the local
  Supabase signing files. Ran the same verifyLocalServices entry point with
  the existing disposable config held in memory and an isolated API port.
  The separate search check passed on a temporary loopback API after allowing
  more startup time. It used 12 synthetic rentals and 10 approximate pins.
- Private evidence under Awni Final Integration/11 Integrated Review contains
  Ajerni-38-comparisons.pdf. The 76 paired pages use synthetic widget states.
  S02/S03, S11/S20, S21/S36 and S25/S37 intentionally share destinations.
  S28 and S29 show the signing component separately. Reference captures
  include unmatched states and loading failures. This is not visual sign-off.
- Local emulator debug build SHA-256
  `D7CFC8F51780BB7E4B20E3BD4F2A37FE4224474BB13A6E9FE8298DDB9EC62C4B`.
  Built with the existing ignored emulator configuration. No device attached.
  Rehearse login, private media, PDF and keyboard behaviour on a real device.
  Recheck the earlier emulator ANR. Hosted staging, legal review, independent
  AI evaluation and individual rental data remain separate gates.

Recovery commands from the Desktop checkout

```powershell
. ./tool/desktop.ps1
Set-Location .ajerni-tools/review75
git status -sb
git fetch origin feat/76-connected-design-integration
gh pr checks 122
node tool/verify.mjs mobile
node --test backend/scripts/seed-listing-photos.test.mjs
```


## Independent review of 542247b, 22 December 2026

Branch `fix/75-connected-acceptance` is separate from the active frontend
worktree. See [all 38 review notes](independent-connected-review.md).
No visual sign-off or merge. After the next frontend handoff, compare the new
SHA, retest the combined candidate and show Marwan every pair before merge.

- aea1fba (#76, #82) fixes local fixture retry order and stops manufacturing
  unique photo variants. Two Node tests passed. The shared galleries were
  not reseeded. No schema or OpenAPI changes.
- cae92ce (#75) revokes late grants on logout. The regression failed before
  the fix. Twenty account tests and focused analysis passed afterward. Three
  baseline restoration tests also passed. Backend build, lint and OpenAPI
  check passed (135 operations, 108 paths).
- The integration wrapper failed at Supabase status in the isolated checkout.
  Ran its verifyLocalServices entry with withMobile enabled, a temporary API
  port and the existing disposable stack configuration in memory. All 11
  connected tests and two private photo restores passed, including the local
  inbox recovery journey. This is local evidence only.
- The private viewer is in Awni Final Integration/10 Codex Independent Review.
  It covers the supplied 76 image pairs. S15 and Arabic S32 require new captures.
  No new physical device, staging, independent AI or final combined CI result.


## 22 December 2026 · Final frontend restoration & photographic inventory (PR #122)

Draft [PR #122](https://github.com/marwan-workspace/ajerni/pull/122) (`feat/76-connected-design-integration`) advanced from Codex's `9b76803` through final code commit `5b7a37ce1b4e91fe219567683abbdda3616271d0`. See [awni-final-parity-matrix.md](awni-final-parity-matrix.md) (all 38 unique original screens `S01`–`S38`: 14 `VE-FV`, 15 `VE-CA`, 9 `ID-BR`, 0 missing/failed) and [awni-final-frontend-handoff.md](awni-final-frontend-handoff.md) for the scoped commits (`35a749d`..`5b7a37c`), 48-photo idempotent demonstration gallery seed (`14/14` eligible owner listings, `0` False Listings Detection signals), private EN/AR/dark/a11y/live-emulator screenshots & PDFs, and final APK (`ajerni-connected-5b7a37c-debug.apk`, SHA-256 `490E83C9B1EC63A7276BA391FCBF54F337649D0BA407F387D22DCAB168F07A47`). Local verification on `5b7a37c` passed `mobile` (`0` analyzer issues, `266` passed / `12` service-gated skips), `backend` (`201` unit, `67` e2e, `135` OpenAPI ops), `ai` (`8/8`), `integration` (`11/11` connected Flutter tests + `2/2` private photo restores), seeded bilingual search (`1/1`), `check-fixture-rentals.mjs`, and `demo-android`. PR #122 remains open for independent Codex review; PR #121, backup branches, `dev`, `main`, and issues #75–82 remain unchanged. Physical-device acceptance, hosted staging, qualified legal review, independent human evaluation, and permitted individual rental observations remain pending external gates.

## 22 December 2026 · Side-by-side review pending

Draft PR #122 includes Awni e42c32e, the connected restoration through 8e1fe39 and Codex preview 9ada2b4. Preserve #121, both backup branches and dev until visual approval. The isolated preview checkout is .ajerni-tools/functional-parity on codex/76-awni-preview. Use git fetch origin and gh pr checks 122 before resuming. See [the review corrections](awni-final-frontend-handoff.md#connected-preview-review) for test evidence and remaining differences.

## 22 December 2026 · Connected design integration

Review [PR #122](https://github.com/marwan-workspace/ajerni/pull/122), branch `feat/76-connected-design-integration`, based on #121 through e42c32e and dev a6d10d6. [Recovery and evidence](pr121-ci-recovery.md) covers the restored regression suite, connected UI, database through 066 and 135-operation live matrix. Use `git fetch origin` and `gh pr checks 122` to verify current state. #75–82 remain open. No main promotion.

17–18 December 2026 · engineering checkpoints, independent of published versions.

## Recovery

Use the consolidated Desktop checkout. Start with `git status -sb`, `git log -5 --oneline --decorate`, `git fetch origin --tags`, `gh pr list` and `gh issue list`. Confirm the current author, active GitHub identity and remote before publishing. Keep private reports, local settings, synthetic account material, screenshots and builds out of Git. Read the [demo guide](gp1-rehearsal.md) and [local CI](local-ci.md). Use the head of the named branch or the subsequent merge on dev. This document records preceding commits to avoid self-referential hashes.

## V3.1 · baseline and release controls

Started on clean dev at 86780e2ddd3e74a78db83fd29d3e1edddb7262f1 (#99), main 8f4376ca9832c2f24858dbeb902cb8fb4785104b (#100). No stash or open PR. Two older rehearsal branches remain preserved. Both last push checks succeeded. Zero open Dependabot or secret-scanning alerts at inspection. Code-scanning API returned no analysis. No new release or tag. Eight issues #75–82 remain open. Earlier references to #84, #93 and #96 describe prior checkpoints. See [traceability](../requirements/traceability.md) and [existing status](feature-status-matrix.md).

Branch `chore/79-v3-engineering-baseline` · FR-29, REL-01/02. Codex coordinated architecture, security, CI, performance and evidence. Three concurrent agents audited the mobile UX and integration, API and database, and intelligence features. Implementation uses disjoint file ownership in the Desktop checkout. Only the coordinator stages commits. Independent review and hosted gates remain necessary. No contributor device or legal review is implied.

### Baseline and priorities

| Priority and issue | Cause and impact | Implementation and acceptance |
| --- | --- | --- |
| P1 #79 #78 | Two-place database amounts and validators can lose fils even when the UI shows three places. | Forward migration, exact JOD boundaries, repeat-safe approvals and receipts. Replay empty and upgrade populated local data. |
| P1 #79 | main.ts previously enabled Swagger on every non-production value. A misspelled environment could expose docs. Privileged configuration was deferred to first media operation. | Refuse ambiguous hosted configuration, separate key roles, test invalid modes and simulation flags. Verify startup on disposable development. |
| P1 #82 | Snapshot type assertions in valuation can bypass evidence checks on malformed data. | Validate before inference and abstain for incomplete evidence. Keep licensed later holdout pending. |
| P1 #81 | Ambiguous payment/date questions risk unrelated source references. | Bilingual refusal and routing regressions. Require independent and qualified review. |
| P2 #75 #76 #77 #78 | API configuration swaps navigation trees. Connected discovery shows a long form, account hides daily tasks and two Copilots compete. | One primary connected shell, explicit fixtures, persistent tabs, galleries and editable search. Test language, account boundaries, narrow screens and enlarged type. |
| P2 #76 | Discovery lacks a public cover projection. Per-card gallery lookups would scale with page size. | Return one optional processed image ID with results. Test listing state changes, absence and ordering. |
| P2 #76 | Measurement and negation phrases can be misclassified as prices. | Regression tests per language, compare actual seeded retrieval separately. |
| P2 #79 #80 | Hosted CI omits offline AI fixtures. Physical permissions, reviewer revocation and restore lack current end-to-end evidence. | Include fixtures in backend job. Repeat role and recovery tests locally before hosted or device acceptance. |
| P3 #79 | Handoff references older merges. | Keep this file and the entry documents aligned with reviewed commits. |

### Verification ledger

- Local 056 stack, Windows, Node 24.24.0, Core i7-13620H, synthetic inventory. Health HTTP 200. Simulation inventory passed 12 rentals, six areas and ten approximate pins. Eight offline AI fixture tests passed. Prior 353 checks are historical.
- `node tool/benchmark-local.mjs` performs five warmups then 100 sequential GETs per route on loopback including JSON decoding. Milliseconds p50 / p95 / p99 at baseline were health 0.87 / 1.60 / 1.92, listings 6.56 / 10.24 / 12.92 and filtered search 6.13 / 9.38 / 14.54. Zero errors. Small local seed only. No sustained-load inference.
- Pixel 7 emulator, existing debug APK. First launch timed out in Android's activity manager. Capture retained locally. No physical result or three-second startup claim.
- Startup regression suite covers explicit modes, hosted/demo separation and key roles. See [release boundaries](../deployment/runtime.md). The connected build and generated schema must be tested as a matched pair.

### Queue and dependencies

V3.2–3.3 cover identity, routing and connected screens. V3.4 covers money and public projections. V3.5 verifies workflows after schema upgrade. V3.6 covers search, source retrieval, staff signals and valuation. V3.7–3.8 require privacy, measurements, regression and integration. V3.9–3.10 require an operational review and a complete recorded rehearsal. Each increment needs scoped tests, review, release notes and a recoverable commit. No hosted migration, public deployment or main promotion is authorized here.

Run in PowerShell from the Desktop root after inspecting the migration snapshot.

```powershell
. ./tool/desktop.ps1
node tool/verify.mjs backend mobile database ai
py -B -m unittest discover -s backend/scripts/valuation
node backend/scripts/local.mjs start
node backend/scripts/local.mjs seed
node tool/verify.mjs integration
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership
# Second terminal after sourcing desktop.ps1
node backend/scripts/check-fixture-rentals.mjs
node tool/benchmark-local.mjs
node tool/verify.mjs android demo-android
adb devices
```

## V3.4 · JOD precision

Work on `fix/79-jod-precision` follows 28bc95c in #101. [Rollout and recovery](jod-fils.md) covers the forward migration and compatibility limits. Migration 057 passed PostgreSQL 18 fixture replay with a populated 056 upgrade and the existing permission and concurrency cases. The running local stack received a private pre-upgrade backup and a forward migration. Catalogue regeneration found 52 tables, 369 fields, 101 foreign keys and 35 policies. Ten formatter, 46 HTTP and three Flutter precision cases passed locally. The AI agent separately reviewed the amount boundaries. Hosted upgrade and mobile acceptance remain pending.

## V3.2–3.8 · connected and verification work

The active Desktop branch is `feat/76-connected-discovery`. Use `git log --oneline -15` and `git status --short --branch` to locate the exact head. The separate local worktrees under the excluded tools folder hold PR branches. Do not remove them or switch VS Code to them. The private V3 handoff contains logs and screenshots.

- #101 merged as eae53d5, including startup checks, local measurement and CI. #102 merged as 20c41b7 after correcting a stale one-fils expectation on the isolated branch. All five required PR jobs succeeded on each. Main remains a separate release decision.
- #103 contains 835dd88 and 8250e94 for the valuation holdout, bilingual parsing, legal scope and the staff evaluation. The live rule scored 2 TP, 2 FP, 4 TN and 2 FN on ten additional synthetic scenarios labeled by a second Codex agent. The offline comparator is experimental. No evidence of human labeling or real-world accuracy. Local API returned 14 reference areas, 24 sale areas and zero monthly model areas. Monthly inference abstained. No new model was fitted to real observations.
- [Connected routes](v3-connected.md) include 818fc7c, 0f1ade6 and 2c2e211. Migration 058 preserves the old search RPC and projects the first processed public cover. Migration 059 corrects the maximum searchable price and rejects partial fils. After replay and local upgrade the [catalogue](../database/database-overview.md) contains 52 tables, 369 fields, 101 foreign keys, 35 policies, 127 routines and 16 generated diagrams plus the academic view.
- Follow-up commits 9c57d2c, 1675fc4, a95f36e, 500e0ae, c819cba and 3f43eb8 address contracts, discovery, offline map interaction, messaging retry and focus, sign-in, listing review and valuation disclosure. The fixture experience requires explicit debug opt-in. There is no street tile provider. Existing internationalized listing titles are owner content.
- 143437c, ac15428 and 1d81ed1 add readiness, 401 documentation, public cover and authentication tests, and CI checks for [the inventory](../api/endpoint-inventory.md). Local verification passed 182 backend unit tests and 52 HTTP tests. One HTTP test exercises all 124 protected operations without credentials. The 124 requests are not counted as 124 tests. All 56 authenticated GET operations declare no-store. The local readiness probe returned 200. Its scope is the public listing data API.
- The connected suite passed 11 cases after the canonical renewal assertion was updated. The separate bilingual seeded retrieval test passed. Both private photo restore checks passed in the disposable environment. Offline fixtures passed 8 cases and Python valuation passed 12. Do not add focused subsets to aggregate counts.
- Pixel 7 debug emulator evidence includes Home in both directions, Explore, the approximate map and Amman clusters, a renter session, conversation list, active contract, renewal, Copilot entry, saved listings and valuation. One observed cold launch took 9,356 ms, exceeding the target. The original build timed out. No reliable comparative startup or scrolling result is available.
- The same 100-request loopback benchmark after 059 returned p50 / p95 / p99 in ms of 0.57 / 1.01 / 1.16 for health, 4.49 / 6.66 / 9.35 for public listings and 6.31 / 9.26 / 10.30 for filtered discovery. Zero errors. Inventory and concurrent host workload can change between runs. Do not attribute these differences to a particular optimization. A read-only anonymous function scan returned eight rows at 13.874 ms on the small seed.

### Remaining approval and verification gates

All eight issues #75–82 stay open. Repeat the full actor journey with a fresh synthetic property, eligible dates, real pickers on Android and iOS, keyboard and assistive technology, recovery, QR comparison, loss of network, renewal activation and independent staff revocation. Monitor each PR after pushing. Resolve any failing job on its own branch and verify the exact head. Collect staging email, backups, private-media recovery, retention, load and release evidence. Retain all simulation disclosures. The localhost session and restored test data cannot establish commercial readiness.

## V3.7–3.10 · 18 December integration and rehearsal

[Acceptance by requirement](v3-acceptance.md) · [19-category scorecard](v3-scorecard.md) · [Visual evidence](v3-design-system.md) · [Threat model](../security/v3-threat-model.md) · [Recovery](../deployment/v3-recovery.md)

Codex coordinated three parallel agents. Mobile owned the visual QA and map corrections, backend owned the threat model, disposable restore and OpenAPI corrections, and intelligence checked evidence and produced the acceptance register and rubric. The coordinator integrated, reviewed, exercised the Pixel emulator and added readiness regressions and the Python CI step. No project contributor or external reviewer is credited with these checks.

- #103 merged at 0579050 and #104 at c5f86b8. #105 contains the customer workflow changes through 618e557. The follow-up on `fix/79-api-assurance` contains e080d42, 163c45f and 5519f74. Fetch dev and check PR status before resuming. Preserve the separate worktrees. Do not redeploy, promote main or repeat a migration based only on this document.
- The map regression reproduced the invalid-pin count and Amman label overlap. 4eee363 aligned the detail, caption and marker checks and placed the city text clear of the cluster on the tested viewport. All 18 focused cases passed. Standard Flutter finished with 163 passes and 12 gated cases. The 11 connected and one seeded cases passed separately on the local 059 history. The emulator simulation build passed and was installed locally. The ordinary Android group was also exercised earlier.
- The local readiness check initially received a connection refusal during API startup. After HTTP 200 the inventory verified 12 synthetic rentals, six areas and ten pins. The emulator recovered the listing read and restored the renter session using separate retry actions. Codex inspected messages and offers without technical IDs, bilingual dark Home at 200% text, the rebuilt Arabic and English map, Amman groups of three, four and three, renter logout and owner sign-in. The owner saved a synthetic Amman draft and the detail view returned the exact 312.125 JOD monthly rent. Device settings were restored. A measured cold debug launch took 8,457 ms. Neither observation meets the target.
- Four OpenAPI errors failed the response shape assertion before the corrections. All 709 documented error responses now match the JSON envelope in the exported spec. The success response for document verification remains HTML. The backend group passed with 182 unit and 54 HTTP cases, lint, build and both contract checks. The readiness regressions now hold an upstream call unresolved and check expiry on failure, recovery and a later failure. Also smoke test discovery after deployment because readiness alone cannot attest the listing RPC.
- The database agent repeated the disposable PostgreSQL 18 archive restore through 059, including actor isolation and seven restored suites. The Python tests require NumPy 2.5.4. With site packages disabled the import failed as expected. With the pinned dependency all 12 passed. CI now runs these alongside the eight JS fixtures. Private evidence includes an engineering PDF, the 17-page database and 30-page architecture atlases, APK with checksum, logs and local screenshots.
- Codex posted evidence to GitHub issues #75–82. All eight remain open. No main release, hosted schema update, real payment, identity integration or binding signature was performed. See the scorecard for the nine gate counts. The next priority is a presentation-device rehearsal across all five roles, followed by the independent and hosted checks above.

## V3.10 · connected actions follow-up

PR #105 merged as 64bc143 and #106 as 26c1830 after the required checks. On the API assurance branch all 11 local connected cases and the single separate seeded search case passed again. The five roles are automated fixtures. This is distinct from the following manual rehearsal on an Android 17 Pixel 7 emulator.

The owner entered a monthly price of 312.125 JOD, selected two amenities and opted into an approximate location. The system picker supplied an existing project image. The emulator showed the cover, submission of synthetic evidence and the publication review. The public response contained the exact price and processed cover ID, with no owner or street address fields. A separate simulated reviewer matched the new listing reference and approved the simulation evidence. The renter opened the cover fullscreen, saved the listing, sent a message, requested a viewing and submitted the first offer. Private screenshots 38–80 record this partial rehearsal.

The rehearsal reproduced two problems. The narrow conversation toolbar hid part of the refresh action. The detail screen still offered Save immediately after the confirmed write, and a delayed error could reach the next account. Branch `fix/77-connected-actions` addresses both in 608dccb and 79a0c3b. Twenty focused tests passed locally. The toolbar covers English, Arabic, narrow dimensions and enlarged text. Favorite confirmations come from successful authenticated writes or reads. A complete favorites refresh reconciles external deletion. Until a read or write confirms the listing, the app offers an idempotent save. No per-card membership request was added.

Use `gh pr list --state all --head fix/77-connected-actions` to locate this increment, then compare `git rev-parse HEAD origin/dev`. Resume from the latest verified dev merge. Run `node tool/verify.mjs mobile demo-android` for a new build. The private progress record identifies the exact APK checked, final test counts and latest actions. Full five-role and presentation-device acceptance, hosted verification, independent review and the other gates above remain open.

## V3.10 · agreement list correction

PR #107 merged as af2f54b and the dev workflow passed. The revised APK passed 171 standard Flutter tests. The emulator showed all three conversation controls, confirmed saves and collection assignment. The owner replied to the renter, confirmed the appointment and countered at 315.250 JOD. After renter acceptance of revision two the listing disappeared from public discovery. All twelve original demonstration rentals still passed the inventory check.

A one-fils agreement revision exposed a stale list summary. The contract row preserved the accepted offer while the current version had moved to 315.251 JOD. The owner saw 315.250 in the list and 315.251 in the detail. Both participants reviewed version two and completed separate local simulated signing challenges. Branch `fix/78-current-agreement-terms` embeds the newest version amount and dates in the participant query. The corrected list showed 315.251 on the emulator. No authorization, migration or historical agreement change. The ordinary backend group passed 183 unit and 54 HTTP cases. All 11 connected tests passed with new assertions on both participant summaries after competing proposals. Earlier subsets are superseded. Together with 171 standard Flutter, one seeded retrieval, eight JS fixture and 12 Python cases, the latest separate passes total 440 across related builds.

Use `gh pr list --state all --head fix/78-current-agreement-terms` to identify the review, fetch origin and resume on the verified dev merge. Check the private handoff for later evidence. Keep all eight issues open until the remaining gates in the acceptance register are satisfied. A debug cold launch of the revised APK took 7,963 ms, still over target. This local exercise does not establish production readiness.

### Verification of the signed copy and activation

The list reflects the latest proposed draft. In the detail payload the base fields preserve the original terms until activation, while the selected version supplies the draft displayed on screen. After activation the signed terms become effective on the base contract. The connected regression now checks both participants’ list and detail values against the signed rent and dates after activation. All 11 connected cases passed again.

The emulator saved the same synthetic agreement twice from the participant screen. Each two-page file had 168,690 bytes. Both reopened and byte comparison succeeded. All four QR images decoded to the same loopback verifier. The isolated browser received a non-cacheable response and the displayed digest matched the downloaded bytes. Both originals passed and changing one byte in memory produced a mismatch. This exercise used local files and a software decoder. Physical camera and hosted acceptance remain outstanding.

## V3.10 · read-only history and mobile review

PR #108 merged into dev at 27bc0a1 after the participant query fix fe37fac and post-activation assertions c8b4653. On `fix/78-agreement-review-layout`, 9fa9be8 clarifies previous decisions, accepted offer revisions and signing prompts. A former draft could offer changes to the latest version. Active leases still displayed renewal options against older dates. The latter failed in both languages before 5e34227. The corrected selection hides review, proposal and renewal actions against earlier terms. Returning to current terms restores the appropriate controls. Independent Codex review confirmed both fixes. The widget fixture does not distinguish per-version note contents.

Ten focused cases passed. The full mobile gate passed 179 standard cases with twelve service-dependent cases gated. Separate passes from the related builds total 448 across the seven test groups above. Do not count the focused cases again. Confirm with `node tool/verify.mjs mobile demo-android` and run the documented connected and seeded suites with their matching local services. See the [design notes](v3-design-system.md), [acceptance register](v3-acceptance.md) and [open gates](v3-scorecard.md).

Locate the PR with `gh pr list --state all --head fix/78-agreement-review-layout`. Compare `git log -1 origin/dev` after fetching. Resume with the private rehearsal record. Use an eligible synthetic tenancy for activation, inspection, rent, maintenance and renewal. Preserve later start dates and the host clock. Verify independent appeal review and revoked access on the same candidate before claiming five-role coverage.

## V3.11 · connected frontend overhaul and full local verification (18 December)

Branch `feat/75-connected-app-overhaul` pushed to `origin` (ancestor `origin/dev` `c97bc54` including backend PR #115 Property History redaction and contract revision concurrency). See [frontend-review-handoff.md](frontend-review-handoff.md) for the complete 32-file inventory, visual evidence, and remaining gates.

- Resolved the 320px/200% Arabic RTL moderation dropdown overflow (`b3b46c1`), added `AppSurfaceTokens`, reduced-motion dark skeletons, Home Featured carousel + dynamic neighborhood strip, Explore horizontal search pill, `ArchitecturalPatternBand` cover fallback, icon-paired amenities, `SliverAppBar` Property Details with sticky price+CTA bar, and 3-decimal JOD map pins (`7f50f7b`, `e8f5333`).
- Updated `backend/scripts/check-fixture-rentals.mjs` to validate synthetic inventory by deterministic fixture UUIDs, bilingual content, 3-decimal JOD precision, and public-only projection without requiring a `[Demo]` title prefix, backed by 6 unit tests in `backend/scripts/check-fixture-rentals.test.mjs` (`5f710c3`).
- Local verification on the combined candidate passed: `node tool/verify.mjs mobile` (0 analyzer issues, **200 passed**, 12 service-gated skipped), `node tool/verify.mjs integration` (**11/11 connected Flutter tests** + 2 private photo restore checks), `AJERNI_SEARCH_DEMO=1 flutter test test/fixture_rental_retrieval_test.dart` (**1/1** — all 12/12 skips verified), `node tool/verify.mjs backend` (`oxlint` 0 errors, **201 unit**, **62 HTTP e2e** incl. invalid-Bearer 401 sweep across all 124 private operations, `openapi:check` 131 ops), `node tool/verify.mjs database` (PG 18 replay through 059, 41 SQL suites, 8 concurrency race checks), `node tool/verify.mjs ai` (8/8 JS fixtures), Python valuation (13/13), `node tool/benchmark-local.mjs` (0 errors; p95 2.35 / 35.18 / 21.91 ms), `node tool/verify.mjs demo-android` (APK built), and live Pixel 7 emulator rehearsal across 4 synthetic actors (Guest, Renter Profile/Messages/Offers/Active Contract/Property History/Maintenance, Owner Profile & `My listings`, Staff Reviewer Profile & `Listing moderation` queue, and Outsider privacy isolation).
- Draft PR [#116](https://github.com/marwan-workspace/ajerni/pull/116) (`feat/75-connected-app-overhaul` → `dev`) passed `metadata`, `backend`, `postgres-policies`, `local-backend`, and `mobile` after Codex fixed the PR body's `Tracking issue #75` line.
- Independent code review findings addressed: switched `tool/benchmark-load.mjs` DB sampling to non-blocking `execFileAsync` (500 total requests, max 25 concurrent workers: Wave 1 691.61 req/s p95 25.78 ms; Wave 2 958.65 req/s p95 34.75 ms; 0 errors, 22/100 PG conns, 0 waiting locks, 0 deadlocks; sustained-load acceptance remains pending), expanded `backend/scripts/verify-endpoint-permissions.mjs` to 8/8 live read + write-denial groups across all 5 synthetic actors, added `ApiErrorResponse` assertions to invalid-Bearer `auth-boundaries.e2e-spec.ts` (2/2 PASS), and added `mounted`/cancel guard + tooltip to the `FR-07` map radius shortcut (`14/14` discovery/polish tests PASS).
- Final connected APK rebuilt from the reviewed code (`node tool/verify.mjs demo-android` PASS): `build/app/outputs/flutter-apk/app-debug.apk` (`189,715,250` bytes, SHA-256 `5BDDCF4F387E407C8499DBBD66CCFE59A6EFBDDFCC4A4ED1556069E92445CA9C`).
- Read-only hosted Supabase inspection (`afyuwvxtygaxjrcopxyh`, `ap-southeast-1`, PG 17.11) reported hibernated state / postgres password auth failure; no hosted writes attempted.
- **Marwan-owned, awaiting results:** physical-device testing, manual 5-actor customer walkthrough, presentation-device PDF/QR/photo checks, staging access/restore drill, external legal/AI-data reviewer coordination, and separate `main` release decision.

## V3.12 · PR #116 merge, 24-group permission matrix, sustained-load benchmark & issues #75–#82 reconciliation (19 December)

PR [#116](https://github.com/marwan-workspace/ajerni/pull/116) merged into `dev` as `a50e358` (head `d7d235e`, all hosted checks green: `metadata`, `backend`, `postgres-policies`, `local-backend`, `mobile`). Branch `test/79-endpoint-load-and-issue-reconciliation` created from `origin/dev` (`a50e358`):

- Expanded `backend/scripts/verify-endpoint-permissions.mjs` to cover **all 24 API groups / 85 live operations** (**12/12 PASS**) against real NestJS + Supabase Auth + PostgreSQL 18 RLS using all 5 synthetic actors (`owner`, `renter`, `outsider`, `reviewer`, `appeal`), including disposable CRUD round-trips with outsider DELETE survival verification, participant-only `application/pdf` download + outsider denial, PR #115 Property History `{kind, recordedAt}` redaction, `Cache-Control: no-store`, and real 403/404 write/mutation denials.
- Added `tool/benchmark-sustained-load.mjs` and executed a **60.01 s steady-state sustained-load test** (after 5.02 s warmup of 5,482 reqs) at **20 concurrent workers** across **8 mixed public + authenticated JWT routes**: **92,811 requests** (**1,546.57 req/s**), **0 errors** (0.0000%), p50 `13.21 ms`, p95 `20.43 ms`, p99 `26.47 ms`, max `61.78 ms`, flat 10-second interval p95 (`19.08–22.89 ms`), PG 18 peak `22/100` connections, **0 waiting locks**, **0 deadlocks**, `85,062` commits, `100%` buffer cache hit. (Local loopback disposable stack only; hosted staging sustained-load remains Marwan-owned.)
- Added criterion-by-criterion reconciliation register for issues #75–#82 in [issues-75-82-reconciliation.md](issues-75-82-reconciliation.md) and posted accurate evidence updates on all 8 GitHub issues while keeping all 8 open pending Marwan-owned physical-device, staging, and external legal/AI-data gates.

## V3.13 · FR-10/AI-05 search predicates end-to-end, FR-07 map viewport sync & external acceptance kit (19 December)

PR [#117](https://github.com/marwan-workspace/ajerni/pull/117) merged into `dev` as `cc09305` (all hosted checks green). Branch `feat/76-search-predicates-and-map-sync` created from `origin/dev` (`cc09305`):

- **Database & API (`FR-10` / `AI-05`):** Added forward migration `supabase/migrations/202612190060_discovery_search_predicates.sql` (`bedrooms`, `bathrooms`, `area_sqm`, `property_type` on `ajerni_internal.listing_discovery` + partial indexes + `search_listing_cards_v2` + owner-only `set_owned_listing_specs`), SQL regression suite `supabase/tests/g6-discovery-search-predicates.sql`, NestJS DTO/service filtering + OpenAPI/inventory regeneration (`node tool/verify.mjs backend` **PASS**: 201 unit, 62 HTTP e2e, `openapi:check` PASS; `node tool/verify.mjs database` **PASS**: PG 18 replay 001–060, 42 SQL suites, 8 concurrency race checks).
- **Flutter Bilingual Search & Map Sync (`FR-10`, `AI-05`, `FR-07`):** Extended `listing_search_interpreter.dart` (English, Arabic, Eastern Arabic numerals, dual forms, mixed-language queries, property-type negation, manual filter preservation), wired visible editable filter controls in `PublicDiscoveryScreen`, and added `Search this map area` viewport-to-list synchronization in `ListingAreaMap` snapping to even-grid approximate coordinates. Verified with `test/search_predicates_and_map_sync_test.dart` (**6/6 PASS**) and `node tool/verify.mjs mobile` (**206/206 standard Flutter tests PASS**, 12 service-gated skips).
- **Sustained-load script hardening & External Kit:** Fixed async interval sample draining in `tool/benchmark-sustained-load.mjs` and created [staging-and-ai-acceptance-kit.md](staging-and-ai-acceptance-kit.md) (hosted staging un-hibernate/restore/load runbook, 12 unseen bilingual Legal Copilot prompts, 6 unseen bilingual NL search prompts, and permitted rental data / False Listings Detection checklists).
- **Connected APK rebuilt (`node tool/verify.mjs demo-android` PASS):** `build/app/outputs/flutter-apk/app-debug.apk` (`189,727,140` bytes, SHA-256 `A756CFFFCB83C6016ED8E98455266982629A87786B071DF50921C0C0A23A82D9`).

## V3.14 · Owner property specifications editor & 133-operation permission reconciliation (19 December)

PR [#118](https://github.com/marwan-workspace/ajerni/pull/118) merged into `dev` as `fabc8d7` (PRs #115–#118 all merged with green hosted checks). Branch `feat/76-owner-listing-specs-and-op-matrix` created from `origin/dev` (`fabc8d7`):

- **Database & Backend API (`FR-05`, `FR-10`):** Added forward migration `supabase/migrations/202612190061_read_owned_listing_specs.sql` (`public.read_owned_listing_specs`, owner-only `SECURITY DEFINER`, preserving null specs on legacy listings), exposed `GET/PUT /api/v1/properties/mine/:id/specs` (`Cache-Control: no-store`, `SupabaseAuthGuard`, validated `OwnedListingSpecs` DTO), added `@Transform` empty-string query guards in `public-property.dto.ts`, regenerated OpenAPI/inventory (**133 ops / 106 paths / 24 groups / 126 Bearer / 57 authenticated GET `no-store`**), and added `backend/test/owner-listing-specs.e2e-spec.ts` + extended `supabase/tests/g6-discovery-search-predicates.sql`.
- **Flutter Owner Editor & Public Display:** Added `OwnedListingSpecs` + `readSpecs`/`saveSpecs` in `listing_discovery_repository.dart`, wired the specification editor (`0..20` bedrooms/bathrooms, `10..10000` m² with Arabic numeral support, all 8 property types) into both `OwnerListingDiscoveryScreen` (with read-only mode for non-editable statuses) and `_OwnerDraftEditor` (lazy-loading existing draft specs with fail-closed retry + `_createdId` retry guard), and rendered persisted specs on `ListingDetailSummary` and `PublicListingCard` while omitting nulls. Added 7 focused tests in `test/owner_listing_specs_test.dart`.
- **Independent Code Review & Remediation:** Addressed all 10 findings from the independent `code-reviewer` audit (1 Critical existing-draft stale-null overwrite bug, 3 Required dropdown/cleanup/status-gating issues, and 6 Optional improvements).
- **Operation-by-Operation Permission Matrix:** Replaced group-only accounting with generated 133-row operation-by-operation tracking (`backend/scripts/generate-permission-matrix.mjs` → `docs/api/endpoint-permission-matrix.md`): L1 `126/126` 401; L2 `3` auth + `2` public mocked e2e; L3 **95 / 133** distinct live operations (`74` authorized success, `65` outsider/role denial, `44` both, **38 / 133** explicitly listed as not yet executed in L3).
- **Full Candidate Verification:** `node tool/verify.mjs backend database mobile demo-android` **PASS** (201 unit, 65 HTTP e2e, PG 18 001–061 + 42 SQL suites + 8 race checks, 0 Flutter analyzer issues, **213/213** standard Flutter tests, APK `build/app/outputs/flutter-apk/app-debug.apk` `189,742,765` bytes, SHA-256 `E7A2D80F575AB97E45F07ED53768C9487D68A9467C9C15B78E475E5E8C39B92D`).

## V3.15 · Complete 133/133 live operation matrix, isolated PG 18 restore drill, hosted staging inspection & phone APK prep (19 December)

PR [#119](https://github.com/marwan-workspace/ajerni/pull/119) merged into `dev` as `6b1754b` (PRs #115–#119 all merged with green hosted checks). Branch `test/79-full-op-coverage-and-staging-checks` created from `origin/dev` (`6b1754b`):

- **Complete 133 / 133 Live Operation Coverage (`FR-29`):** Expanded `backend/scripts/verify-endpoint-permissions.mjs` with isolated disposable lifecycle fixtures (fresh synthetic signup confirmed via Mailpit + full disposable listing lifecycle archived/marked rented in `finally` so public discovery stays clean; Checks 2–5 clean up temporary rows in `finally` blocks) and regenerated `docs/api/endpoint-permission-matrix.md` via `backend/scripts/generate-permission-matrix.mjs`:
  - `node backend/scripts/verify-endpoint-permissions.mjs`: **15 / 15 PASS** against real NestJS + Supabase Auth + PostgreSQL 18 RLS + local Storage + Mailpit across all 5 synthetic actors, followed immediately by `node backend/scripts/check-fixture-rentals.mjs` (**PASS**, 12 synthetic rentals across 6 areas, 10 pins).
  - Coverage: **133 / 133** OpenAPI operations executed live in L3 (**0 uncovered**), **133 / 133** authorized success, **102 / 126** private operations with live authenticated outsider/role denial (`403`/`404` or composite-key/RLS isolation, including real-ID outsider & conflict-of-interest checks). The remaining 24 private operations are self-scoped `/me`, personal list/preferences, or stateless authenticated AI/access-check routes (all verified by L1 `126/126` `401` + L4 `42` PG 18 SQL RLS suites), and the `7` public routes are explicitly documented with role denial N/A.
- **Accessible Hosted Staging Inspection (`afyuwvxtygaxjrcopxyh`):** Live read-only MCP checks on `marwanshashtari's Project` (`ap-southeast-1`, `https://afyuwvxtygaxjrcopxyh.supabase.co`, PG `17.11.0.003`, `status: ACTIVE_HEALTHY`): `list_projects`, `get_project_url`, and `list_edge_functions` (`[]`) **PASS**; `get_advisors` (`security`/`performance`) **BLOCKED** (project `62474494` hibernated); `list_migrations`, `list_tables`, and `list_extensions` **BLOCKED** (`FATAL: 28P01` password auth failure for `postgres` and `supabase_read_only_user`). Recorded PG `17.11` vs. local/CI PG `18` version gap in [staging-and-ai-acceptance-kit.md](staging-and-ai-acceptance-kit.md). No hosted writes performed.
- **Isolated Disposable PG 18 Backup & Restore Drill:** `powershell.exe -NoProfile -File supabase/tests/Test-LocalMigrations.ps1 -PostgresBin $env:AJERNI_POSTGRES_BIN -VerifyRestore` **PASS (65s)** — full `001–061` database dump restored into an isolated disposable PG 18 target with actor isolation and 7 restored fixture suites passing. Private Storage WebP restore remains verified separately via `node tool/verify.mjs integration` (`2/2 PASS`).
- **Physical Android Phone Build Prepared (Installation & USB Deferred to Tomorrow):** Prepared gitignored `.ajerni-local-supabase/android-phone-demo.json` (`127.0.0.1:54321` & `127.0.0.1:3000/api/v1`) and built phone APK from `6b1754b`: `.ajerni-local-supabase/ajerni-phone-debug.apk` (`189,742,759` bytes, SHA-256 `83958E5D8540EA41A18218ED3F05EE0674CF901049E75D8A6A4CCFBAA53C9B49`). Confirmed no Android phone connected tonight (`adb devices -l` empty); installation, `adb reverse` setup, and physical-device checks remain **Marwan-owned, pending tomorrow**.
- **Handoff Reconciliation:** Rewrote [frontend-review-handoff.md](frontend-review-handoff.md) around merged `dev` (`6b1754b`) with exact phone resume commands (including `adb reverse --remove tcp:3000` for genuine failed-message retry), updated [issues-75-82-reconciliation.md](issues-75-82-reconciliation.md), and kept all 8 issues (#75–#82) open pending Marwan-owned physical-device, hosted staging, and external legal/AI-data gates.
