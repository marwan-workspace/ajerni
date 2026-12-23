# Ajerni technical decisions

**Current decision record** · 11 December 2026

| Topic | Decision | Reason / limit |
| --- | --- | --- |
| Client/backend | Flutter mobile; NestJS on Fastify; Supabase Auth, PostgreSQL/RLS and Storage. | Matches completed repository; old FastAPI/web alternatives are superseded. |
| HTTP contract | `/api/v1`, typed Nest DTOs, validation, shared error responses and generated OpenAPI. | Keeps Flutter/API behavior reviewable. |
| JWT/data clients | Supabase JWT via JWKS/`jose`; user RLS client for user work; isolated server admin client only for authorized backend operations. | No service-role access in the app; preserve RLS. |
| Agreement entry | Only an accepted rental offer creates an agreement draft; terms are structured and versioned. | Independent contracts and AI Contract Studio were removed. |
| Signing | Explicit simulation consent, local one-time codes and exact-version state; bilingual simulation PDF has SHA-256/QR. | Simulation only; no legal-signature or real tenancy activation claim. |
| Payments | JOD ledger, receipts and CliQ examples are simulated. | Records examples; moves no money and does not provide escrow. |
| Risk rules | **False Listings Detection** is an exact-photo staff signal. | Replaces FraudShield; not a broad fraud model and never auto-enforces a decision. |
| History | **Property History** is a private participant timeline for approved event types. | Not AI, not a public passport, and no cross-tenancy disclosure without an approved policy. |
| AI/scope | Manual inspections; YOLO, independent contracts, AI Contract Studio and AI negotiation assistance removed. Search remains deterministic. | Keeps GP1 scope realistic and evidence-based. |
| Local data | Synthetic accounts/records in disposable local Supabase. | Reproducible; no production/identity data. |
| QR verifier | Browser compares local PDF bytes to the issued digest; PDF itself is not uploaded. | Protects file privacy. Use adb reverse for loopback or a trusted verifier-only HTTPS proxy for a new PDF. Plain LAN HTTP cannot support the required browser digest reliably. |
| Git | Preserve authorship, published tags, branches and PRs. Review local feature stack before integration. | Avoid accidental release claims or history rewrite. |

## Simulation activation

Explicit activation follows both simulated signatures and PDF issuance. A successor goes through a new review. It cannot rewrite predecessor dates. Migrations 051 and 052 enforce these boundaries.

## Open decisions

Production legal validity/template review, identity provider, live civic connectivity, payment rails, public domain/origin, media retention, cross-tenancy history sharing, AI provider/data transfer, valuation scope and release-tag mapping need separate approval. Do not describe synthetic evidence as law, market accuracy, security certification or physical-device acceptance.

See [requirements](project-requirements.md), [database reference](database-reference.md), and [architecture](current-architecture.md).