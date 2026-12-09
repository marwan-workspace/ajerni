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

## GP1 rental rehearsal

From the project root, make the project Flutter SDK available as `flutter` and use the package cache for this checkout. Check `docker info` and `supabase --version` before starting. If `smoke` reports that the disposable stack needs preparation, run `start` first. A running Supabase container stack and a built backend are required for connected checks. The Flutter suite can run without them, with the connected tests skipped.

Run the automated rehearsal:

```powershell
npm run build --prefix backend
node backend/scripts/local.mjs start
node backend/scripts/local.mjs smoke --with-mobile
```

The runner creates and cleans up synthetic accounts and listings. It starts a temporary API, enables local demo signing, and uses Mailpit for the codes. The connected suite checks listing publication, offers and counteroffers, stale revisions, exact-version review, signing, repeat-safe issuance, PDF downloads, and unauthorized account boundaries. It uses the Flutter repository layer. Record the interactive mobile rehearsal separately.

For the interactive rehearsal, run `node backend/scripts/local.mjs api --with-demo-signing` in a separate terminal. Start the debug Flutter app with the [connected API and Auth settings](g1-flutter-connected-discovery.md#connect-an-account) and add `--dart-define=AJERNI_DEMO_SIGNING=true`. In the disposable Auth dashboard, create three confirmed `@example.test` accounts and sign in once to provision each profile. For the owner only, use the same synthetic profile setup as the runner in the **disposable** database. Replace the placeholder with that synthetic user's ID.

```sql
update public.profiles
set role = 'lessor', is_verified = true
where id = '<synthetic owner UUID>';
```

Sign the owner in again to reload the profile. Give the renter and unrelated account ordinary tenant profiles.

| Step | Expected result |
| --- | --- |
| List and negotiate | The owner publishes a synthetic rental. The renter finds it and submits an offer. The owner counters and the renter accepts the current revision. The listing leaves public search while reserved. |
| Review the agreement | Both accounts open the same draft from the accepted offer. Revise a term, check that an outdated decision cannot approve the new terms, and approve the same current version with both accounts. |
| Sign the demo | Both participants give explicit demo consent, obtain their own code from the local Mailpit inbox on port 54324, and confirm the current version. The agreement remains a demo draft. |
| Check the issued PDF and QR | Both participants can save the bilingual PDF and obtain the same bytes on repeat. Open the QR link on the computer hosting the demo API on port 3000. Verify the issued file and then a modified local copy. |
| Check an unrelated account | The third account cannot read the private agreement, issued PDF, conversation, or private inspection photos. Check inspection photos on an active synthetic tenancy fixture. Demo signing leaves the agreement in draft. |

If the container stack is unavailable, the [isolated PostgreSQL checks](../testing/README.md) can still verify database permissions and retries, and the Flutter and NestJS tests cover supported behaviour at their own layers. Record the connected rehearsal as pending in that situation.

## Team handoff

- **Marwan** owns this development environment, backend permissions, migration replay, and the hosted rollout decision.
- **Awni** can run the connected email, self-profile, discovery and saved-listing flows against the local stack using the [Flutter setup](g1-flutter-connected-discovery.md). Use the local OpenAPI contract when connecting owner and participant flows.
- **Bushra** can record two-account smoke evidence and verify the connected Flutter flows on target devices in Arabic and English.
