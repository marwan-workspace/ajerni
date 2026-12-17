# HTTP API

The NestJS business API uses `/api/v1`, a shared validation pipe and a structured error envelope. The [OpenAPI contract](openapi.json) describes public projections and authenticated workflows. Swagger UI at `/api/docs` is enabled only in development.

## Health probes

| Endpoint | Success | Failure | Scope |
| --- | --- | --- | --- |
| `GET /api/v1/health` | 200 with service, status and timestamp | No response if the process is unavailable | Process liveness |
| `GET /api/v1/health/ready` | 200 with status `ready` | 503 with the shared service-unavailable envelope | Public listing read through Supabase |

Readiness sends a HEAD request for at most one public property ID. An empty inventory is healthy. The probe aborts after 1.5 seconds, coalesces concurrent checks and reuses either outcome for two seconds per process. Both endpoints prohibit client caching. Readiness does not check sign-in, private media, email, worker scheduling or privileged operations. Exercise those separately during deployment and recovery.

## Contract verification

Generate the [endpoint inventory](endpoint-inventory.md) with the pinned backend dependencies installed. Run from the repository root.

```sh
npm run openapi:export --prefix backend
node docs/api/inventory.mjs
npm run openapi:check --prefix backend
node docs/api/inventory.mjs --check
npm run test:e2e --prefix backend -- --runInBand
```

The inventory links handlers, compares direct Supabase guards with bearer declarations and records no-store headers, parameters, response types and required retry keys. The isolated HTTP suite challenges each private operation without credentials. Review the generated diff with affected mobile repositories and link separate permission, retry and business-rule evidence in the PR.
