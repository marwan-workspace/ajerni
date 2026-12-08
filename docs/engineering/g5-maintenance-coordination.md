# Private maintenance coordination

Open a submitted maintenance request and expand **Maintenance coordinator**. While the rental is active and the request is open, the lessor can designate the lessor or tenant as the coordination contact, reassign the contact, or clear the assignment. Both participants can view the same private history after the request closes. The assignment is a contact designation and does not amend the agreement or grant a third party access.

`GET /api/v1/maintenance/{id}/assignment` returns the current assignment, permitted actions, and the latest 20 changes. Older events are available through the `before` cursor. `PUT` changes the coordinator using the exact event ID and a UUID idempotency key. An identical retry returns the saved state. An outdated change conflicts.

Migration 034 keeps the append-only assignment log in the internal schema and authorizes reads and writes against the actual rental participants. The change locks the agreement before the maintenance request and never changes its schedule or completion status.
