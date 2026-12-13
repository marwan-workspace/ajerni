# Mobile staff listing moderation audit

The connected Account screen shows Listing moderation when the server confirms the current account has an active reviewer assignment. The new bearer-authenticated `GET /api/v1/moderation/listing-reports/access` returns exactly one Boolean, uses `Cache-Control: no-store`, and derives membership from the caller's profile. Apply migration `202612080023` before deploying the API. Reviewers are assigned through the existing privileged operations process.

Reports and appeals have separate queues and status filters. Staff can read allowed evidence and enter a bounded rationale before dismissing or escalating. Appeals preserve the original rationale and permit an independent reviewer to confirm dismissal or escalate. The UI uses the existing authorization and decision APIs, including their conflict-of-interest checks. It preserves the exact decision after an uncertain response, refreshes a changed case, drops cached rows on access denial, and hides private evidence on an account change. Evidence is kept in the live Flutter screen state.

Verification covers active, ordinary, unassigned admin, revoked and anonymous users in the database and HTTP boundaries. A Flutter widget test covers the staff entry and a failed decision response followed by an identical retry. The connected container suite uses real Supabase Auth and staff assignments to verify the independent appeal decision through the Flutter repository. The public listing remains available after report triage unless a separate action changes it.

This increment covers reporting and appeals on listings. Account and message reports, moderation holds, and physical-device Arabic and English acceptance remain tracked separately.
