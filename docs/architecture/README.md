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

Prototype routes and mock repositories remain in the Flutter tree for the legacy flow. Implementation status follows connected routes, registered APIs, migration behavior and verification. The planned AI and civic service work appears in the [requirements matrix](../requirements/traceability.md).
