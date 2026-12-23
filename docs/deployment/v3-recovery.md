# Recovery rehearsal and incident runbook

Use this runbook for #79, FR-29 and REL-01. The commands below target disposable synthetic fixtures. An authorized staging drill requires a separate isolated destination. Any production cutover requires a separate decision.

## Evidence and limits

On 18 December 2026 the Codex backend agent ran the local PostgreSQL 18 restore rehearsal at `ff00678`. The process exited 0 after replay through migration 059, a populated 056 to 057 precision upgrade, permission and race tests, a custom-format archive and restore, profile isolation and seven restored fixture suites. These covered inspections, independent appeals, simulation activation, renewal, saved alerts, reviewer and history boundaries, and false listing signals.

The [connected verification record](../engineering/v3-execution-state.md) separately reports both processed maintenance and inspection photo checks passing. The [local verifier](../../backend/scripts/verify-local.mjs#L42) copies one synthetic row per photo type into a temporary table, compares its WebP digest with the authorized HTTP download, then rolls back. The temporary table does not reproduce all application relationships or policies.

The restored fixture databases share cluster roles. Storage is represented by metadata. Hosted Auth, independent role reconstruction, object storage, scheduled delivery, achieved recovery time and the data loss window remain unverified.

## Repeat the disposable rehearsal

From the Desktop repository root with the pinned tools available, run the [isolated script](../../supabase/tests/Test-LocalMigrations.ps1).

```powershell
. ./tool/desktop.ps1
powershell.exe -NoProfile -File supabase/tests/Test-LocalMigrations.ps1 -PostgresBin $env:AJERNI_POSTGRES_BIN -VerifyRestore
```

Expect exit 0 and the final message confirming actor isolation and seven restored suites. The script creates its own temporary cluster and archive. If it reports ambiguous server state, preserve its scratch directory and investigate the identified local process before cleanup.

To check private media separately, follow the [disposable setup](../engineering/local-backend.md) and [local verification guide](../engineering/local-ci.md). With the matching local stack running, execute `node tool/verify.mjs integration`. Require both participant photo comparisons and outsider denials. Never substitute a hosted URL for a fixture endpoint.

## Prepare a recoverable set

Assign an incident lead, database operator and independent verifier. Record the source and target environment identifiers privately. Confirm the approved recovery point objective, recovery time objective, retention window and backup access policy before a shared environment drill.

| Component | Capture and verify |
| --- | --- |
| PostgreSQL | Preserve an encrypted consistent backup, migration ledger, schema version, object ownership, roles, grants, policies, extensions, functions and triggers. Record the app commit and the newest committed synthetic marker. Check [catalogue and policy references](../database/README.md). |
| Auth | Use the approved provider recovery process. Preserve user-to-profile mappings, recovery settings, redirect configuration and access review history. Handle project secrets through the approved secret store. |
| Private and public media | The [listing](../../supabase/migrations/202612080024_g6_processed_listing_photos.sql), [inspection](../../supabase/migrations/202612080027_g2b_processed_inspection_photos.sql) and [maintenance](../../supabase/migrations/202612080032_g5_private_maintenance_photos.sql) processed image bytes are database records. Retain access controls, checksums and references. |
| Agreement evidence | Preserve the [frozen review copy](../../supabase/migrations/202612080041_freeze_agreement_review_copy.sql), approvals, simulated signing records and [issued PDF bytes and digest](../../supabase/migrations/202612090043_private_demo_agreement_document.sql). Never regenerate an issued file to repair a checksum mismatch. |
| Storage | Supabase [database backups](https://supabase.com/docs/guides/platform/backups) exclude object binaries. Inventory private bucket settings, pending reservations and any separately retained objects. Keep raw uploads in quarantine. Never promote pending objects to processed media or extend their retention by default. |
| Runtime | Retain the compatible backend build, lockfiles, model revision, approved data permissions, job definitions and delivery history. Keep credentials and archives outside Git, CI logs and shared documents. |

For every backup, capture UTC start and completion times, encrypted artifact location, integrity digest and restoration point in a restricted manifest. Verify access and checksum before relying on the copy. Keep a known-good backup independently available until the new drill succeeds.

## Recover into isolation

1. **Contain the incident.** Record the failure time and last trustworthy transaction. Pause affected writes, reminders, cleanup jobs and outbound mail. Preserve sanitized diagnostics. If compromise is suspected, isolate credentials and coordinate revocation before reconnecting clients.
2. **Prepare a distinct target.** Verify the target cannot send production messages, reach live integrations or serve public traffic. Match the supported database version and extensions. Establish role ownership and secret references through the approved provider procedure.
3. **Restore a consistent point.** Restore the database into the empty target and reconcile Auth references using the matching recovery point. Verify migration versions before applying any reviewed forward migrations. Never replay the baseline over an existing database. Preserve three-place values under the [JOD rollout rules](../engineering/jod-fils.md).
4. **Reconcile media.** Compare protected counts, hashes, ownership and bucket policies with the restricted manifest. Review the [listing](../../supabase/migrations/202612070022_g6_listing_photo_quarantine.sql) and [inspection](../../supabase/migrations/202612070010_g2b_inspection_upload_quarantine.sql) quarantine reservations. Keep mismatches inaccessible. For missing or expired raw uploads, follow the normal retry path under the correct account. Do not write directly to Storage metadata.
5. **Validate access before reconnecting.** Use synthetic owner, tenant, outsider, assigned and revoked reviewer identities. Confirm public projections omit exact addresses. Check participant-only messages, history, ledger, processed images and agreement bytes. Verify two downloads match the recorded digest, a modified copy fails and outsiders receive no private content. Local-only simulation endpoints must stay disabled on hosted targets. Use protected read-only database checks for preserved simulation records there.
6. **Reconcile service state.** Run the [deployment preflight](runtime.md). Test both [health endpoints](../api/README.md), sign-in, recovery and one authorized private read independently. Check open offers, accepted revisions, successor agreements, retry keys and receipts against the recovery point. Compare lease and viewing job schedules with [operation definitions](../../supabase/operations). Rehearse a repeat delivery with synthetic recipients before enabling exactly one scheduler.
7. **Decide and record.** Any missing authorization boundary, digest mismatch, unexplained ledger difference, repeated notice or missed recovery target blocks acceptance. Keep the failed target isolated, preserve evidence and repeat from a known-good point or use a reviewed forward repair. An approved cutover plan must prevent overlapping writers, reconcile later transactions and retain a fallback target.

## Evidence record

Record the operator and verifier, environment, commit, migration range, start and completion UTC, newest recovered marker, affected records since that marker, checksums verified, role denials, job counts and unresolved differences. Compute the observed recovery interval from incident start to verified service availability. Compute the potential loss window from the newest recovered committed marker to the incident cutoff. Compare both with approved objectives and identify any gaps. Exclude raw documents, contact details, session material and secrets.
