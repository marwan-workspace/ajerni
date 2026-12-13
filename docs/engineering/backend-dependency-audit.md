# Backend dependency audit

## 12 December 2026 · review branch

The full audit started with 18 moderate findings. The old glob and minimatch chains came through test and coverage tooling. Removed the unused direct wildcard dependency on @nestjs/mapped-types. Swagger retains its own dependency. Locked glob to 14.0.6 and scoped minimatch 11.0.10 to test-exclude alongside the existing Nest CLI override. The earlier cross-spawn patch remains.

A clean install on Node 24, npm dependency-tree validation, Jest coverage collection, lint, build, HTTP tests and the API contract comparison passed. The full npm audit reported zero findings on this lockfile. Two install scripts had npm approval warnings. The test pass used the existing installation policy. No global script approval was added.

The glob and minimatch overrides cross earlier tool versions' declared ranges. Recheck coverage collection and file matching after Jest or CLI upgrades. Remove overrides when compatible upstream versions resolve cleanly. The default branch uses an older lockfile. Recheck Dependabot after reviewed release promotion. Keep individual alerts private.

## 8 December 2026 · Asia/Amman

The production-only npm audit reported one low-severity finding in `minimatch` 11.0.9, inherited through `@fastify/static` and `glob`. The lockfile now uses patched version 11.0.10. The development Nest CLI pins the previous version, so a scoped override keeps its install consistent with the patch. [Reviewed advisory](https://github.com/advisories/GHSA-3924-r96c-gp9w)

The full audit also found Windows-related advisories in the test runner’s `cross-spawn` dependency and high findings in dependencies of an unused NestJS deployment CLI. The 7.x `cross-spawn` path now resolves to 7.1.2. The deployment CLI and the unused `npm run deploy` script were removed because the shortcut could prompt developers to reinstall the package. The backend README points to the project’s local runbook.

After the update, `npm audit --omit=dev` reported zero findings. The full audit reported 18 moderate findings, all through test and coverage tooling. These entries trace back to the older `glob` and `minimatch` lines used by Jest and its coverage dependencies. Their published major lines lack compatible fixes for all reported advisories, so migration of the test tooling needs its own regression pass.

A clean install, NestJS lint, 18 unit tests, 27 Fastify tests, and deterministic OpenAPI export passed for the original patch. The branch was updated from `dev` after the private listing photo upload increment landed. GitHub runs the full disposable stack and mobile regression against the combined code.

A separate fixture installed only production packages and started the compiled Fastify app using synthetic configuration. Health returned 200, and an anonymous saved-search request returned 401. The installed production chain resolved `minimatch` 11.0.10.
