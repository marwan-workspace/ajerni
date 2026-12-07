# Private rental maintenance workflow

This increment implements the text and scheduling slice of FR-24. The tenant can submit a maintenance request on an active contract. The owner then acknowledges, schedules and completes the work. Both participants can view the ordered history and receive private in-app notifications on counterpart actions.

| API | Contract |
| --- | --- |
| `GET /api/v1/maintenance?contractId=...` | Private contract-scoped page. |
| `GET /api/v1/maintenance/{id}` | Request, schedule and ordered event history. |
| `POST /api/v1/maintenance` | Tenant submits a title, description and priority with an idempotency key. |
| `POST /api/v1/maintenance/{id}/status` | Owner advances one step with an idempotency key. Scheduling requires a future timestamp with an explicit offset. |

PostgreSQL validates the current contract and party. Row locks serialize transitions. Request, event and notification writes share a transaction. An identical retry returns the current receipt without sending another notification. A changed payload or an out-of-order command conflicts. The history remains readable after contract completion.

CI uses synthetic active agreements to verify this path while approved signing and production activation remain pending. Private photo evidence for maintenance, external staff assignment and the Flutter screens are separate work. Existing inspection upload privileges stay tied to inspection reports.
