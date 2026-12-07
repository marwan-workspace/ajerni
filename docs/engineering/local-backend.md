# Run Ajerni locally

The development stack runs NestJS, PostgreSQL, Supabase Auth, PostgREST and private Storage on your machine. It uses an isolated Supabase CLI project. The first start needs internet access to download dependencies and container images.

## Start the stack

Install Node.js 24, a running Docker engine, and the [Supabase CLI 3.5.0 binary](https://github.com/supabase/cli/releases/tag/v3.5.0) on `PATH`. On Windows, Docker Desktop uses the WSL 2 backend. The commands run from the repository root in PowerShell or Bash.

```shell
npm ci --prefix backend
npm run build --prefix backend
node backend/scripts/local.mjs start
node backend/scripts/local.mjs smoke
node backend/scripts/local.mjs api
```

The final command runs the API in the foreground on `127.0.0.1:3000`. Use [health](http://127.0.0.1:3000/api/v1/health) and [Swagger](http://127.0.0.1:3000/api/docs) from that machine. After stopping the API with Ctrl+C, run `node backend/scripts/local.mjs stop` to stop the containers and keep local data. The Supabase gateway uses port 54321 and PostgreSQL uses 54322. Keep this development stack on a trusted machine with inbound access to its Docker-published ports blocked.

The runner creates `.ajerni-local-supabase/` with an initial migration from `supabase/schema.sql`, followed by copies of the repository migrations. It generates a private ES256 signing key and a JWT secret in that ignored directory, reads the local project credentials at runtime, and passes them to NestJS in memory. The regular `backend/.env` can stay in place. If you change branches and the migration snapshot differs, stop the stack and preserve the old workspace and Docker volumes before starting another history.

## Verify the full path

The smoke check starts a loopback-only API instance on a temporary port. It creates synthetic participants and two report reviewers, checks sign-in and profile permissions, verifies listing report and appeal access and decision retry, and checks a viewing reminder in both inboxes. It also submits an inspection and tests upload ownership, quarantine receipt and download denial using real Storage. Use a fresh development database for this check. It dispatches due viewing reminders and removes its own fixture records in reverse dependency order.

Run `node backend/scripts/local.mjs smoke --with-mobile` after `flutter pub get` to include the connected Flutter repositories. This covers the tenant favorites path and verified lessor draft creation, editing, publication and archival. The runner provisions a temporary lessor through the disposable PostgreSQL connection and removes the account and its test listings when done.

The API’s loopback HTTP option requires both `NODE_ENV=development` and `AJERNI_LOCAL_SUPABASE=true`. The runner sets both. The guard continues to require a valid asymmetric JWT with the configured issuer, authenticated audience and role, UUID subject, and expiry. Production deployments still require an HTTPS project URL.

## Team handoff

- **Marwan** owns this development environment, backend permissions, migration replay, and the hosted rollout decision.
- **Awni** can run the connected email, self-profile, discovery and saved-listing flows against the local stack using the [Flutter setup](g1-flutter-connected-discovery.md). Use the local OpenAPI contract when connecting owner and participant flows.
- **Bushra** can record two-account smoke evidence and verify the connected Flutter flows on target devices in Arabic and English.
