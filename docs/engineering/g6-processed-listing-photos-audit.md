# Processed listing photos audit

Owners open **Listing photos** from My listings. They can choose JPEG or PNG photos, add captions, move photos, set the cover, and remove photos. Public listing details display the processed gallery with its cover first. Owners can preview draft photos privately. This increments the existing quarantine API and keeps the raw bucket private.

## Authorization and image processing

- The Flutter picker selects from the device library and sends bytes only to the configured first-party Storage origin with the current user session. Uploads use the reserved UUID path and disable overwrites. A lost response within the screen can be retried using the same upload key.
- The NestJS processor authorizes the listing and upload before a privileged Storage read. It caps incoming bytes at 5 MiB, decoded pixels at 24 million, and concurrent processing at two requests per API process. It verifies JPEG or PNG, applies orientation, and encodes a new WebP up to 1,600 pixels on the longest side and 512 KiB. It copies no original metadata. [Decoder and input limits](https://sharp.pixelplumbing.com/api-constructor/), [image encoding options](https://sharp.pixelplumbing.com/api-output/).
- PostgreSQL commits the bounded derivative and its metadata atomically. A property lock serializes finalization with archive or photo edits. Backend-only finalization can consume each reservation once. An identical replay returns the existing photo. The first of at most eight positions is the cover.
- Public image and metadata lookups check current availability. Owner previews check the current user ID. The media routes do not return original bytes, raw Storage keys, or signed URLs. Published WebP responses use `Cache-Control: no-store` and `X-Content-Type-Options: nosniff`.

## Rollout and verification

Apply migration `202612080024` before starting the feature API. Actual binaries are stored in a bounded PostgreSQL `bytea` column so visibility, metadata and withdrawal use a single database transaction. Track database size and request latency before raising image limits or traffic. The route best-effort removes originals after finalization or rejection. Schedule `npm run photos:cleanup` from the built `backend` with server-only credentials to remove closed originals and abandoned uploads more than 24 hours past reservation expiration. The operation processes up to 50 keys and can be run again after a storage failure. Production scheduling and physical Android and iOS gallery-picker acceptance are rollout steps.

Verification uses synthetic files. Native tests validate metadata removal, format mismatch and truncation. SQL checks cover private drafts, cross-account changes, duplicate order, cover promotion, unpublishing, and the cleanup role. The full container test adds a real upload and native processing, then checks raw deletion, idempotent finalization, private previews and connected Flutter guest delivery. A focused Flutter test checks Storage origin, bearer and upload key handling across a retry.
