# G6 listing photo upload audit

This FR-06 increment implements private photo upload reservations for the owner of a draft or available listing. The public listing API and Flutter listing screens keep their existing media behavior. The receipt is for the person uploading the file and identifies quarantined bytes. A receipt is never approval to serve a photo.

## Contract and permissions

| Operation | Contract |
| --- | --- |
| Reserve | `POST /api/v1/properties/mine/{propertyId}/photo-uploads`, a Supabase bearer session, a UUID `Idempotency-Key`, and a body with `contentType` of `image/jpeg` or `image/png`. Returns `201` and a private receipt. |
| Upload bytes | Send one authenticated standard upload to the returned Storage bucket and exact object key. Keep `upsert` disabled. Private Storage allows JPEG and PNG declarations with a 5 MiB maximum. |
| Read receipt | `GET /api/v1/properties/mine/{propertyId}/photo-uploads/{uploadId}` returns `reserved`, `expired`, `closed`, or `quarantined`. The API applies `Cache-Control: no-store` to successful responses. |

The API calls each RPC using the user's access token. Missing sessions receive `401`, invalid inputs `400`, and missing or unowned listings or receipts `404`. A conflicting key, closed listing, or full slot set returns `409`. The migrations do not grant guests or account holders direct access to the reservation table. Restrictive Storage policies deny reading, signing, overwriting, or deleting raw media even if another Storage policy is permissive. The insert policy authorizes only standard uploads by the owner using a live reservation and its server-issued path. It grants no public access and leaves other buckets' policies in force. [Supabase Storage access control](https://supabase.com/docs/guides/storage/security/access-control), [standard uploads](https://supabase.com/docs/guides/storage/uploads/standard-uploads).

Eight slots are available per listing. A matching key reuses its reservation and can renew an expired unused slot while the listing is open. A new key can reclaim an expired empty slot. After the old reservation is reclaimed its receipt is gone and its path is closed. Quarantined uploads occupy a slot until a trusted operation removes the bytes. The owner can check the receipt after a dropped connection. The property lock serializes reservation and archive. Upload authorization takes a shared property lock and checks the current reservation before the object insert.

## Verification

| Layer | Evidence |
| --- | --- |
| NestJS | Lint, build, 18 unit tests and 28 Fastify/Supertest tests passed on Windows. The added test covers authentication, expired sessions, invalid input, rejection of client paths, bearer-scoped RPC calls, case-insensitive UUIDs and `404`/`409` translation. |
| PostgreSQL | PostgreSQL 18 replayed the 22 migrations and all 20 policy suites. The photo fixture tests outsider denial, unsupported type, signed operation denial, private metadata, unrelated buckets, the eight-slot limit, reclaimed paths and archive. The existing four overlapping-transaction checks and two photo checks passed. Concurrent exact retries produced one reservation, and archive-first blocked a racing upload. |
| Flutter | Static analysis reported zero errors and warnings and 48 existing informational diagnostics. The local suite passed 21 tests and skipped the nine cases that require the disposable backend. |
| Full container stack | The disposable Supabase smoke script adds a real PNG upload, rejection of oversized files and unsupported MIME declarations, guest and outsider denial, and blocked raw downloads, signing, upsert and public URLs. These Storage checks require the GitHub Actions container job or a local Docker setup. |

Apply the migration before the API in a disposable environment. Before the team accepts real user photos, add a retention and deletion job through the Storage API, account-level storage and request limits, and a processor with byte-level JPEG/PNG decoding, pixel limits and metadata stripping. Media publication must enforce current listing visibility and expose only processed versions. Ordering, cover selection, captions, and the mobile picker are later parts of FR-06. Use synthetic media for this increment's verification.
