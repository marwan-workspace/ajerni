# Run Ajerni locally

The development stack runs NestJS, PostgreSQL, Supabase Auth, PostgREST and private Storage on your machine. It uses an isolated Supabase CLI project. The first start needs internet access to download dependencies and container images.

## Start the stack

Install Node.js 24, a running Docker engine, and the [Supabase CLI 3.5.0 binary](https://github.com/supabase/cli/releases/tag/v3.5.0) on `PATH`. The Supabase CLI can be kept in an ignored project tools directory and added to the current shell's `PATH`. Check that `docker version` prints a Server section and `supabase --version` returns `3.5.0`. The commands run from the repository root in PowerShell or Bash.

```shell
npm ci --prefix backend
npm run build --prefix backend
node backend/scripts/local.mjs start
node backend/scripts/local.mjs smoke
node backend/scripts/local.mjs api
```

The final command runs the API in the foreground on `127.0.0.1:3000`. Use [health](http://127.0.0.1:3000/api/v1/health) and [Swagger](http://127.0.0.1:3000/api/docs) from that machine. After stopping the API with Ctrl+C, run `node backend/scripts/local.mjs stop` to stop the containers and keep local data. The Supabase gateway uses port 54321 and PostgreSQL uses 54322. Keep this development stack on a trusted machine with inbound access to its Docker-published ports blocked.

After checking the CLI and Docker, the runner creates `.ajerni-local-supabase/` with an initial migration from `supabase/schema.sql`, followed by copies of the repository migrations. It generates a private ES256 signing key and a JWT secret in that ignored directory, reads the local project credentials at runtime, and passes them to NestJS in memory. The regular `backend/.env` can stay in place. If you change branches and the migration snapshot differs, stop the stack and preserve the old workspace and Docker volumes before starting another history.

## Verify the full path

The smoke check starts a loopback-only API instance on a temporary port. It creates synthetic participants and two report reviewers, checks sign-in and profile permissions, verifies listing report and appeal access and decision retry, and checks a viewing reminder in both inboxes. It also submits an inspection and tests upload ownership, quarantine receipt and download denial using real Storage. Use a fresh development database for this check. It dispatches due viewing reminders and removes its own fixture records in reverse dependency order.

Run `node backend/scripts/local.mjs smoke --with-mobile` after `flutter pub get` to include the connected Flutter repositories. This covers the tenant favorites path and verified lessor draft creation, editing, publication and archival. The runner provisions a temporary lessor through the disposable PostgreSQL connection and removes the account and its test listings when done.

The API’s loopback HTTP option requires both `NODE_ENV=development` and `AJERNI_LOCAL_SUPABASE=true`. The runner sets both. The guard continues to require a valid asymmetric JWT with the configured issuer, authenticated audience and role, UUID subject, and expiry. Production deployments still require an HTTPS project URL.

### Optional phone QR rehearsal on a private LAN

The API and Supabase stay on laptop loopback. For a USB-connected test Android with debugging already enabled, use `adb -s <serial> reverse tcp:3000 tcp:3000` on a trusted test device. The existing loopback QR will then resolve to the laptop. Remove the mapping after use with `adb -s <serial> reverse --remove tcp:3000` if you created it. This route works for an already issued PDF.

For an untethered phone use a trusted HTTPS endpoint restricted to the verifier. Use a hostname with a certificate trusted on the device. Configure an existing HTTPS proxy to forward only GET requests matching `^/api/v1/agreement-verification/[a-fA-F0-9-]{36}$` to `http://127.0.0.1:3000` without cookies, authorization, caching or path logging. Deny all other paths. Never forward the private PDF, Swagger, Auth or database routes. Do not ignore certificate errors.

```powershell
$env:AJERNI_LOCAL_DEMO_NETWORK = 'true'
$env:AJERNI_DEMO_VERIFICATION_BASE_URL = 'https://verify.example.test'
node backend/scripts/local.mjs api --with-demo-signing
```

Replace the example with the approved origin. These settings only select the URL printed on new PDFs. They do not set up DNS, certificates or a proxy. Plain LAN HTTP lacks the secure context needed by Web Crypto. Remove both environment variables for laptop use. Existing PDFs keep their original QR and digest. Check the original and a modified copy separately.

## GP1 rental rehearsal

Use the [seeded Pixel walkthrough](gp1-rehearsal.md) to automate setup. The manual route below also works without pre-created accounts.

From the project root, make the project Flutter SDK available as `flutter` and use the package cache for this checkout. Check `docker version` and `supabase --version` before starting. If `smoke` reports that the disposable stack needs preparation, run `start` first. A running Supabase container stack and a built backend are required for connected checks. The Flutter suite can run without them, with the connected tests skipped.

Run the automated rehearsal:

```powershell
npm run build --prefix backend
node backend/scripts/local.mjs start
node backend/scripts/local.mjs smoke --with-mobile
```

The runner creates and cleans up synthetic accounts and listings. It starts a temporary API, enables local simulated signing, and uses Mailpit for the codes. The connected suite checks listing publication, offers and counteroffers, stale revisions, exact-version review, signing, repeat-safe issuance, PDF downloads, and unauthorized account boundaries. It uses the Flutter repository layer. Record the interactive mobile rehearsal separately.

For the interactive rehearsal, run `node backend/scripts/local.mjs api --with-demo-signing` in a separate terminal. Start the debug Flutter app with the [connected API and Auth settings](g1-flutter-connected-discovery.md#connect-an-account) and add `--dart-define=AJERNI_DEMO_SIGNING=true` and `--dart-define=AJERNI_EMAIL_CODES_ENABLED=true`. From **Account** in the app, create a synthetic owner at `owner@example.test`, a renter, and an unrelated account. Use Mailpit at `http://127.0.0.1:54324` to confirm each address, then sign in and create a profile for each account. The disposable config disables Studio, so this route uses the mobile account screens directly.

Open PostgreSQL for the disposable project and mark only the synthetic owner as a verified lessor. The update should affect one row.

```shell
docker exec -it supabase_db_ajerni-local psql -X -U postgres
```

```sql
update public.profiles as profile
set role = 'lessor', is_verified = true
from auth.users as account
where profile.id = account.id and account.email = 'owner@example.test';
```

Sign the owner in again to reload the profile. Give the renter and unrelated account ordinary tenant profiles.

| Step | Expected result |
| --- | --- |
| List and negotiate | The owner publishes a synthetic rental. The renter finds it and submits an offer. The owner counters and the renter accepts the current revision. The listing leaves public search while reserved. |
| Review the agreement | Both accounts open the same draft from the accepted offer. Revise a term, check that an outdated decision cannot approve the new terms, and approve the same current version with both accounts. |
| Sign the demo | Both participants give explicit simulation consent, obtain their own code from the local Mailpit inbox on port 54324, and confirm the current version. The agreement remains a simulation draft. |
| Check the issued PDF and QR | Both participants can save the bilingual PDF and obtain the same bytes on repeat. Open the QR link on the computer hosting the simulation API on port 3000. Verify the issued file and then a modified local copy. |
| Check an unrelated account | The third account cannot read the private agreement, issued PDF, conversation, or private inspection photos. Check inspection photos on an active synthetic tenancy fixture. Simulation signing leaves the agreement in draft. |
| Check an existing active tenancy | Use the separate active fixture from the connected smoke suite to exercise maintenance, participant-only photos, and the simulated rent ledger. Record separately whether the tenancy used a smoke fixture or explicit simulated activation after PDF issuance. |

If the container stack is unavailable, the [local verification groups](local-ci.md) can still check migrations, database permissions, retries, and Flutter and NestJS behavior at their own layers. Record the connected rehearsal as pending in that situation.

## Team handoff

- **Marwan** owns this development environment, backend permissions, migration replay, and the hosted rollout decision.
- **Awni** can run the connected email, self-profile, discovery and saved-listing flows against the local stack using the [Flutter setup](g1-flutter-connected-discovery.md). Use the local OpenAPI contract when connecting owner and participant flows.
- **Bushra** can record two-account smoke evidence and verify the connected Flutter flows on target devices in Arabic and English.
