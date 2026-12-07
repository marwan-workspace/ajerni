# G2b private inspection evidence audit

An inspection's author can reserve a JPEG or PNG upload while the contract is active. The API chooses the object path and returns an uploader-only receipt. The bucket is private, allows JPEG and PNG uploads up to 5 MiB, and has no client download or overwrite path. A receipt marked `quarantined` means Storage metadata exists at the reserved path. It does not verify file contents, ownership of the depicted property, or consent.

## Authorization and lifecycle

- Require the author's JWT, their existing inspection and current active contract membership. A counterpart can still read the manual report, with no access to another participant's reservation or evidence file.
- Scope upload to the exact reserved object name and the authenticated standard upload operation. The migration uses restrictive Storage policies, which also constrain broad existing permissive policies. Signed uploads, resumable uploads, copies, downloads, overwrites and deletes from ordinary client roles are excluded from this bucket. Other buckets retain their policies.
- Provide up to eight upload slots per inspection. The caller uses a UUID `Idempotency-Key`. Repeating the same reservation returns its existing ID, conflicting input returns 409, and an empty expired slot can be reopened with the same key while active. Reservations normally expire after 15 minutes. An operation authorized immediately before expiry may still finish.
- Treat filenames and the declared MIME type as untrusted. Standard upload uses the caller JWT and `upsert: false`. Check the status with the receipt endpoint. No code here serves files, signs download URLs, or declares an object safe.

Supabase documents [Storage operation matching](https://supabase.com/docs/guides/storage/schema/helper-functions), [access policies](https://supabase.com/docs/guides/storage/security/access-control), and [upload expiry behavior](https://supabase.com/docs/guides/storage/uploads/faq). The [Storage operation definitions](https://raw.githubusercontent.com/supabase/storage/master/src/http/routes/operations.ts) distinguish standard upload from signed upload creation.

## Tests and hosted rollout

The disposable PostgreSQL fixture provides only synthetic bucket/object metadata and the operation-matching boundary. It exercises reservation/privacy, exact path, expired upload denial and renewal, signed-operation denial, slot cap, read/overwrite/delete denial, and an unrelated-bucket canary under a broad existing policy. The Fastify check rejects anonymous reservations, missing keys, unsupported content types and caller-supplied paths.

Local verification passed the TypeScript build, OpenAPI export, 5 unit tests, 19 Fastify tests, and all nine disposable PostgreSQL suites after ten migrations.

Before applying this migration to an isolated Supabase project, confirm that the bucket ID is unused, the Storage helper exists, and the required roles can create the policies. Then use small synthetic fixtures with the actual Storage APIs to verify standard upload, invalid MIME and size, denial of signed/resumable upload, and denial of direct reads. File-byte validation, metadata stripping, retention/cleanup through the official Storage API, and private participant viewing require separate work before real evidence is collected. The migration does not receive or release contract PDFs.
