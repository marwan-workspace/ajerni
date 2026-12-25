# GP1 acceptance and release gates

Development checkpoint on 13 December 2026 · [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) · [merged source](https://github.com/marwan-workspace/ajerni/commit/1e9dd7bc2a7e983c3027cc7336f5a7e3abf2b739) · [PR checks](https://github.com/marwan-workspace/ajerni/actions/runs/49069935805).

The development team can merge a current PR into `dev` once all five required checks pass and conversations are resolved. Promotion to `main` requires a separate PR from `dev` with the same checks. Both branches allow the author to merge. See [branch enforcement](../governance/automation.md).

[PR #96](https://github.com/marwan-workspace/ajerni/pull/96) brought the verified `dev` tree to `main` at [7bc1e26](https://github.com/marwan-workspace/ajerni/commit/7bc1e264d89e3dd5afd562a206d6b9fa7e8e361d) on 13 December 2026. The [post-merge build](https://github.com/marwan-workspace/ajerni/actions/runs/49092319123) passed. GitHub marked all 25 tracked Dependabot alerts fixed and showed zero open at verification. No release tag or deployment was created.

## Prototype decisions and limitations

The simulation uses test email accounts. Signup and code resumption require acknowledgment of the synthetic data boundary in English or Arabic. The app clears that acknowledgment on an email change. It does not record legal consent. If the password update fails after successful code verification, the app discards the spent code and password. A lost response prompts a sign-in check before another reset. See the [account regressions](https://github.com/marwan-workspace/ajerni/blob/149b65b0eb01/test/connected_signup_recovery_test.dart).

Use rental offers, private text conversations and in-app alerts for GP1. Sale price research does not enable sale offers. Keep SMS, native push, attachments and automatic contact sharing out of the rehearsal. Marwan coordinates test incidents. Keep private evidence in the disposable environment and defer any production deletion schedule until retention is approved.

## Completion by issue

The middle column records implementation or controlled test evidence. Each issue still has at least one acceptance step. Workstream owners describe the next assignment.

| Issue | Verified on development code | Remaining acceptance |
| --- | --- | --- |
| [#75 Accounts and accessibility](https://github.com/marwan-workspace/ajerni/issues/75) | [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) adds English and Arabic account-entry tests at 320 logical pixels and 2× text. Both originally overflowed. Both now pass. Local inbox signup and recovery passed in the connected suite. | Awni and Bushra need Android and iOS hardware for secure session recovery, keyboard, screen reader and RTL checks. Marwan needs an approved hosted email test and a review of any production consent or settings requirements. |
| [#76 Discovery, maps and media](https://github.com/marwan-workspace/ajerni/issues/76) | [PR #89](https://github.com/marwan-workspace/ajerni/pull/89) and #92 integrated twelve synthetic rentals and selectable overlapping pins. [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) fixes the two partial Arabic cases in a new six-query set. Four exact before tuning, six after. These tests measure filter extraction. | Awni verifies the picker and alerts on device. Bushra needs independent relevance judgments. Marwan verifies staged cleanup. |
| [#77 Messaging and offers](https://github.com/marwan-workspace/ajerni/issues/77) | [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) drops a successful send response and retries the same command. One message and one notification survive. The connected journey exercises private appointments and a single agreed offer revision. | Awni repeats disconnection and reconnection on two phones. Any broader negotiation or contact sharing needs a separate decision. |
| [#78 Agreements and renewal](https://github.com/marwan-workspace/ajerni/issues/78) | [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) and migration 056 fix a null permission on pending renewal. Both participants approved and signed a new version. The PDF was distinct, an outsider was denied, premature activation returned 409 and the original lease and PDF stayed unchanged. | Awni and Bushra verify physical QR, native PDF handling and an eligible-date transition on device. Keep both signing operations simulated. |
| [#79 Operations and recovery](https://github.com/marwan-workspace/ajerni/issues/79) | [PR #91](https://github.com/marwan-workspace/ajerni/pull/91) verified private inspection and maintenance photo recovery. [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) repaired the Windows PostgreSQL fixture startup and extended connected verification through the signed successor. Simulated receipts and maintenance passed locally. | Marwan needs authorized staging for complete database and object restore, access, rollback and scheduled jobs. Obtain an authorized production retention policy. Awni verifies native media. |
| [#80 Trust and appeals](https://github.com/marwan-workspace/ajerni/issues/80) | [PR #90](https://github.com/marwan-workspace/ajerni/pull/90) covers revoked and reassigned reviewers, pending records and successive tenancies. Connected review and appeal tests passed. Simulated evidence stays separate from civic verification. | Bushra and Awni independently exercise applicant, assigned reviewer, appeal reviewer and participant device paths. No live civic calls or history sharing. |
| [#81 Jordan rental Copilot](https://github.com/marwan-workspace/ajerni/issues/81) | [PR #88](https://github.com/marwan-workspace/ajerni/pull/88) integrated the limited local source pilot and optional Gemini ranking. [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) verifies six exact fictional citations and six abstentions across Arabic and English. All 17 controller tests passed. This does not assess the correctness of legal guidance. | On 13 December the two official PDF hashes matched the [recorded editions](jordan-copilot.md). A qualified reviewer must approve sources, dates, applicability and translations. Bushra needs independent bilingual questions, refusal cases and device evidence before broader use. |
| [#82 False listings and valuation](https://github.com/marwan-workspace/ajerni/issues/82) | [PR #87](https://github.com/marwan-workspace/ajerni/pull/87) integrated the market pilot. [PR #93](https://github.com/marwan-workspace/ajerni/pull/93) checks all 14 synthetic listings keep their visibility. Five scored pairs yielded one true flag, one false flag, two true negatives and one miss. Conflicts and archived cases are excluded. Staff retain decisions. | Bushra needs independent labels and a privacy review. Marwan needs authorized dated property-level rental data with stable IDs and a later holdout. Sale results and area medians cannot establish individual rent accuracy. |

## Reproduce the checks

Use the [local tools](local-ci.md) and [disposable backend](local-backend.md). The following commands assume the installed project toolchain, a prepared synthetic Android configuration and a local stack. Keep secrets and generated files outside Git.

```powershell
. ./tool/desktop.ps1
node tool/verify.mjs backend ai
node tool/verify.mjs database
node backend/scripts/local.mjs start
node tool/verify.mjs integration
node tool/verify.mjs mobile
node tool/verify.mjs demo-android
```

The account, discovery and AI changes passed local Flutter analysis, 123 Flutter tests with the optional simulation retrieval fixture enabled, 124 backend unit tests, 45 HTTP tests, OpenAPI consistency and eight AI fixture tests before the final branch update. The final combined code then passed all 11 connected scenarios, the debug APK build and GitHub PR checks. The ordinary Flutter suite skips connected cases without local fixtures. The integration command runs them with temporary users. The second signing step needs about one minute because each participant can request only one code per minute across contracts.

[Migration 056](../../supabase/migrations/202612130056_renewal_pending_permissions.sql) replaces the participant read function and preserves its grants. A pending decision previously produced JSON null and failed Flutter's boolean conversion. Both users now receive false for permission to propose and only the counterparty can respond. The [SQL checks](../../supabase/tests/g5-lease-renewal-requests.sql) and [mobile repository rehearsal](../../test/local_connected_smoke_test.dart) cover this path. The [migration index](../database/migration-index.md) was generated after local upgrade. No hosted database was changed.

## Evidence boundaries

- The [earlier Pixel rehearsal](pixel-rehearsal-2026-12-12.md) used an emulator. This checkpoint added connected repository tests and compiled a debug APK. No new physical-device or staging sign-off is recorded.
- [Signal and search evaluation](gp1-intelligence-evaluation.md) separates synthetic matches from independent relevance work. The [Jordan rental source pilot](jordan-copilot.md) remains local. Fixture accuracy cannot establish legal correctness.
- The [Amman pilot](amman-valuation.md) separates sale asking prices, area-level rent benchmarks and a rental training path. Use only authorized property-level observations for a new rental model.
- Review [deployment and recovery](../deployment/README.md) before any promotion. Restore private objects and database state together on authorized staging and recheck ordinary participant access. Signing, civic checks and payments remain demonstrations.

## Additional controlled checks · 13 December 2026

The follow-up to #93 adds the following evidence to the earlier baseline. The remaining device, data and release gates above still apply.

| Issue | Additional check | Result |
| --- | --- | --- |
| #75 | Reuse a consumed recovery code, then test both old and replacement passwords | Replay denied. Only the replacement worked. |
| #76 | Subscribe to two overlapping searches before publishing a matching listing | No draft alert, one private match and repeat-safe read. Publisher denied access. |
| #77 | Lose the sender response with the recipient on a separate HTTP client | The recipient observed the first send and the retry retained the message ID. |
| #78 | Request the signed successor PDF again as the other participant | Issuance returned the original receipt. An eligible-date transition also passed in the restored SQL fixture. |
| #79 and #80 | [Restore a database](local-ci.md#repeat-the-database-recovery-exercise) and exercise restricted reads, reviewer reassignment, appeals and successive leases | Restored owner marker and all seven suites passed. |
| #81 | [Bilingual routing](jordan-copilot.md) | 22/22 after tuning. Independent evaluation is pending. |
| #82 | [First-day conflicts](amman-valuation.md) | 12 valuation tests passed. Authorized real rental observations are still needed. |

The earlier build also ran on a read-only Pixel 7 emulator with Android 17 (API 37). At 200% text size, Arabic and English discovery, sign-in, keyboard access and the password recovery entry point were exercised. The app log contained no overflow or uncaught exception in that run. Hosted email, screen-reader and physical phone checks remain open.
