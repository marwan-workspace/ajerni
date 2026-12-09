# Ajerni (أجرني)

Ajerni is a Jordan-focused Android and iOS marketplace for property listings, rental negotiation, and digital agreements. Flutter provides Arabic and English interfaces. NestJS and Fastify provide the business API. Supabase provides Auth, PostgreSQL, and Storage.

## Start here

- [Version catalog](docs/releases/history.md) shows which tag, PR, and commit delivered each feature.
- [Branch guide](docs/governance/branches.md) shows where to start, which drafts are active, and which branches are historical.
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
