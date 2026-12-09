# Verification

Run from the repository root unless shown otherwise.

```powershell
npm --prefix backend ci
npm --prefix backend run build
npm --prefix backend run lint
npm --prefix backend test -- --runInBand
npm --prefix backend run test:e2e -- --runInBand
npm --prefix backend run openapi:export
flutter pub get --enforce-lockfile
flutter analyze --no-fatal-infos
flutter test --no-pub
git diff --exit-code -- docs/api/openapi.json
```

## PostgreSQL

On Windows with PostgreSQL 18 installed, provide the actual binary directory to `supabase/tests/Test-LocalMigrations.ps1 -PostgresBin '<postgres bin path>'`. The isolated database replays the schema and ordered migrations, verifies role fixtures and exercises state races. Use the [local stack runbook](../engineering/local-backend.md) for Supabase Auth, Storage and connected Flutter smoke checks.

## Hosted and device evidence

The [Actions workflow](../../.github/workflows/checks.yml) runs backend, PostgreSQL policy, Flutter/Android debug and disposable-stack jobs. For an integration gate, check the candidate PR and the merged commit when runnable. The release acceptance record includes the environment, app version, device and OS, sign-in actors, exercised flows, skipped checks and open failures. See the [audit](../governance/audit.md) for the current evidence.
