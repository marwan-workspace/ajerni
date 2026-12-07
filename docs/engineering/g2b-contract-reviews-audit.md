# G2b exact-version review audit

Contract participants can read decisions and record an approval or request changes for the latest draft version. The API uses `GET` and `POST /api/v1/contracts/:id/versions/:versionId/reviews`. The caller supplies only a decision and an optional private note. The contract, version, and reviewer are bound by the two URL IDs and the authenticated subject.

| Boundary | Audit evidence |
| --- | --- |
| Participant-only reads and decisions | Read policies inherit the private contract and version scopes. The outsider fixture gets no rows and cannot record a decision. The authenticated client has no direct review write grant. |
| Exact version and immutable decisions | The review command locks the contract and verifies the requested version belongs to it. One decision per party per version is enforced by a unique key. Identical retries return the same review. Changed retries are denied. Reviews from version one do not approve version two. Future version writers must use the contract lock and update the contract's revision stamp in their transaction. |
| Approval status stays distinct from signing | The display summary uses `awaiting_review`, `one_approved`, `both_approved`, or `changes_requested`. Two approvals leave the contract in draft. Review rows do not record OTP, PDF approval, or signature evidence. |
| Request shape | Fastify rejects missing authentication, a supplied reviewer identity, and unsupported actions such as `signed`. The OpenAPI document separates review actions from contract creation. |

Local build and OpenAPI export passed, 5 unit and 17 Fastify tests passed, and all six PostgreSQL 18 fixture suites passed after replaying the baseline and seven migrations.

Before a hosted rollout, verify PostgREST access with two participant accounts and an unrelated account. Do not use the aggregate display state as a signing decision. The later artifact/signing workflow must check the exact current version, the participants' decisions, the reviewed template, the private artifact digest, and any required step-up proof in its own server-side transaction. If a party requests changes, a new reviewed version is needed. This slice provides the decision record while version authoring remains a separate feature.

For Windows development, run the disposable database verification from the repo root:

```powershell
& ./supabase/tests/Test-LocalMigrations.ps1 -PostgresBin 'C:/Program Files/PostgreSQL/18/bin'
```

This creates a loopback-only database and replays the baseline, migrations and tests against synthetic roles. Use it instead of running fixture scripts in hosted Supabase.
