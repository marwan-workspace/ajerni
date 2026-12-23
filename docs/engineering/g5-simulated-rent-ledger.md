# Simulated rental ledger

This increment implements the recurring-rent record slice of FR-23. On an active rental with an explicit contractual monthly rent, the lessor can create one charge per month. PostgreSQL copies the agreed JOD amount and checks that the due date falls within the agreement. The tenant records a simulated payment and the lessor reconciles it. The immutable charge and action history are private to the contract participants.

Use `GET /api/v1/rent-ledger?contractId=...` to list entries, `POST /api/v1/rent-ledger` to create a charge, and `POST /api/v1/rent-ledger/{id}/simulate-payment` or `/reconcile` for the two actions. Each write takes an `Idempotency-Key`. Exact retries are safe. PostgreSQL locks individual charges for competing actions and enforces unique entries by contract and due month.

In an unpaid rent charge, the tenant can choose **Simulate CliQ payment**. This sends a separate simulation command to `POST /api/v1/rent-ledger/{id}/simulate-cliq` using the existing charge and UUID idempotency key. It uses no bank details or external provider. A new simulated payment requires an active rental. An exact retry remains safe after the rental closes. The lessor reconciles the payment normally. The resulting receipt labels the source as `cliq_demo`.

Every receipt carries `mode: simulated`. The workflow records a synthetic full payment and reconciliation. Deposits, partial payments, payment disputes, external payment providers and real transfers are separate work. Tests use synthetic active contracts and include denial of outsider reads, role checks, chronological transitions and concurrent replay.
