# Simulated tenancy activation and renewal

This prototype runs only with the disposable Supabase project, local development API and explicit simulated signing. See [local setup](local-backend.md). Build a debug app with `AJERNI_DEMO_SIGNING=true`. Use synthetic confirmed accounts, a verified lessor and an accepted rental offer. No civic, payment or legal signing service is involved.

## Demonstration

1. In **My Contracts**, create or revise the agreement with a start date of today in Amman and an end date in the future. Review and approve the same latest version as both participants. Confirm both simulation codes through Mailpit.
2. Save the signed PDF. The underlying issuance step stores immutable bytes. Signing alone leaves the contract in Draft.
3. Open the current signed version as the owner, refresh and select **Activate simulated tenancy**. The agreement becomes active, its monthly rent and dates reflect the latest approved revision, and the listing becomes rented. Both participants receive an inbox link to the tenancy. Earlier agreement versions remain available.
4. From an active fixed-term rental, submit a renewal with dates after the existing end date. Respond as the other party. A decline permits another proposal. Agreement records intent. Either participant can now select **Open renewal draft for review**. The separate draft has its own review, revision, signing and PDF flow. Reopening the original offer still finds the original agreement.
5. The owner activates the renewal during the new rental period. This atomically completes the predecessor without changing its terms or evidence. The original agreement must still be active with its original end date. Migration 052 rejects overlapping dates or a changed predecessor when saving a renewal revision. Activation checks again under lock. An early attempt leaves both records unchanged. No scheduler auto-activates a future agreement.

## Engineering details

Migration 051 adds a renewal request reference and a private activation audit table. A partial unique index retains one initial contract per offer. A separate unique key allows one successor per agreed proposal. Both RPCs are restricted to the server role. NestJS authenticates the caller, requires local simulated signing and supplies the actor ID from the verified session.

- `POST /api/v1/contracts/{id}/renewal/{proposal}/renewal-draft` returns the successor ID. Both participants can repeat this request safely. Legacy leases without accepted-offer provenance cannot create this draft.
- `POST /api/v1/contracts/{id}/versions/{versionId}/signing/activate` requires `expectedSha256` of the frozen review copy. The service returns 204 on success or exact retry. The database locks the property before the agreement, checks both signatures, the issued PDF, reservation or parent agreement and verified owner, and rejects conflicting occupancy. A stale request returns 409. Reopen the current version before retrying.

## Evidence

The isolated PostgreSQL 18 replay passed through 052, including [the tenancy fixture](../../supabase/tests/g5-simulated-tenancy.sql). It exercises unauthorized callers, stale hash, missing signatures, current terms, renewal creation, stale and overlapping renewal revisions, activation and retry. The fixture adjusts synthetic predecessor dates inside a rolled-back transaction to exercise renewal turnover. Both [Flutter signing panel tests](https://github.com/marwan-workspace/ajerni/blob/44083915529d/test/simulated_signing_panel_test.dart) passed. Existing race tests cover other workflows. Dedicated simultaneous activation and physical-device acceptance remain separate checks.
