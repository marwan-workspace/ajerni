# G2b private notification inbox audit

The inbox displays in-app notifications for offer commands, new messages, viewing requests and state changes, and contract-version reviews. Successful events create a notification for the other authorized participant in the same database transaction. Events predating the migration are outside the inbox.

| Boundary | Evidence to reproduce |
| --- | --- |
| Recipient isolation | RLS permits only the recipient to read an inbox row. The authenticated role cannot insert or update inbox rows directly, call private trigger functions, or read the internal event key. Anonymous reads and acknowledgements are denied. |
| No copied private content | An inbox entry contains only its kind, the originating resource UUID, and timestamps. It omits messages, review notes, prices, addresses, and recipients. The client still needs permission to load the originating resource. |
| Deduplication | A successful event produces one inbox entry. Source commands and event keys prevent duplicate notices when a send or viewing decision is retried. Rolled-back source commands roll back their notices. |
| Read acknowledgement | The API uses the signed caller and the notification UUID. A successful acknowledgement is safe to retry and preserves the first read timestamp. Missing and out-of-scope notifications return the same 404. |

## Mobile handoff

- `GET /api/v1/notifications?unread=true&limit=20` lists up to 50 items per page. Send the returned `nextCursor` to get older entries. The authenticated response is not cacheable.
- `POST /api/v1/notifications/:id/read` returns the ID and stored acknowledgement time. Retry the same ID on a transient failure.
- Localize each `kind` in Flutter and open the corresponding offer, conversation, viewing, or contract from `resourceId`. Refetch the top page to discover new activity. Push delivery, realtime subscriptions, reminder jobs, and background notifications are separate work.

## Rollout

Local verification passed the TypeScript build, OpenAPI export, 5 unit tests, 18 Fastify tests, and all seven PostgreSQL fixture suites after eight migrations. The inbox fixture exercised all four event sources, message and viewing retries, stable acknowledgement, participant isolation, and blocked direct writes.

Review the migration with the existing function and grant inventory on isolated Supabase. Replay the role matrix through PostgREST before real data. Add retention limits and delivery preferences before scaling the inbox. The migration does not backfill old activity. Contract template approval, private PDFs and signing remain independent work.
