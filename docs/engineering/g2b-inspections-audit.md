# G2b manual handover inspection audit

An active contract's tenant or lessor can submit a check-in, routine, or check-out inspection. The report stores one to fifty ordered room and item observations, each with a condition and optional note. This is a private observation record. It does not represent both parties' acceptance or change a contract, deposit, or listing state.

| Boundary | Audit evidence |
| --- | --- |
| Contract scope | The database derives the inspector from the session and confirms that they belong to the contract. RLS restricts reports and findings to contract parties. Anonymous and outsider operations are denied. |
| Contract state | The command holds a shared contract lock while creating new reports and allows them only while the contract is active. Previously submitted reports remain readable and identical requests replay safely after completion. A draft or completed contract cannot receive a new report. |
| Safe input and append-only history | The API and the database reject unsupported finding fields, including attachment URLs. The report and all normalized findings are inserted in one transaction. Direct writes are withheld from regular roles. A participant's repeated key returns the same report for equivalent contents, and conflicting requests fail. |
| Legacy data and evidence | The API exposes only newly structured reports and has no grant on the old photo and defect JSON. Existing unstructured rows remain stored for explicit reconciliation. Photos, private evidence storage, signatures and PDF artifacts require separate review. |

## Mobile handoff

- `POST /api/v1/inspections` requires a bearer token and a UUID `Idempotency-Key`. Send `contractId`, `type`, optionally `summaryNotes`, and `findings`. Each finding uses `room`, `item`, `condition` and an optional `note`.
- `GET /api/v1/inspections?contractId=<UUID>` lists report metadata in UUID order with a stable cursor. `GET /api/v1/inspections/:id` returns private ordered observations and the author's summary note.
- Use 409 for conflicting request keys or an inactive contract. Treat another participant's independent report as a separate record. Use the [generated API contract](../api/openapi.json) for field limits and allowed conditions.

Synthetic fixture contracts stand in for the not-yet-released signing and activation workflow. Run the migration and the participant/legacy/attachment matrix on an isolated Supabase environment, then integrate mobile and private photo policies. This branch does not activate any contract or apply any hosted migration.

Local OpenAPI export passed, as did 5 unit tests, 18 Fastify tests, and all eight PostgreSQL fixture suites after nine migrations. The inspection fixture specifically exercised the participant boundary, confirmed an identical retry still works after completion, and verified that new reports and legacy attachment reads are denied where required.
