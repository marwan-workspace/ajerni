# Private maintenance photos

Open a maintenance request from the agreement and expand **Maintenance photos**. Either agreement participant can attach a JPEG or PNG while the rental is active. Both can view the processed photo, including after the agreement closes. Each request supports eight photos. The mobile picker resizes the selection, and uploads over 512 KiB are rejected.

The backend validates the image format and size, applies orientation, and converts it to metadata-free WebP. It stores only the processed bytes in a private PostgreSQL table. The original stays in request and processing memory. Uploads use an actor-scoped idempotency key and a digest of the submitted source. A retry of the same file returns the saved photo ID. A different file with the same key conflicts.

`GET /api/v1/maintenance/{id}/photos` lists authorized photos. `POST` to that route adds one, and `GET /api/v1/maintenance/{id}/photos/{photoId}/content` streams authorized WebP. Private responses use `Cache-Control: no-store`. Direct client database writes are unavailable. The write RPC rechecks membership and active status and serializes attachments under the maintenance request lock.

Fixtures cover both participants, outsider reads and writes, mismatched keys, invalid files, byte limits, and retry without duplicates. An operational retention schedule and approved sharing into a property timeline remain separate work.
