# Review recorded inspection findings

Open a handover inspection from the connected account and expand **Review of findings**. The other agreement participant can acknowledge the submitted findings or record a disagreement with an explanation. Acknowledgment can include an optional note. Both participants can read the response and its recorded time.

A response is private, applies to the submitted findings, and can be recorded once. It leaves the inspection, evidence photos, and agreement status intact. During active and completed agreements the counterpart can respond. The author and unrelated accounts cannot respond. A repeated submission with the same decision and normalized note returns the existing response, and conflicting submissions receive a conflict.

Migration 202612080030 creates the private response table and the authenticated read and write procedures. The write takes the agreement lock before the inspection lock. NestJS exposes GET and PUT at /api/v1/inspections/{id}/review with no-store caching.

The PostgreSQL fixture verifies participant permissions, replay, note validation, and post-checkout acknowledgment. The disposable Supabase check verifies real Auth, concurrent retry, response visibility, and outside-account denial.
