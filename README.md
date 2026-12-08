# Ajerni (أجرني)

A Jordan-focused Android and iOS real estate marketplace and digital agreement project. Flutter provides the Arabic and English experience. NestJS and Fastify own the business API. Supabase provides Auth, PostgreSQL, and planned private media storage. A private Python/FastAPI service remains an option for specialized AI inference at later gates.

## Current implementation

- Connected Flutter supports public discovery, email sign-in, optional email-code signup and recovery, secure mobile sessions, self-profile setup, saved listings, owner listing management, private notifications, rental offers, messages, viewings, agreement draft reviews, active-tenancy workflows, and private listing reports and appeals. See the [connected Flutter setup](docs/engineering/g1-flutter-connected-discovery.md).
- The backend provides public property reads and verified lessor publishing, private rental offers and communications, version-specific contract reviews, inspection intake, reminders, listing moderation, maintenance, and a simulated rent ledger. The API verifies asymmetric Supabase JWTs and uses an RLS-bound user client for writes.
- The SQL migrations protect profile PII and private listing fields and filter unavailable listings from public reads. Participants can view processed inspection photos, review recorded findings, and compare handover reports. Contract issuance, signing, and broader AI evaluation remain separate delivery gates.
- See the [feature version catalog](docs/engineering/feature-versions.md), [operations and mobile handoff](docs/engineering/g1-handoff.md), [branch and tag workflow](docs/engineering/git-workflow.md), and [OpenAPI JSON](docs/api/openapi.json).

## Run and verify

For a cloud-free development environment, see [Run Ajerni locally](docs/engineering/local-backend.md).

Use Node 24 LTS for the backend workflow and a Flutter SDK compatible with Dart 3.11 for mobile. Install backend dependencies from the lockfile. Keep backend configuration in a git-ignored local .env with an HTTPS development Supabase origin and a publishable/anon key. See backend/.env.example. Use an isolated project and synthetic data to test the migrations and real tokens.

```powershell
cd backend
npm ci
npm run lint
npm test -- --runInBand
npm run test:e2e -- --runInBand
npm run openapi:export
npm run start:dev
```

The API uses /api/v1. Swagger UI is at /api/docs in non-production environments. The legacy [Phase A handoff](Ajerni_Handoff.md) records design and implementation history. The active roadmap uses gated increments, starting with G1 property and auth integration.
