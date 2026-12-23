# Ajerni database and data-access reference

## Schema ownership

- `supabase/schema.sql` is the initial schema snapshot.
- `supabase/migrations/` contains ordered schema evolution. Treat applied migrations as immutable; add a migration and replay tests for changes.
- `supabase/local/` provides disposable configuration/templates. `.ajerni-local-supabase/` is ignored generated state.
- Local checks replay migrations and exercise permissions using PostgreSQL; the connected rehearsal also uses local Supabase Auth, REST, Storage and Mailpit. See [local CI](local-ci.md) and [local backend](local-backend.md).

## Security and access

- Apply RLS to user, contract, offer, report, inspection, maintenance, notification and other private tables. Bind access to `auth.uid()` or an explicit staff assignment. `USING (true)` belongs only on intentionally public, PII-free projections.
- `public.profiles` contains identifying fields: phone and national ID must not be available from public reads. Use safe views/projections and narrow self/staff policies.
- Public listing projections include only published/available, explicitly public fields. Keep exact addresses, precise coordinates, owner-only data and moderation signals private.
- Agreements/versions/decisions, signing challenges/PDFs, messages, inspection/maintenance evidence and report evidence are participant/role restricted. Check actor in API and database/storage; treat both as defense in depth.
- User-scoped Supabase clients preserve caller RLS. The server admin client must never reach Flutter and must not be used as a general authorization shortcut.

## Transaction invariants

- Offer acceptance is single-winner and binds an immutable accepted revision.
- Reviews/signing target the current exact version. Changed terms invalidate prior decisions. Retryable commands use idempotency and uniqueness constraints.
- Simulation PDF issuance binds agreement, version, actor and digest; repeats return the issued file. Downloads authorize participants. QR verification returns a digest for an issued document; browser hashing happens locally.
- Property History exposes only acknowledged inspection and completed repair event summaries for the relevant agreement. It omits private notes/photos and other agreements.
- False Listings Detection returns a bounded, minimal candidate signal to assigned staff; it never changes listing status.

## Current local feature migrations

| Migration | Scope | Evidence |
| --- | --- | --- |
| `202612110049_private_property_history.sql` | Participant-only Property History projection. | Local migration/permission checks previously passed. |
| `202612110050_false_listing_signals.sql` | Scoped exact-photo review signal. | Migration, actor, negative and connected checks previously passed. |
| `202612120051_demo_tenancy_activation.sql` | Explicit simulation activation and successor agreement. | Connected and isolated checks. |
| `202612120052_guard_renewal_revisions.sql` | Guard predecessor dates and stale terms. | Migration replay and renewal checks. |
| `202612120053_listing_photo_fingerprints.sql` | Index photo fingerprints for staff signals. | Inspect write locks and storage before rollout. |
| `202612120054_market_snapshots.sql` | Private versioned model snapshots. | Confirm data permission and scope before import. |
| `202612120055_copilot_limits.sql` | Bound provider calls with a daily counter. | Verify local-only configuration. |
| `202612130056_renewal_pending_permissions.sql` | Replace the participant read function. A pending decision returns a boolean denial. | Replay, both actors, outsider and connected renewal. |

Confirm filenames/sequence before editing or applying. Disposable replay reached 056. See the [migration index](../database/migration-index.md).

## Time, money, recovery

Use UTC instants for event/audit timestamps and local date-only values for lease dates; avoid device-timezone date shifts. Use exact decimal arithmetic for JOD amounts, not binary floats. Keep private data, media and secrets out of logs, public DTOs and committed fixtures.

Before a migration: inspect branch/schema state, back up staging per its runbook, replay from empty and upgrade from supported baseline, exercise roles (owner/renter/unrelated/reporting staff/assigned and revoked reviewer), and test concurrency/retry/failure recovery. Never run disposable cleanup against a real Supabase project. Staging backup/restore, retention policy and production migration gates remain open.