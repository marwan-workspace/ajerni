# Ajerni V3 execution record

17 December 2026 · engineering checkpoints, independent of published versions.

## Recovery

Use the consolidated Desktop checkout. Start with `git status -sb`, `git log -5 --oneline --decorate`, `git fetch origin --tags`, `gh pr list` and `gh issue list`. Confirm the current author, active GitHub identity and remote before publishing. Keep private reports, local settings, synthetic account material, screenshots and builds out of Git. Read the [demo guide](gp1-demo.md) and [local CI](local-ci.md). Use the head of the named branch or the subsequent merge on dev. This document records preceding commits to avoid self-referential hashes.

## V3.1 · baseline and release controls

Started on clean dev at 86780e2ddd3e74a78db83fd29d3e1edddb7262f1 (#99), main 8f4376ca9832c2f24858dbeb902cb8fb4785104b (#100). No stash or open PR. Two older rehearsal branches remain preserved. Both last push checks succeeded. Zero open Dependabot or secret-scanning alerts at inspection. Code-scanning API returned no analysis. No new release or tag. Eight issues #75–82 remain open. Earlier references to #84, #93 and #96 describe prior checkpoints. See [traceability](../requirements/traceability.md) and [existing status](feature-status-matrix.md).

Branch `chore/79-v3-engineering-baseline` · FR-29, REL-01/02. Codex coordinated architecture, security, CI, performance and evidence. Three concurrent agents audited the mobile UX and integration, API and database, and intelligence features. Implementation uses disjoint file ownership in the Desktop checkout. Only the coordinator stages commits. Independent review and hosted gates remain necessary. No contributor device or legal review is implied.

### Baseline and priorities

| Priority and issue | Cause and impact | Implementation and acceptance |
| --- | --- | --- |
| P1 #79 #78 | Two-place database amounts and validators can lose fils even when the UI shows three places. | Forward migration, exact JOD boundaries, repeat-safe approvals and receipts. Replay empty and upgrade populated local data. |
| P1 #79 | main.ts previously enabled Swagger on every non-production value. A misspelled environment could expose docs. Privileged configuration was deferred to first media operation. | Refuse ambiguous hosted configuration, separate key roles, test invalid modes and demo flags. Verify startup on disposable development. |
| P1 #82 | Snapshot type assertions in valuation can bypass evidence checks on malformed data. | Validate before inference and abstain for incomplete evidence. Keep licensed later holdout pending. |
| P1 #81 | Ambiguous payment/date questions risk unrelated source references. | Bilingual refusal and routing regressions. Require independent and qualified review. |
| P2 #75 #76 #77 #78 | API configuration swaps navigation trees. Connected discovery shows a long form, account hides daily tasks and two Copilots compete. | One primary connected shell, explicit fixtures, persistent tabs, galleries and editable search. Test language, account boundaries, narrow screens and enlarged type. |
| P2 #76 | Discovery lacks a public cover projection. Per-card gallery lookups would scale with page size. | Return one optional processed image ID with results. Test listing state changes, absence and ordering. |
| P2 #76 | Measurement and negation phrases can be misclassified as prices. | Regression tests per language, compare actual seeded retrieval separately. |
| P2 #79 #80 | Hosted CI omits offline AI fixtures. Physical permissions, reviewer revocation and restore lack current end-to-end evidence. | Include fixtures in backend job. Repeat role and recovery tests locally before hosted or device acceptance. |
| P3 #79 | Handoff references older merges. | Keep this file and the entry documents aligned with reviewed commits. |

### Verification ledger

- Local 056 stack, Windows, Node 24.24.0, Core i7-13620H, synthetic inventory. Health HTTP 200. Demo inventory passed 12 rentals, six areas and ten approximate pins. Eight offline AI fixture tests passed. Prior 353 checks are historical.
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
node backend/scripts/check-demo-rentals.mjs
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
