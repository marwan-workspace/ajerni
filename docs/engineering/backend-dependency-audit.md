# Backend dependency audit

7 December 2026 · Asia/Amman

The production-only npm audit reported one low-severity finding in `minimatch` 11.0.9, inherited through `@fastify/static` and `glob`. The lockfile now uses patched version 11.0.10. The development Nest CLI pins the previous version, so a scoped override keeps its install consistent with the patch. [Reviewed advisory](https://github.com/advisories/GHSA-3924-r96c-gp9w)

The full audit also found Windows-related advisories in the test runner’s `cross-spawn` dependency and high findings in dependencies of an unused NestJS deployment CLI. The 7.x `cross-spawn` path now resolves to 7.1.2. The deployment CLI was removed from the workspace dependencies and the scaffold deployment example was replaced with the project’s local runbook.

After the update, `npm audit --omit=dev` reported zero findings. The full audit reported 18 moderate findings, all through test and coverage tooling. These entries trace back to the older `glob` and `minimatch` lines used by Jest and its coverage dependencies. Their published major lines lack compatible fixes for all reported advisories, so migration of the test tooling needs its own regression pass.

A clean install, NestJS lint, 18 unit tests, 27 Fastify tests, and deterministic OpenAPI export passed. GitHub runs the production-shaped disposable stack and mobile regression after the lockfile change.

A separate fixture installed only production packages and started the compiled Fastify app using synthetic configuration. Health returned 200, and an anonymous saved-search request returned 401. The installed production chain resolved `minimatch` 11.0.10.
