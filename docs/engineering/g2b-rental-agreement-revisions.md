# Rental agreement draft revisions

Participants can open a draft created from an accepted rental offer, select **Propose revised terms**, and edit the monthly JOD rent and dates. The selected latest version forms the starting point. The existing history selector keeps each older set of terms and its decisions visible, and the current proposal shows the prior version's rent and dates for comparison.

Migration 202612080028 adds immutable predecessor and command references. The new guarded endpoint POST /api/v1/contracts/{id}/versions takes the expected current version, the edited terms, and an idempotency key. Authoring and reviewing use the same contract lock. A concurrent revision that used a stale base is rejected. Retry with the same author, key, and terms returns the original revision. Use of an existing key with different terms is rejected. Database checks preserve exact supported JOD precision.

The accepted-offer provenance stays attached to each version. Old reviews remain recorded on their own versions. A new proposal starts without approvals and does not activate, issue, or sign the agreement.

The disposable database fixtures cover participant scope, stale versions, unchanged terms, price precision, retry, two decisions on an older revision and a fresh review on the current one. Device acceptance and the approved bilingual issuance and signing flow remain separate.
