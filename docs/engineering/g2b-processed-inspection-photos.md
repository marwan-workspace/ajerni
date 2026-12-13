# Private inspection photo evidence

Open an inspection from **Account → Inspections** and expand **Private inspection photos**. The inspection author can attach a JPEG or PNG of up to 5 MiB while the agreement is active. Both agreement participants can open processed photos. A saved original is shown as pending to its author so processing can resume after reopening the screen.

Migration 202612080027 adds private result records keyed to the existing reservation. The API downloads the quarantined original after an author-scoped receipt check, validates its bytes and decoded format, applies orientation, and re-encodes the image as a bounded WebP without source metadata. Only the backend service role may finalize a result. Participant reads go through authenticated SQL functions and the API returns no-store responses. Clients can still access their own quarantine receipt and use only its exact standard upload path.

The database prevents new uploads into finalized or expired reservations. The processor attempts to remove the original after it commits the terminal state. The private cleanup operation can retry failed deletion and remove expired originals. Run npm run inspection-photos:cleanup from backend after npm run build, using the configured backend environment. The batch processes at most 50 originals per run. It does not remove processed evidence. Agree processed-evidence retention and schedule cleanup before production rollout.

The disposable PostgreSQL suite checks author-only raw upload, direct finalize denial, idempotent processing, participant-only viewing, and cleanup selection. The full-stack smoke script adds actual Storage upload and WebP delivery. Verify the phone picker and storage cleanup schedule on the deployment target.
