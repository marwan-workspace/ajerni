# Ajerni current architecture (as built)

**Status date:** 11 December 2026. The earlier Phase A handoff content is superseded; its FastAPI option is not an implementation instruction.

## System shape

```text
Flutter mobile app (Dart, Android/iOS, Arabic + English)
       │ Supabase Auth JWT + REST /api/v1
       ▼
NestJS application on Fastify
  ├─ validation, DTOs, guards, common error envelope, OpenAPI
  ├─ domain modules: profiles, properties, offers, messages,
  │  viewings, contracts, inspections, maintenance, ledgers,
  │  notifications and reporting/moderation
  └─ Supabase service: user-scoped and admin-scoped clients
       │ PostgREST / SQL RPC / Storage
       ▼
Supabase Auth + PostgreSQL/RLS + private/public media buckets
```

There is no separate web frontend or FastAPI service in the current architecture. Local development uses Docker Desktop, pinned Supabase CLI, synthetic Auth accounts, PostgreSQL, Storage and Mailpit. Staging/production are separate and were not validated in this resume.

## Boundaries

- `lib/`: Flutter presentation/navigation/localization, providers/repositories, Auth session, API clients and models. The UI uses repositories; it has no service-role key and does not write protected tables directly.
- `backend/src/main.ts`: Fastify, `/api/v1`, request validation, error mapping and development Swagger. `backend/src/<domain>/`: controllers/DTOs and domain services. `backend/src/supabase/`: authenticated RLS user client isolated from the privileged admin client.
- `supabase/schema.sql`: initial schema snapshot. Ordered migrations in `supabase/migrations/` evolve tables, policies, RPCs and constraints.
- `docs/api/openapi.json`: generated HTTP contract; export/review it with controller and DTO changes.
- `.ajerni-local-supabase/`, `.ajerni-tools/` and local demo data are ignored machine state, not source-of-truth artifacts.

## Auth, API and data flow

The API uses typed/validated DTOs under `/api/v1`; Swagger/OpenAPI describes requests and responses. `SupabaseAuthGuard` verifies Supabase JWTs via JWKS/`jose`. A validated subject selects user-scoped operations that retain RLS. The admin/service-role client remains server-only and is used only after explicit participant/staff authorization for narrow server-side RPCs. Public listing projections omit private address, precise location and other restricted fields. Errors use the shared API envelope; mobile code should map the typed contract, not raw Supabase errors.

Data flow: Flutter form → Nest DTO → domain service → PostgreSQL transaction/RPC under RLS → typed response. Listing and private inspection/maintenance media use quarantine/processing and scoped delivery. Signing issues an immutable demo PDF with SHA-256; verification hashes a selected local file in the browser without uploading it.

## Data, media and ML boundary

There is no integrated production ML service in this branch. False Listings Detection is a deterministic exact-processed-photo rule for human review; bilingual search uses deterministic parsing. Legal Copilot has a local Flutter and API path for fictional passages. Valuation remains an offline exercise. They do not prove a model, provider integration, training pipeline or Jordan-specific accuracy.

## Local endpoints

- Host API/Auth: `127.0.0.1:3000` / `127.0.0.1:54321`.
- Android emulator host alias: `10.0.2.2:3000` / `10.0.2.2:54321`.
- Mailpit: `127.0.0.1:54324`.
- Current PDF QR encodes loopback. A phone's `127.0.0.1` is the phone itself; configure and test a reachable demo verifier origin before physical QR acceptance.

See [local backend](local-backend.md), [OpenAPI](../api/openapi.json), and [handoff](../../AJERNI_HANDOFF.md).
See [the architecture diagrams](../architecture/README.md) and [the data dictionary](../database/data-dictionary.md).
