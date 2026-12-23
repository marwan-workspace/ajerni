# Ajerni (أجرني)

For a local presentation use the [connected Android rehearsal](docs/engineering/gp1-rehearsal.md). Run the [matched migrations and client](docs/engineering/v3-connected.md). The fixture experience requires an explicit debug setting. See [API readiness and authentication coverage](docs/api/README.md) and the [release preflight](docs/deployment/runtime.md).

See the [V3 execution record](docs/engineering/v3-execution-state.md) for the 17 December baseline, active work and verification gates. Earlier checkpoints below are historical.

Ajerni is a Jordan-focused Android and iOS marketplace for property listings, rental negotiation, and digital agreements. Flutter provides Arabic and English interfaces. NestJS and Fastify provide the business API. Supabase provides Auth, PostgreSQL, and Storage.

## Start here

- [Version catalog](docs/releases/history.md) shows which tag, PR, and commit delivered each feature.
- [Branch guide](docs/governance/branches.md) shows where to start, which drafts are active, and which branches are historical.
- [Reliability review](docs/engineering/reliability-review.md) covers the integration result, security controls, performance measurement and local regression checks.
- [Project status](PROJECT_STATUS.md) records the integration baseline and release blockers.
- [Requirements matrix](docs/requirements/traceability.md) maps functional and AI requirements to code, issues, evidence, and acceptance criteria.
- [Architecture](docs/architecture/README.md) and [OpenAPI](docs/api/openapi.json) describe how the mobile app and backend fit together.
- [Roadmap](ROADMAP.md), [contribution workflow](CONTRIBUTING.md), and [release policy](docs/releases/README.md) govern new work.
- [Engineering audit](docs/governance/audit.md) links the branch, PR, attribution, and risk inventories.

## Local development

Use the committed lockfiles, Node 24 for CI parity, and Flutter 3.41.9 for the hosted test configuration. Use a disposable Supabase environment and synthetic accounts. Start with the [disposable stack runbook](docs/engineering/local-backend.md) and [connected Flutter setup](docs/engineering/g1-flutter-connected-discovery.md).

```powershell
cd backend
npm ci
npm run build
npm run lint
npm test -- --runInBand
npm run test:e2e -- --runInBand
```

The API uses `/api/v1`. Development Swagger is at `/api/docs`. See [testing](docs/testing/README.md) for migration replay and disposable end-to-end checks, and [security](SECURITY.md) for handling credentials and private data.

## Current implementation

- Connected Flutter supports public discovery, email sign-in, optional email-code signup and recovery, secure mobile sessions, self-profile setup, saved listings, owner listing management, private notifications, rental offers, messages, viewings, agreement draft reviews, active-tenancy workflows, and private listing reports and appeals. See the [connected Flutter setup](docs/engineering/g1-flutter-connected-discovery.md).
- The backend provides public property reads and verified lessor publishing, private rental offers and communications, version-specific contract reviews, inspection intake, reminders, listing moderation, maintenance, and a simulated rent ledger. The API verifies asymmetric Supabase JWTs and uses an RLS-bound user client for writes.
- The SQL migrations protect profile PII and private listing fields and filter unavailable listings from public reads. Participants can view processed inspection photos, review recorded findings, and compare handover reports. The local simulation supports version-bound signing and access to a protected bilingual PDF that the QR verifier can check. The current bilingual listing search baseline uses deterministic rules.
- See the [feature version catalog](docs/engineering/feature-versions.md), [operations and mobile handoff](docs/engineering/g1-handoff.md), [branch and tag workflow](docs/engineering/git-workflow.md), and [OpenAPI JSON](docs/api/openapi.json).

## Run and verify

Run `node tool/verify.mjs` for the backend, Flutter, and PostgreSQL checks on your machine. See [local verification and CI](docs/engineering/local-ci.md), [the disposable backend setup](docs/engineering/local-backend.md), and [the repository layout](docs/engineering/repository-layout.md).

Use Node 24 LTS and Flutter 3.41.9. The [backend setup](backend/README.md) explains environment variables and OpenAPI export. Use an isolated stack and synthetic data for migration and sign-in tests.

The API uses `/api/v1`. Swagger UI is at `/api/docs` in development. Start a new session with the [current engineering handoff](AJERNI_HANDOFF.md). The old Phase A handoff is retained in Git history, not as current instructions. See the [as-built architecture](docs/engineering/current-architecture.md), [requirements](docs/engineering/project-requirements.md), [feature status matrix](docs/engineering/feature-status-matrix.md), [technical decisions](docs/engineering/technical-decisions.md), [database reference](docs/engineering/database-reference.md), and [current GP1 resume audit](docs/engineering/gp1-resume-audit-2026-12-11.md).
