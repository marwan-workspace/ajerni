# Listing report intake and staff triage

This increment implements the listing-report portion of **FR-04** and the human report-review portion of **FR-27**. Signed-in users with a profile can report a public listing. Assigned reviewers can dismiss or escalate a report with a reason. Escalation records a handoff for further review and leaves the listing available.

| API | Contract |
| --- | --- |
| `POST /api/v1/listing-reports` | Submit `propertyId`, `reason` and optional plain-text `details` with a UUID `Idempotency-Key`. An exact retry returns the existing receipt. Reusing the key with a different report returns `409`. |
| `GET /api/v1/listing-reports` | Page through the caller’s own receipts. The response contains the listing reference, reason, status and timestamps. |
| `GET /api/v1/moderation/listing-reports` | Assigned staff can page through reports by `submitted`, `dismissed` or `escalated`. The reviewer sees the submitted text and the recorded decision, while the reporter account stays private. |
| `POST /api/v1/moderation/listing-reports/{id}/decision` | Assigned staff submit `dismissed` or `escalated` with a rationale. Returns `204`. The same actor, outcome and rationale can be retried. A competing decision returns `409`. |

## Access and state audit

- PostgreSQL derives the reporter ID from the verified session. Listing owners cannot report their own listing and cannot see a report filed by someone else. Draft listings are outside the submission scope. A report filed while a listing was public remains available to reviewers if its listing status changes later.
- Review access uses the internal `listing_report_reviewers` membership table. A general admin badge does not grant access. Revocation takes effect on the next request. Staff cannot review their own reports. Direct writes, membership changes and decision history are inaccessible from user sessions.
- The report row is locked during decision. The status change and the single audit row commit together. The log records the report, reviewer, rationale and timestamp. The staff queue projects only those fields needed for review. The reporter sees the resulting status without internal rationale or reviewer identity.
- The development tests use synthetic text. Reporter details are plain text and can contain what a user enters. Limit the staff screen to assigned reviewers, avoid requesting identity or payment details in the form, and settle retention and escalation handling before collecting real reports.

Marwan manages reviewer assignment through approved database operations. Awni can map the existing admin mock to the staff queue and use localized reason and status labels. Bushra can verify the reporter, owner, assigned reviewer, revoked reviewer and unassigned admin cases. Message and account reports, case assignment, suspension, appeals and audit export remain separate work.
