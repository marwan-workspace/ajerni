# Ajerni Engineering Handoff & Verification Record

## Merged on dev

See the [post-merge results](v3-execution-state.md) for c39f9c8, the 137-operation matrix and emulator coverage. Both PRs are merged. Previous build and acceptance records below are historical.

## 22 December 2026 · Pre-merge integration candidate

Use [PR #122](https://github.com/marwan-workspace/ajerni/pull/122) for the combined design and connected workflows. [Review notes and test boundaries](pr121-ci-recovery.md) supersede the earlier app, APK and API counts below. Confirm the latest GitHub checks and use a fresh build for device acceptance.

**Updated:** 19 December 2026 (Asia/Amman) · **Target Reviewer:** Codex / Marwan
**Scope:** Current reconciled engineering, verification, Android phone preparation, and hosted staging status following merged PRs **#115–#119** on `dev` (`6b1754b`), plus follow-up verification branch `test/79-full-op-coverage-and-staging-checks`. No credentials, private keys, or private PDFs included.

---

## 1. Current Git & Build State

| Field | Value |
| --- | --- |
| **Checkout path** | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni` |
| **Latest confirmed `origin/dev`** | `6b1754b7ce94eb84f978f5b42649ab3fdab8039b` (PRs #115 `c97bc54`, #116 `a50e358`, #117 `cc09305`, #118 `fabc8d7`, #119 `6b1754b` all merged with green hosted checks) |
| **Active verification branch** | `test/79-full-op-coverage-and-staging-checks` (branched from `origin/dev` `6b1754b`) |
| **Android Emulator APK (`10.0.2.2`)** | Built from `a7b750a` / `6b1754b` (`189,742,765` bytes · SHA-256 `E7A2D80F575AB97E45F07ED53768C9487D68A9467C9C15B78E475E5E8C39B92D`; note the subsequent phone build below overwrote `build/app/outputs/flutter-apk/app-debug.apk` — regenerate emulator APK via `node tool/verify.mjs demo-android` if needed) |
| **Android Physical Phone APK (`127.0.0.1` USB reverse)** | `.ajerni-local-supabase/ajerni-phone-debug.apk` (also at `build/app/outputs/flutter-apk/app-debug.apk`), built from `6b1754b` using gitignored `.ajerni-local-supabase/android-phone-demo.json` (`189,742,759` bytes · SHA-256 `83958E5D8540EA41A18218ED3F05EE0674CF901049E75D8A6A4CCFBAA53C9B49`) |
| **Debug cleartext policy** | Verified in `android/app/src/debug/res/xml/debug_network_security.xml` (`localhost`, `127.0.0.1`, `10.0.2.2` permitted in debug only; `base-config cleartextTrafficPermitted="false"`) |
| **Physical phone status** | Postponed until tomorrow (no Android phone connected tonight; installation, USB reverse, and physical checks remain **Marwan-owned, pending**) |
| **Design & Academic Docs** | Marwan accepted the current frontend appearance (visual refinement deferred). Academic Word documents and GP discussion materials remain deferred. |

---

## 2. Merged PR Ledger on `dev`

| PR | Merge SHA | Summary | Hosted CI |
| --- | --- | --- | --- |
| [#115](https://github.com/marwan-workspace/ajerni/pull/115) | `c97bc54` | Backend Property History `{kind, recordedAt}` redaction + `expectedVersionId` contract revision concurrency | All required checks PASS |
| [#116](https://github.com/marwan-workspace/ajerni/pull/116) | `a50e358` | Connected Flutter frontend overhaul (`AppSurfaceTokens`, RTL/320px/200% fixes, skeleton loaders, `FR-07` map radius shortcut), UUID-based simulation inventory checker | All 5 checks PASS |
| [#117](https://github.com/marwan-workspace/ajerni/pull/117) | `cc09305` | Initial live 5-actor permission matrix, 60s / 92,811-request local sustained-load benchmark, issues #75–#82 reconciliation | All 5 checks PASS |
| [#118](https://github.com/marwan-workspace/ajerni/pull/118) | `fabc8d7` | `FR-10` / `AI-05` search predicates end-to-end (migration `060`, API/OpenAPI, bilingual interpreter, editable UI filters), `FR-07` `Search this map area` viewport sync, external acceptance kit | All 5 checks PASS |
| [#119](https://github.com/marwan-workspace/ajerni/pull/119) | `6b1754b` | Owner property specification editor end-to-end (migration `061`, `GET/PUT /properties/mine/:id/specs`, owner forms + public card/detail display) & 133-row operation-by-operation permission matrix | All 5 checks PASS |

---

## 3. Current Verification Ledger (Dated & Separated by Environment)

| Check | Command | Tested State / Date | Outcome | Exact Evidence |
| --- | --- | --- | --- | --- |
| **Backend lint, unit, HTTP e2e & OpenAPI** | `node tool/verify.mjs backend` | `a7b750a` / `6b1754b` (19 Dec) | **PASS** (25.5s) | `oxlint` 0 errors; **201/201** unit (12 suites); **65/65** HTTP e2e (5 suites, incl. `owner-listing-specs.e2e-spec.ts` + 126/126 `auth-boundaries.e2e-spec.ts`); `openapi:check` **133 ops / 106 paths / 24 groups / 57 authenticated GET `no-store`** |
| **PostgreSQL 18 migrations, RLS & concurrency** | `node tool/verify.mjs database` | `a7b750a` / `6b1754b` (19 Dec) | **PASS** (31s) | PG 18 replay `001–061`, populated 057 upgrade, **42 SQL suites** (incl. `g6-discovery-search-predicates.sql`), 8 concurrency race checks |
| **Isolated disposable PG 18 backup & restore drill** | `Test-LocalMigrations.ps1 -VerifyRestore` | `6b1754b` (19 Dec) | **PASS** (65s) | Full `001–061` dump restored into isolated disposable PG 18 target; actor isolation + 7 restored fixture suites passed |
| **Standard Flutter analysis & tests** | `node tool/verify.mjs mobile` | `a7b750a` / `6b1754b` (19 Dec) | **PASS** (75.4s) | 0 analyzer issues; **213/213** passed, 12 service-gated skips (verified separately below) |
| **Connected Flutter integration & private photo restore** | `node tool/verify.mjs integration` | `5f710c3` (merged in `#116`, 18 Dec) | **PASS** (161.9s) | **11/11** connected Flutter tests (`local_connected_smoke_test.dart`) + **2/2** private inspection/maintenance Storage WebP restore checks |
| **Seeded bilingual retrieval (skip 12/12)** | `AJERNI_SEARCH_DEMO=1 flutter test test/fixture_rental_retrieval_test.dart` | `5f710c3` (merged in `#116`, 18 Dec) | **PASS** | **1/1** passed — all 12/12 service-gated skips verified |
| **Offline AI & Python valuation** | `node tool/verify.mjs ai` + `py -B -m unittest discover -s backend/scripts/valuation` | `80efb38` (merged in `#116`, 18 Dec) | **PASS** | **8/8** JS AI fixtures + **13/13** Python valuation tests |
| **Local 60s sustained-load & PG 18 lock-wait benchmark** | `node tool/benchmark-sustained-load.mjs --duration=60 --concurrency=20 --warmup=5 --sample-interval=10` | `a50e358` + `d2cc574` (19 Dec) | **PASS** (local loopback only) | **92,811** steady-state reqs (**1,546.57 req/s**), **0 errors**, p50 `13.21 ms`, p95 `20.43 ms`, p99 `26.47 ms`, PG 18 peak `22/100` conns, **0 waiting locks**, **0 deadlocks**, `100%` buffer cache hit |
| **Live 5-actor 133-operation permission suite** | `node backend/scripts/verify-endpoint-permissions.mjs` + `generate-permission-matrix.mjs` | `6b1754b` + `test/79-full-op-coverage-and-staging-checks` (19 Dec) | **PASS** (15/15) | **133/133** ops executed live (`0` uncovered): **133/133** authorized success, **102/126** private ops live outsider/role denial (`24` self-scoped/utility routes covered by L1 401 + L4 42 PG 18 SQL RLS suites; `7` public routes role denial N/A). See [endpoint-permission-matrix.md](../api/endpoint-permission-matrix.md) |
| **Physical Android phone APK build** | `flutter build apk --debug --no-pub --dart-define-from-file=.ajerni-local-supabase/android-phone-demo.json` | `6b1754b` (19 Dec) | **PASS** (74.5s) | `.ajerni-local-supabase/ajerni-phone-debug.apk` (`189,742,759` bytes, SHA-256 `83958E5D...53C9B49`) |

---

## 4. Hosted Supabase Staging Inspection (Live 19 December 2026)

Read-only MCP inspection against `afyuwvxtygaxjrcopxyh` (`marwanshashtari's Project`, `ap-southeast-1`, URL `https://afyuwvxtygaxjrcopxyh.supabase.co`, `status: ACTIVE_HEALTHY`, database engine **PostgreSQL `17.11.0.003`**):

| Check | Status | Actual Output |
| --- | --- | --- |
| `list_projects` / `get_project_url` | **PASS** | Confirmed project ref `afyuwvxtygaxjrcopxyh`, region `ap-southeast-1`, PG `17.11.0.003` (note PG 17 vs. local/CI PG 18 engine difference) |
| `list_edge_functions` | **PASS** | `[]` (no rogue/untracked Edge Functions deployed) |
| `get_advisors` (`security` & `performance`) | **BLOCKED** | `HttpException: Project 62474494 is currently hibernated and will wake on next supported request` |
| `list_migrations` | **BLOCKED** | `FATAL: 28P01: password authentication failed for user "postgres"` |
| `list_tables` / `list_extensions` | **BLOCKED** | `FATAL: 28P01: password authentication failed for user "supabase_read_only_user"` |

No hosted writes, credential rotations, deployments, or destructive operations were attempted. Exact un-hibernation and verification steps for Marwan are in [staging-and-ai-acceptance-kit.md](staging-and-ai-acceptance-kit.md).

---

## 5. Resuming Android Phone Testing Tomorrow

### Restart Local Services & Connect Phone over USB
```powershell
cd "C:\Users\user\Desktop\marwan-workplace (github)\ajerni"
. ./tool/desktop.ps1

# 1. Start local Supabase (preserves existing data) & check health
node backend/scripts/local.mjs start
# 2. Start local simulation API in a dedicated terminal
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership

# 3. Plug in Android phone with USB debugging enabled and verify device
adb devices -l
adb reverse tcp:3000 tcp:3000
adb reverse tcp:54321 tcp:54321

# 4. Install the pre-built phone APK (SHA-256: 83958E5D8540EA41A18218ED3F05EE0674CF901049E75D8A6A4CCFBAA53C9B49)
adb install -r .ajerni-local-supabase/ajerni-phone-debug.apk
```
- **Synthetic credentials file (private, gitignored):** `.ajerni-local-supabase/gp1-fixture-users.json` (`owner`, `renter`, `outsider`, `reviewer`, `appeal`). Never commit or share.
- **Phone-browser health smoke:** Open `http://127.0.0.1:3000/api/v1/health` in Chrome on the phone → confirm `{"status":"ok","service":"ajerni-api",...}`.
- **Genuine failed-message retry test over USB reverse:** Because USB `adb reverse` stays reachable even when mobile data/Wi-Fi are off, simulate real network loss on the PC while the phone conversation is open:
  1. Run `adb reverse --remove tcp:3000` on the PC.
  2. Tap **Send** in the phone app → confirm the app retains the draft message and displays the retry state (server receives 0 messages).
  3. Restore connectivity with `adb reverse tcp:3000 tcp:3000` on the PC.
  4. Tap **Retry** once → confirm **exactly one** message is delivered to both participants and outsider remains denied.

---

## 6. Pending Marwan-Owned & External Acceptance Gates

All 8 GitHub issues (**#75–#82**) remain **OPEN** pending the gates below (identity, ownership, signing, and rent/deposit payments remain explicitly simulated within GP1 scope):
1. **Physical Android / iOS device acceptance (`#75`, `#76`, `#78`, `#79`):** Phone walkthrough, native photo picker, repeat native PDF Downloads SHA-256 + 1-byte edit rejection, physical camera QR scan, TalkBack/VoiceOver, RTL/200% text, `--profile` cold start (<3s) & 60 FPS (**Marwan-owned, pending**).
2. **Hosted Supabase staging (`#75`, `#79`):** Un-hibernate `afyuwvxtygaxjrcopxyh` and refresh Postgres credentials, run hosted migration drift (`001–061` on PG 17.11), security advisors, hosted email, scheduled reminders, disposable staging backup/restore, and staging sustained load (**Marwan-owned, pending**).
3. **External legal, human AI & permitted rental data (`#76`, `#78`, `#81`, `#82`):** Qualified Jordanian legal review of Copilot sources/outputs & agreement template; independent unseen human search relevance & False Listings labels; permitted dated property-level rental dataset (≥150 unique groups, ≥3 dates, 100/8-per-area/20/20 + later holdout) (**Marwan-owned / External reviewers, pending**).
4. **Release & scope approvals (`#75`, `#77`, `#79`):** Separate `dev` → `main` release review, retention/incident ownership, and any future replacement of simulated flows. Academic Word documents remain deferred.
