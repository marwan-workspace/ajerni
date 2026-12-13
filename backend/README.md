# Ajerni backend

The NestJS and Fastify API serves the Flutter Android and iOS app. Business endpoints use `/api/v1`. Swagger UI is available at `/api/docs` in development. The [versioned OpenAPI contract](../docs/api/openapi.json) describes request and response shapes.

## Run and verify

From the repository root:

```shell
npm ci --prefix backend
node tool/verify.mjs backend
```

Use the [disposable local backend](../docs/engineering/local-backend.md) for synthetic end-to-end testing with PostgreSQL, Auth and Storage. For development against an authorized HTTPS Supabase project, set the values listed in [`.env.example`](.env.example) in a local `.env` and run `npm run start:dev` from `backend/`.

The API verifies asymmetric Supabase JWTs. Public reads use the anonymous client, user operations go through the caller's RLS-bound client, and a small set of controlled server operations use a separately configured service role client. Keep that key server-side.

Run `npm run openapi:export` from `backend/` when HTTP routes or DTOs change. See [local verification and CI](../docs/engineering/local-ci.md) for database, mobile and connected checks and [the repository layout](../docs/engineering/repository-layout.md) for module boundaries.
