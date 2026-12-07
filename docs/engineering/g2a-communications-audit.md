# G2a messaging and viewing feature audits

## Private listing conversations

The API creates or reuses one conversation per listing, prospective participant, and owner. The owner is taken from the listing. Message history is private to the two recorded participants. The public API has no path to read a message body, and the authenticated role has no direct write grant on the tables. An authenticated command sets the sender from the session and rejects a repeated request key with different conversation or text. Existing participants keep their conversation if the listing becomes unavailable.

**Verified.** Fastify checks require a signed session, UUID replay key and non-blank content. Disposable PostgreSQL tests verify conversation uniqueness, retry deduplication, owner replies, stable message order, refusal to open a draft listing chat, third-party privacy and blocked outsider sends. The safe reads do not expose internal idempotency keys.

**Integration follow-ups.** Treat message body as plain text in Flutter. No attachments, realtime receipts, content moderation, per-user delivery limits, or notification jobs are in this slice. Review retention and run the same role checks against isolated Supabase Data API before exposing real conversations.

## Viewing appointments

An inquirer proposes a future time with explicit offset and a 15–120 minute duration. The owner confirms or declines. Either participant can cancel before the start. Rescheduling is a cancellation followed by a new request. Record identity comes from the conversation and session. The schedule is only readable by the two recorded participants.

**Verified.** API tests cover explicit time zone and authentication. The local PostgreSQL fixtures cover retry deduplication, changed-key conflict, outsider isolation, a tenant's inability to confirm, cancellation, owner identity in the recorded response, and overlapping confirmations across two listings. A partial GiST exclusion constraint using PostgreSQL `btree_gist` prevents two confirmed bookings to overlap on one owner's calendar. The same time is available after cancellation. Adjacent slots use half-open ranges.

**Integration follow-ups.** Verify the extension, function grants, table RLS and check error mapping on isolated Supabase. Confirm notifications and reminders separately. A calendar spanning other owners or external calendars is outside this slice.

## Mobile contract

- `POST /api/v1/conversations` opens or returns the listing conversation. `GET /api/v1/conversations` lists private threads. `GET /api/v1/conversations/:id/messages` returns the newest messages first with a stable decimal cursor. `POST` to the same messages endpoint requires an `Idempotency-Key` UUID.
- `POST /api/v1/viewings` takes the conversation ID, offset-bearing timestamp and duration. Use an `Idempotency-Key` UUID. Retrying identical input returns the same appointment ID and its current state. `GET /api/v1/viewings/conversation/:id` lists bookings. `POST /api/v1/viewings/:id/:action` supports `confirm`, `decline` and `cancel`.
- Use 401 for state requiring a valid session, 404 for hidden or missing resources, 403 for disallowed party actions and 409 for scheduling or request conflicts. See the [generated OpenAPI](../api/openapi.json) for the response schemas.

Verification run on Windows with PostgreSQL 18.7 and synthetic data. TypeScript build and OpenAPI export passed, 5 unit and 15 Fastify tests passed, and all four PostgreSQL fixture suites passed after replaying the baseline and five migrations. No hosted schema was changed.
