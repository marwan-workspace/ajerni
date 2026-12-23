# Backend review through migration 070

Branch `feat/79-notification-delivery` started from `3747f10`. This is a local engineering checkpoint. Check the current pull request for hosted results. No production or hosted migration was applied.

## Mobile contract and recovery · FR-26

Keep the private inbox as the source of truth. Ask for explicit opt-in and OS permission before registration. Generate a random UUID v4 per installation. With the current bearer token, PUT `/api/v1/notifications/devices/{installationId}` with `{"platform":"android","token":"<FCM token>"}` or platform `ios`. Repeat on token rotation. Success returns 204. DELETE that same path on opt-out and before ending the authenticated session. DELETE is idempotent and never reports another user's registration. On a 409 do not force reassignment. Revoke the local FCM token and obtain a new registration and UUID after an account change if old deregistration failed. Never log tokens. The generic payload uses kind and resourceId set to inbox with a fresh random notificationId for each delivery. No contract, actor, listing or lease identifier leaves the server. Resolve the inbox only after authenticating the active session. Existing reminder preferences and inbox polling are unchanged.

Apply migration 070 before the backend. It adds one empty private table with a profile cascade and no historical backfill. Existing accounts default to no push. Restore verification uses disposable PostgreSQL only. To roll back delivery, disable the scheduler, revert the API and leave the additive schema intact. After restoring a backup, keep delivery disabled until stale registrations have been reconciled and fresh consent confirmed.

The optional server-only job `node backend/scripts/inbox-delivery.mjs` defaults off. Configure a trusted scheduler with AJERNI_PUSH_ENABLED=true, HTTPS SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, FCM_PROJECT_ID and fresh short-lived FCM_ACCESS_TOKEN per invocation. Never pass these to mobile. Each run claims at most 25 alerts using two-minute leases. Acknowledgements match the lease, stale acknowledgements are ignored, UNREGISTERED removes the token and failures back off up to five attempts. Monitor non-zero exits and retry counts. Bursts coalesce into generic inbox notices. Delivery can repeat after a crash. The inbox retains individual events. No live FCM call, notification tap, hosted scheduler or device receipt is claimed.

## Evidence and reproduction

Use a new checkout with the local SDK loaded. Install backend dependencies with `npm ci --prefix backend`. Run `node tool/verify.mjs backend ai`, `py -B -m unittest discover -s backend/scripts/valuation` and `supabase/tests/Test-LocalMigrations.ps1 -PostgresBin $env:AJERNI_POSTGRES_BIN -VerifyRestore`. Local results were 231 backend unit, 67 HTTP, seven worker, eight AI fixture and 14 Python tests. Migration replay included the role and lease fixture, eight state races and a separate database restore drill. See the [database model](../database/database-overview.md).

Use the [local rehearsal](gp1-rehearsal.md) with disposable accounts. A second API can use AJERNI_LOCAL_API_PORT=3091. Point AJERNI_API_URL to its loopback /api/v1 root for `node backend/scripts/verify-endpoint-permissions.mjs --write-json=../results.json`. Regenerate with `node backend/scripts/generate-permission-matrix.mjs ../results.json`. The [matrix](../api/endpoint-permission-matrix.md) recorded 139 successes, 132 anonymous rejections, 104 signed-in denials, 24 account isolation checks and four shared utilities. Seven routes are public.

On Windows, i7-13620H, Node 24.24.0, local Docker and compiled NestJS on port 3091, `node tool/benchmark-local.mjs` used five warmups and 100 sequential requests per route. No errors. P50/P95/P99 in ms were 1.27/10.28/19.25 for health, 26.08/40.31/50.38 for 20 listings and 24.25/36.00/43.72 for filtered Amman rentals. These measurements do not establish an improvement or production capacity.

## Open acceptance

- #75–80 still specify independent device, accessibility, multi-client, camera, rental lifecycle or staging checks. Emulator rehearsal is the GP1 target. Preserve the separate release gates. No mobile changes are included here.
- #81 needs independent bilingual and qualified source review. See [routing regressions](jordan-copilot.md).
- #82 needs permitted longitudinal rentals and independent moderation labels. See [sale evaluation](amman-valuation.md) and [synthetic referrals](g3-false-listings-detection.md). Jordan's [statistics department](https://dosweb.dos.gov.jo/) offers raw data requests. Confirm training rights, stable anonymous property IDs and later observation dates before importing. No qualifying rental export was verified.
- AI-05 uses the Flutter interpreter. Keep extraction and [database membership](g6-bilingual-search-overnight-evaluation.md) separate when reviewing the mobile branch. Do not infer ranking quality from either.
