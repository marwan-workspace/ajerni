# System architecture

Flutter uses connected repositories behind the application router. Public discovery consumes the public property projection, while signed-in flows send a Supabase access token to the API. NestJS validates requests before calling Supabase. PostgreSQL policies and transactional RPCs enforce actor scope and consistency. Supabase Storage and processing workers/services handle applicable listing and inspection media. Some protected demo artifacts and photos are stored in PostgreSQL.

```mermaid
flowchart LR
    Flutter[Flutter mobile app]
    Auth[Supabase Auth]
    API[NestJS and Fastify API]
    SQL[PostgreSQL policies and RPCs]
    Storage[Supabase private Storage]
    Flutter --> Auth
    Flutter --> API
    API --> SQL
    API --> Storage
```

| Component | Responsibility | Entry point |
| --- | --- | --- |
| Flutter | Connected routes, secure sessions, bilingual presentation and local demo screens | [Router](../../lib/src/core/router/app_router.dart) |
| HTTP | Versioned routes, validation, error envelope and token guards | [Bootstrap](../../backend/src/main.ts), [app configuration](../../backend/src/http/configure-app.ts) |
| Product modules | Profiles, properties, discovery, negotiation, communications, contracts, reports, inspections, notifications, maintenance, rent and deposits | [NestJS module registration](../../backend/src/app.module.ts) |
| Supabase | Auth-backed sessions, role-scoped access, private media and transactions | [Supabase clients](../../backend/src/supabase/supabase.service.ts), [database guide](../database/README.md) |

Prototype routes and mock repositories remain in the Flutter tree for the legacy flow. Implementation status follows connected routes, registered APIs, migration behavior and verification. The [requirements matrix](../requirements/traceability.md) records the scope of AI and civic services.

## Ajerni engineering atlas

Read [current architecture](../engineering/current-architecture.md) for the trust boundaries and [database overview](../database/database-overview.md) for declared keys. These diagrams describe the GP1 design in the local implementation. They do not certify device or staging acceptance. The activation and successor paths in views 16–18 require migration 051 and the corresponding demo API. View 28 separates fictional testing from the remaining approval process. View 30 describes the intended workflow.

Each numbered source is editable Mermaid. To render the PDFs and SVGs, see [database rendering](../database/README.md).

| No. | Diagram | Evidence and context |
|---|---|---|
| 1 | [System context](01-system-context.mmd) | [current-architecture](../engineering/current-architecture.md) |
| 2 | [System architecture](02-system-architecture.mmd) | [current-architecture](../engineering/current-architecture.md) |
| 3 | [Flutter architecture](03-flutter-architecture.mmd) | [g1-flutter-connected-discovery](../engineering/g1-flutter-connected-discovery.md) |
| 4 | [NestJS modules](04-nestjs-modules.mmd) | [current-architecture](../engineering/current-architecture.md) |
| 5 | [Database architecture](05-database-architecture.mmd) | [database-reference](../engineering/database-reference.md) |
| 6 | [Local Docker deployment](06-local-docker-deployment.mmd) | [local-backend](../engineering/local-backend.md) |
| 7 | [Authentication](07-authentication.mmd) | [current-architecture](../engineering/current-architecture.md) |
| 8 | [Property publication](08-property-publication.mmd) | [g1-owner-listing-lifecycle](../engineering/g1-owner-listing-lifecycle.md) |
| 9 | [Search and discovery](09-search-and-discovery.mmd) | [g6-opt-in-map-discovery](../engineering/g6-opt-in-map-discovery.md) |
| 10 | [Offers and counteroffers](10-offers-and-counteroffers.mmd) | [g2a-offer-handoff](../engineering/g2a-offer-handoff.md) |
| 11 | [Agreement generation](11-agreement-generation.mmd) | [g2b-contract-draft-audit](../engineering/g2b-contract-draft-audit.md) |
| 12 | [Agreement revision and approval](12-agreement-revision-and-approval.mmd) | [g2b-rental-agreement-revisions](../engineering/g2b-rental-agreement-revisions.md) |
| 13 | [Simulated signing](13-simulated-signing.mmd) | [g2b-demo-agreement-signing](../engineering/g2b-demo-agreement-signing.md) |
| 14 | [PDF issuance and QR verification](14-pdf-issuance-and-qr-verification.mmd) | [g2b-private-demo-agreement-pdf](../engineering/g2b-private-demo-agreement-pdf.md) |
| 15 | [Rental listing states](15-rental-listing-states.mmd) | [g1-owner-listing-lifecycle](../engineering/g1-owner-listing-lifecycle.md) |
| 16 | [Agreement states](16-agreement-states.mmd) | [g2b-frozen-agreement-review-copy](../engineering/g2b-frozen-agreement-review-copy.md) |
| 17 | [Tenancy lifecycle](17-tenancy-lifecycle.mmd) | [g5-lease-expiry-reminders](../engineering/g5-lease-expiry-reminders.md) |
| 18 | [Renewal workflow](18-renewal-workflow.mmd) | [g5-lease-renewal-requests](../engineering/g5-lease-renewal-requests.md) |
| 19 | [Inspection workflow](19-inspection-workflow.mmd) | [g2b-processed-inspection-photos](../engineering/g2b-processed-inspection-photos.md) |
| 20 | [Maintenance workflow](20-maintenance-workflow.mmd) | [g5-maintenance-requests](../engineering/g5-maintenance-requests.md) |
| 21 | [Payment and deposit simulation](21-payment-and-deposit-simulation.mmd) | [g5-simulated-deposit-ledger](../engineering/g5-simulated-deposit-ledger.md) |
| 22 | [Reporting and appeals](22-reporting-and-appeals.mmd) | [g3-listing-report-appeals-audit](../engineering/g3-listing-report-appeals-audit.md) |
| 23 | [Identity review](23-identity-review.mmd) | [g3-simulated-identity-review](../engineering/g3-simulated-identity-review.md) |
| 24 | [Ownership review](24-ownership-review.mmd) | [g3-simulated-ownership-review](../engineering/g3-simulated-ownership-review.md) |
| 25 | [False Listings Detection](25-false-listings-detection.mmd) | [g3-false-listings-detection](../engineering/g3-false-listings-detection.md) |
| 26 | [Property History](26-property-history.mmd) | [g5-private-property-history](../engineering/g5-private-property-history.md) |
| 27 | [Natural-language search](27-natural-language-search.mmd) | [g6-bilingual-listing-search](../engineering/g6-bilingual-listing-search.md) |
| 28 | [Legal Copilot](28-legal-copilot.mmd) | [gp1-legal-copilot-fixture](../engineering/gp1-legal-copilot-fixture.md) |
| 29 | [Local CI pipeline](29-local-ci-pipeline.mmd) | [local-ci](../engineering/local-ci.md) |
| 30 | [Git branching and release](30-git-branching-and-release.mmd) | [git-workflow](../engineering/git-workflow.md) |
