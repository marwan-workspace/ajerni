# Run Ajerni checks locally

For the connected emulator build use [the simulation guide](gp1-rehearsal.md). Run `node tool/verify.mjs ai` for offline fixtures.

The backend CI job also runs the Python valuation suite on temporary synthetic files. Use a separate virtual environment with the pinned NumPy dependency. From the Desktop checkout on Windows, run the following once for a new environment and repeat the last command after code changes.

```powershell
py -m venv .ajerni-tools/valuation-tests
.ajerni-tools/valuation-tests/Scripts/python.exe -m pip install --only-binary=:all: -r backend/scripts/valuation/requirements.txt
.ajerni-tools/valuation-tests/Scripts/python.exe -B -m unittest discover -s backend/scripts/valuation
```

On Linux use `python3 -m venv .ajerni-tools/valuation-tests` and the interpreter under `bin/python`. Only installation needs package access. No model download, private observations or hosted connection is required.

From the repository root, run `node tool/verify.mjs`. It runs the backend, Flutter, and isolated PostgreSQL groups, prints a result for each, and exits with an error if any selected group fails. The output includes the starting Git revision and working tree status. Select one or more groups to run a smaller set.

| Command | Checks | Prerequisites |
| --- | --- | --- |
| `node tool/verify.mjs backend` | Lint, Jest unit tests, HTTP tests, Nest build, and read-only OpenAPI comparison | Node.js 24 and backend dependencies |
| `node tool/verify.mjs mobile` | Dart analysis with informational diagnostics allowed, Flutter tests | Flutter 3.41.9 and resolved packages |
| `node tool/verify.mjs database` | Fresh schema and migrations, permission assertions, and overlapping transactions | PostgreSQL 18 executables and PowerShell |
| `node tool/verify.mjs android` | Debug APK compilation with native plugins | Flutter 3.41.9, Android SDK, and Java 17 |
| `node tool/verify.mjs integration` | Connected NestJS, Auth, Storage, and Flutter smoke tests | Built backend, resolved Flutter packages, Docker and the running disposable stack |

## Prepare and run locally

Before the first run, put the pinned Flutter SDK and Node.js on your PATH. Install the lockfile dependencies with `npm ci --prefix backend` and `flutter pub get --enforce-lockfile`, or add `--install` to the verification command. Existing installs can run without refreshing dependencies. Android tools and the first dependency or container download may require internet access.

On Windows, supply the installed PostgreSQL tools directory and run from a regular PowerShell session:

```powershell
$env:AJERNI_POSTGRES_BIN = 'C:/Program Files/PostgreSQL/18/bin'
node tool/verify.mjs
```

The database checks create a temporary loopback-only cluster on an OS-selected port and remove it after shutdown. To specify a known free port, run `supabase/tests/Test-LocalMigrations.ps1 -PostgresBin $env:AJERNI_POSTGRES_BIN -Port 55495` directly. On Linux, install PowerShell (`pwsh`) and point the variable at the folder containing `initdb`, `pg_ctl`, and `psql`. The GitHub workflow uses its own disposable PostgreSQL service container and the same fixture runner.

The mobile verification command disables desktop plugin generation for its Flutter subprocesses. This avoids rewriting desktop registrants and skips Windows desktop plugin symlinks while still generating Android and iOS plugin registrations. The Android group runs `flutter pub get --offline --enforce-lockfile` against the existing cache before compiling, or uses the refresh performed by `--install`. Dart's standalone package refresh cannot generate the native Android registrant.

For a manual Android build or run on Windows, put the pinned Flutter SDK's `bin` on PATH and set `$env:FLUTTER_WINDOWS = 'false'` in that PowerShell session. Then run `flutter pub get --offline --enforce-lockfile` to generate the Android plugin registry before using `--no-pub`.

## Connected smoke test

Start the disposable stack using the [local backend runbook](local-backend.md). Run the integration group, then stop the stack when you finish. The integration group uses the current disposable stack so it can also support a manual rehearsal. The mobile group by itself skips tests gated on the connected services. Report this separately from a connected pass.

```powershell
npm run build --prefix backend
node backend/scripts/local.mjs start
node tool/verify.mjs integration
node backend/scripts/local.mjs stop
```

## GitHub evidence

The [GitHub workflow](../../.github/workflows/checks.yml) calls the same group commands. Running them on your machine consumes zero GitHub-hosted minutes. Record the tested SHA, command results, and any skipped checks in the PR. GitHub receives a required check result only when an authorized integration reports it. Keep the existing branch checks for merges.

GitHub's [billing documentation](https://docs.github.com/en/actions/concepts/billing-and-usage) lists self-hosted runner usage as free. If the team later wants automated GitHub check results without hosted compute, provision an isolated runner for trusted code and review its [security requirements](https://docs.github.com/en/actions/reference/security/secure-use#hardening-for-self-hosted-runners) before registering it. A normal development checkout with saved credentials is unsuitable as a shared CI runner. Deployment and release promotion remain separate steps.

On GitHub Actions, a Docker host-port collision on 54321, 54322 or 54324 during Supabase startup triggers one retry after 65 seconds. The first error stays visible. A second failure stops the job. Developer machines fail immediately so the user can check which project owns the port. Migrations and test failures are never retried by this startup handler.

### Private photo recovery in the disposable stack

Run `node tool/verify.mjs integration` with the disposable stack running. The test uploads synthetic inspection and maintenance photos, checks that unauthorized accounts cannot fetch the delivered content and checks that the finalized inspection upload leaves quarantine. For each processed WebP it uses PostgreSQL binary COPY to read just the new row into memory and restore it to a temporary table on a second connection. Both SHA-256 digests must match the corresponding authorized HTTP downloads. The transactions roll back. The test writes no backup files and never restores raw uploads.

This checks the two media rows, their local validation constraints and the bytes delivered by the original API. It does not reproduce foreign keys, policies or a full backup. A staged recovery still needs an approved retention window, an isolated restore target, participant and outsider checks against the restored system, and measured recovery time and data loss.

## Repeat the database recovery exercise

On Windows with the local PostgreSQL tools, run this from the repository root.

```powershell
. ./tool/desktop.ps1
powershell.exe -NoProfile -File supabase/tests/Test-LocalMigrations.ps1 -PostgresBin $env:AJERNI_POSTGRES_BIN -VerifyRestore
```

The switch applies only to the temporary local cluster created by this script. After replay and race tests it adds two synthetic profiles, archives the fixture database, restores to a second empty database and verifies that only the owner sees the private marker. Seven suites then retest inspection evidence, appeals, tenancy transitions, renewals, alerts, staff reassignment, tenant separation and listing signals. The existing cleanup removes the temporary archive and cluster after shutdown.

Both databases share cluster roles. Storage in this exercise is metadata only. Test private photo byte recovery separately with `node tool/verify.mjs integration`. Neither exercise demonstrates recovery of hosted Auth, independent role recreation, object-store backups or production schedules.
