# Ajerni (أجرني)

A Jordan-focused Android and iOS real estate marketplace and digital agreement project. Flutter provides the Arabic and English experience. NestJS and Fastify own the business API. Supabase provides Auth, PostgreSQL, and Storage.

## Current implementation

- Connected Flutter supports public discovery, email sign-in, optional email-code signup and recovery, secure mobile sessions, self-profile setup, saved listings, owner listing management, private notifications, rental offers, messages, viewings, agreement draft reviews, active-tenancy workflows, and private listing reports and appeals. See the [connected Flutter setup](docs/engineering/g1-flutter-connected-discovery.md).
- The backend provides public property reads and verified lessor publishing, private rental offers and communications, version-specific contract reviews, inspection intake, reminders, listing moderation, maintenance, and a simulated rent ledger. The API verifies asymmetric Supabase JWTs and uses an RLS-bound user client for writes.
- The SQL migrations protect profile PII and private listing fields and filter unavailable listings from public reads. Participants can view processed inspection photos, review recorded findings, and compare handover reports. The local demo supports version-bound signing and access to a protected bilingual PDF that the QR verifier can check. The current bilingual listing search baseline uses deterministic rules.
- See the [feature version catalog](docs/engineering/feature-versions.md), [operations and mobile handoff](docs/engineering/g1-handoff.md), [branch and tag workflow](docs/engineering/git-workflow.md), and [OpenAPI JSON](docs/api/openapi.json).

## Run and verify

Run `node tool/verify.mjs` for the backend, Flutter, and PostgreSQL checks on your machine. See [local verification and CI](docs/engineering/local-ci.md), [the disposable backend setup](docs/engineering/local-backend.md), and [the repository layout](docs/engineering/repository-layout.md).

Use Node 24 LTS and Flutter 3.41.9. The [backend setup](backend/README.md) explains environment variables and OpenAPI export. Use an isolated stack and synthetic data for migration and sign-in tests.

The API uses `/api/v1`. Swagger UI is at `/api/docs` in development. The [Phase A handoff](Ajerni_Handoff.md) records the original design and implementation history.
