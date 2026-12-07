# G2b accepted-offer contract draft audit

This increment connects the accepted rental revision to a private contract draft. The API exposes `POST /api/v1/contracts/from-offer`, taking only an offer UUID, and participant-only listing and detail routes. The server resolves both parties, property, and exact revision. The initial version stores the agreed monthly amount and dates. No total is derived from an open-ended lease or from an unreviewed proration rule.

| Security and correctness claim | Evidence |
| --- | --- |
| Both participants can retrieve the same draft | The SQL function locks the property before the offer, checks the accepted revision, and uses the existing unique offer link. The owner and tenant fixture calls return the same UUID. |
| A pending or unrelated offer cannot create a draft | The pending-offer fixture receives a conflict; a third account cannot see the contract or call its draft command for that offer. The API rejects client-provided parties and status. |
| The draft preserves agreed terms | Foreign keys bind to the stored offer revision. The fixture counters to revision two and verifies that its amount and dates become version one. An existing incompatible legacy contract produces a conflict for reconciliation. |
| Regular clients cannot rewrite history or access artifacts | RLS limits version reads to the contract participants. Ordinary roles have no direct update or insert grants. API projections omit PDF URLs, digests and signing attributes. The fixture checks that the first version has no implied total or signatures. |

TypeScript build and OpenAPI export passed, 5 unit and 16 Fastify tests passed, and disposable PostgreSQL 18.7 successfully replayed the baseline, all six migrations and all five SQL suites. No Supabase deployment or existing data was changed. Check actual Data API grants and schema compatibility in an isolated Supabase project. The fixture proves command replay and constraints, while hosted concurrent execution is separate acceptance work.

The mobile team can map this endpoint to a read-only draft display with `status: draft` and a version list. Keep reviewed templates, new version authoring, approvals, PDFs, signing, audit events, signing storage and independent agreements as separate features. Legacy contracts keep their prior price totals and may have no version rows until reconciled.
