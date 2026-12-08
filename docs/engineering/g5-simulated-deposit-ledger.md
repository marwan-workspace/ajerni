# Simulated deposit ledger

Open a rental agreement’s **Rent ledger**, then expand **Simulated deposit**. The lessor proposes a hold amount in JOD and the tenant confirms it or records a disagreement. After confirmation, the lessor proposes an amount to return. The tenant confirms that exact proposal or records why they disagree. A confirmed full return ends in **returned**. A confirmed return below the held amount ends in **deducted**. The lessor can revise a disputed proposal.

After the tenant confirms a full return or a deduction, expand **Simulated deposit receipt**. It shows the exact held, returned, and deducted amounts, the confirmation time, and the immutable settlement event ID. Both participants see the same reference.

The simulation keeps separate deposit and recurring rent histories. It records amounts in integer fils and displays three decimal places. All returns must be between zero and the held amount. Deductions and disputes require a reason. Documents, agreement terms, rent charges, bank accounts and payment providers are outside the simulation.

Both agreement participants can read the private history. An active rental can start and confirm a hold. Active and completed rentals can settle a confirmed deposit. Every write carries an idempotency key and the current event ID, or null for the first hold. An unchanged retry succeeds without another event. Stale versions and mismatched key reuse return a conflict.

| REST operation | Contract |
| --- | --- |
| `GET /api/v1/deposit-ledger/{contractId}` | Bearer token, optional `before` cursor, `Cache-Control: no-store`. Returns current state, allowed actions and twenty events newest first. |
| `POST /api/v1/deposit-ledger/{contractId}/events` | Bearer token and UUID `Idempotency-Key`. The request body carries the action, expected event ID, amount where applicable and optional or required reason. Returns the latest ledger. |

Migration `202612080031` places an append-only event table in `ajerni_internal`. The authenticated RPCs authorize the caller against the agreement. The write serializes same-key replays and locks the agreement before comparing or appending a version. Client roles have no direct table access. The hosted smoke suite verifies both roles, the no-duplicate retry, stale acceptance, and a dispute followed by a revised full return.
