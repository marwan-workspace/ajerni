# Appeals for dismissed listing reports

This increment extends **FR-04** and **FR-27**. The person who filed a dismissed listing report can submit one appeal. Another assigned reviewer can confirm the dismissal or escalate the original report for follow-up. Escalation changes the report’s status and leaves the listing’s availability under the existing publication controls.

| API | Contract |
| --- | --- |
| `PUT /api/v1/listing-reports/{reportId}/appeal` | Submit `grounds` as plain text. A retry with the same normalized grounds returns the current receipt. Different grounds for the same report return `409`. |
| `GET /api/v1/listing-reports/{reportId}/appeal` | Read the caller’s appeal status and timestamps. Only the original reporter can read this receipt. |
| `GET /api/v1/moderation/listing-report-appeals` | Page through `submitted`, `dismissal_confirmed` or `escalated` appeals. Eligible reviewers see the original evidence, dismissal rationale, appeal grounds and any recorded outcome. |
| `POST /api/v1/moderation/listing-report-appeals/{reportId}/decision` | Submit `dismissal_confirmed` or `escalated` with a rationale. Returns `204`. An exact retry by the same reviewer succeeds and a competing decision returns `409`. |

## Access and state

- PostgreSQL derives identity from the caller’s session. The original reporter, original reviewer and listing owner are excluded from the appeal queue and decision. The listing owner is also excluded from the original report’s queue and decision, even with an active review assignment.
- The reporter-facing projection is limited to the parent report, appeal status and timestamps. Review staff receive case evidence through the restricted queue. The queue carries no reporter profile details. Review membership and audit records remain internal.
- The decision locks the original report followed by the appeal. The outcome, reviewer, rationale and timestamp are recorded in the same transaction as the visible status changes. An escalated report carries the independent outcome in the existing moderation queue, and its original dismissal remains in the audit history.
- The SQL fixture checks both outcomes, conflict-of-interest rules, denied access, normalization and unchanged listing state. The local container check submits and reviews an appeal with separate synthetic accounts and retries both operations concurrently.

Marwan owns reviewer assignment and evidence retention. Awni can add an appeal action for dismissed reports and a status view from the receipt endpoint. Bushra verifies both outcomes, cross-account privacy and the separate reviewer requirement. Appeals against account restrictions or listing suspensions depend on those moderation workflows.
