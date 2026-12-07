# G2a rental negotiation handoff

This slice adds the rental negotiation flow behind Supabase Auth. A bidder can submit an offer on a public rent/both listing. The recipient of the latest revision can counter, accept, or reject. The bidder can withdraw an open offer. The participant identities come from the signed session and existing property and offer records.

| Operation under `/api/v1` | Contract |
| --- | --- |
| `GET /offers` | Participant-only summaries, bounded UUID cursor paging. |
| `GET /offers/:id` | Participant-only summary with immutable terms history, sorted by revision. An unrelated account receives 404. |
| `POST /offers` | Create a new offer with property ID, monthly rent and proposed dates. Returns 201 and revision 1. |
| `POST /offers/:id/counter` | Provide new terms and `expectedRevision`. Returns 200 with the next revision. |
| `POST /offers/:id/:action` | `accept`, `reject`, or `withdraw`, with `expectedRevision`. Returns 200 and the stored outcome. |

All writes need a client-generated UUID in `Idempotency-Key`. Use one key per intended action and reuse it when retrying the same action. Reusing a key with changed fields returns 409. Conflicts also include stale revisions and a newly reserved property. In either case refresh the resource before proposing a new action. Formats match the G1 JOD contract. Terms use calendar dates; nullable end dates must follow start. Timestamps are UTC instants.

The API forwards the caller's token to a PostgREST command. The database validates the caller's profile and membership, stores the action and revision in the same transaction, and locks the property before processing an existing offer. Accepting an offer records its exact revision and changes the property to reserved. A competing offer cannot reserve the same property while reserved. Other offers retain their history and cannot be accepted or countered while reserved. Direct writes to offer history and event records are withheld.

## Integration boundaries

- Replay the migrations and both SQL fixture suites on disposable PostgreSQL before sandbox testing. Confirm the existing Supabase migration versions and alternate grants first. If legacy offers exist, confirm that each current property owner matches the original negotiating party before running the ownership backfill. Legacy revisions are labeled by the single snapshot and bidder reference that existed at migration time.
- Use the versioned [OpenAPI JSON](../api/openapi.json) and fixture identities to exercise this against hosted dev PostgREST. Apply this only after the G1 prerequisite migration and isolated role checks.
- Messaging, appointments, sale-specific offers, and contract creation from the locked revision are separate increments. The backend never edits a Flutter screen during this handoff.
- The [branch workflow](git-workflow.md) keeps this feature stacked on the G1 branch until that PR lands. Update the base and re-run CI before merging.
