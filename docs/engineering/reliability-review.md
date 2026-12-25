# Engineering review and cleanup plan · 12 December 2026

Base 6b5c9b4 on the integration PR [#84](https://github.com/marwan-workspace/ajerni/pull/84). Follow-up work for [#79](https://github.com/marwan-workspace/ajerni/issues/79) depends on that head. Keep the original under independent review.

| Priority | Evidence and risk | Action and completion check |
| --- | --- | --- |
| P0 | A public repository with no protected integration or release branch, no push protection and first-time-only fork approval | Protect both branches including administrators. Read back the rules and review the status of every open PR. |
| P1 | Test tooling resolves older minimatch releases. Obsolete DTOs keep a wildcard root dependency. | Verify actual imports, remove unused scaffolds and isolate patched dependencies. Verify a clean install, coverage, tests, build and OpenAPI. |
| P1 | Private mobile requests use a future timeout that leaves the transport running. Simulation policy is repeated across several controllers and services. | Bound work through the body read, preserve identity boundaries and verify cancellation, retry and local-only rules. |
| P1 | Activation and renewal change the agreement lifecycle. | Exercise previous and new SQL under synthetic permissions, locking and retry tests. Verify a normal connected journey. Inspect database read plans before adding any indexes. |
| P2 | Money formatting, mapping and service errors are repeated across endpoint families. | Preserve scale and status semantics. Verify with endpoint tests and compare the generated contract. |
| P2 | Release assurance depends on CI, emulator coverage, device checks and approved data. | Record local and hosted results separately. Keep prototype simulations explicit. Do not promote main or mark unverified acceptance complete. |

## Review method

Inventory all tracked paths and changed modules, read the high-impact execution paths, compare each implementation to its requirements, test changes in small commits and keep a rollback point. Historical migrations, platform scaffolding and original contributions stay intact. Use read-only plans on disposable PostgreSQL. Keep private data and credentials out of audit artifacts.

## Verified checkpoint

[PR #84](https://github.com/marwan-workspace/ajerni/pull/84) was approved and merged into `dev` as [99b7fe4](https://github.com/marwan-workspace/ajerni/commit/99b7fe4401b0eff6c3b5262c8010a028afdf6955). GitHub marked [#73](https://github.com/marwan-workspace/ajerni/pull/73) and [#83](https://github.com/marwan-workspace/ajerni/pull/83) merged. All three heads are ancestors of that commit. The [post-merge run](https://github.com/marwan-workspace/ajerni/actions/runs/48976053679) passed. The release branch stayed at `92d1f5f`. See [branch enforcement](../governance/automation.md).

## Changes under review

| Area | Result | How to verify |
| --- | --- | --- |
| Dependencies | Removed six unused profile and listing scaffold files and a wildcard root dependency. Kept Swagger's transitive dependency. | [Clean install, test tooling and audit](backend-dependency-audit.md) |
| Session isolation | A late success could reach a caller after an account change. The controller now invalidates that result. A late 401 cannot clear the next session. The emulator also exposed a retained email on sign-out. A regression test reproduced it. The account screen now clears private form fields at the session boundary and preserves the email on failed sign-in for retry. | [Actor boundary tests](https://github.com/marwan-workspace/ajerni/blob/f43d0311e2a4/test/connected_account_boundary_test.dart) |
| Mobile transport | The ten-second deadline now cancels the active request through the response body. It preserves the client for explicit retry. A client timeout cannot undo work already committed by the service. Keep idempotency keys on retries. | [Header and body stalls](https://github.com/marwan-workspace/ajerni/blob/8b2b245ad893/test/connected_api_timeout_test.dart) |
| HTTP | Oversize and malformed inputs preserved 413 and 400. Unsupported content returned 415 with a generic code. It now returns `UNSUPPORTED_MEDIA_TYPE`. All three cases check the safe error envelope. | [Fastify request tests](../../backend/test/app.e2e-spec.ts) |
| Service boundaries | Consolidated local-only simulation checks. Identity, ownership and signing each need their own switch. The fictional handbook still requires explicit local development. | [Configuration matrix](../../backend/src/supabase/local-simulated.spec.ts) |
| Money and lifecycle | Shared JOD formatter for existing scale-two columns, explicit payment-before-reconciliation order, consistent database error handling and explicit Dart contract values. | [JOD](../../backend/src/http/jod.spec.ts), [API names](../../test/contract_wire_names_test.dart), [connected flow](../../test/local_connected_smoke_test.dart) |
| Staff review | Stored the digest of each processed listing image in the private schema and preserved the exact same reviewer projection. No automatic listing decision. | [Migration 053](../../supabase/migrations/202612120053_listing_photo_fingerprints.sql), [permission and freshness tests](../../supabase/tests/g3-false-listing-signals.sql) |

## Performance and deployment

On a disposable PostgreSQL instance, one synthetic run compared two distinct-count queries over the same 480 rows of 64 KiB each. Hashing on read took 41.332 ms and read 4,009 local blocks. Reading stored digests took 0.205 ms and read three. All digests matched. This isolated comparison uses temporary data and excludes writes, joins, API latency and concurrent traffic. It cannot establish a production speedup. The new cost is 32 digest bytes plus tuple overhead per image and computing the hash on image writes. No additional index was justified for this bounded queue.

Migration 053 follows 052. PostgreSQL computes the generated column for existing rows, which rewrites the internal table and requires an exclusive lock. Before staging or production, check image volume, available space, backup restore and the maintenance window. Apply once, compare the reviewer projection and confirm that clients cannot read the digest. Older clients use the same RPC. If a regression appears after commit, restore the function body from [050](../../supabase/migrations/202612110050_false_listing_signals.sql) in a new forward migration using `CREATE OR REPLACE`, keep the original grants and leave the extra column intact. Do not reset shared data.

## Verification and remaining work

Run the following from the repository root with the [local toolchain](local-ci.md) and [disposable stack](gp1-rehearsal.md).

```powershell
. ./tool/desktop.ps1
npm ci --prefix backend
npm audit --prefix backend
node tool/verify.mjs backend mobile database ai
node backend/scripts/local.mjs start
node tool/verify.mjs integration
node tool/verify.mjs demo-android
git diff --check origin/dev
```

- Backend lint, build, 51 unit tests, 43 HTTP tests and OpenAPI comparison passed. The unit-only coverage run for the dependency change executed a small part of the code. The HTTP and connected suites have separate evidence.
- Flutter analysis reported zero issues. 112 ordinary tests passed. All 11 fixture-dependent cases passed in the separate connected run. They exercised a Flutter client with NestJS, Auth, PostgreSQL, Storage and local mail. This is distinct from a person completing every screen.
- The new SQL fixture initially failed on its block delimiters. After correction the full isolated replay, permission fixtures and concurrency checks passed. The disposable stack applied 053 and regenerated the schema catalogue. No hosted database was modified.
- Eight offline fixture tests passed. The fictional source examples and valuation research have no real-world accuracy claim. False Listings Detection remains a deterministic rule with human review.
- Rebuilt the connected Android debug APK at `734fb6b`. The Pixel 7 emulator (API 37) displayed connected synthetic listings, JOD values and the Arabic and English browse layouts. The Arabic listing detail screen opened from a search result. A synthetic owner published a new property. A renter found it without the private address, submitted an offer and the owner received it. The subsequent sign-out fix also passed a fresh APK build. After the install, the first timed launch reported a timeout at 13.88 seconds before the listing screen appeared. Physical device and staging acceptance remain open. Awni owns the physical bilingual flow, native file save, QR, picker, accessibility and recovery. Bushra owns independent privacy evidence and reviewed evaluation sets. Marwan owns verified release promotion, migration rehearsal, backup and private-media recovery. Track [release assurance](https://github.com/marwan-workspace/ajerni/issues/79).

Keep the [feature matrix](feature-status-matrix.md) and [requirements](../requirements/traceability.md) separate from assumptions about staging, production, paid services or live signatures. No release tag was assigned.
