# Ajerni branches and release tags

`dev` is the integration branch. `main` remains the default release branch. Start a short feature branch from current `dev`, open the PR against `dev`, and verify the result on `dev` after integration. Marwan owns backend/database and coordinates crossings. Awni reviews API and mobile integration changes. Bushra checks evidence, docs and affected mobile behavior.

| Branch | Purpose |
| --- | --- |
| `feat/g1-secure-listings` | Marwan's backend and SQL integration PR into `main`. |
| `feat/g1-flutter-integration` | Awni's follow-up branch for Flutter repositories and session integration, based on the G1 API commit. |
| `test/g1-supabase-sandbox` | Marwan and Bushra's follow-up branch for reproducible sandbox acceptance and evidence, based on the G1 migrations. |

The verified PR #1-#21 stack is already in the `dev` history. The original draft PRs preserve individual review context. Continue new work from `dev` and bring it to `main` through a reviewed release PR when the gate is accepted. Keep credentials and Supabase account records outside Git.

## Merge checklist

1. Fetch origin before branching or opening a PR. Review remote refs with `git ls-remote --heads --tags origin`.
2. Open a draft PR against `dev` or an immediate dependency. Retarget to `dev` after its parent lands. Include OpenAPI changes, SQL order and verification evidence.
3. Require one reviewer outside the author before release. Verify **backend**, **postgres-policies** and **local-backend** on the integration commit and validate affected client code separately. Keep real credentials and private source documents out of repository history and CI.
4. Integrate verified increments into `dev`. Reserve `main` for the reviewed release PR from `dev` and create release tags only after acceptance.
5. Once the repository plan permits branch rules, require PR review and both checks on `main`, block force pushes/deletion, and protect release tags. Until then the reviewer and release owner enforce this manually. CI reports a violation after a push without preventing the push.

## Tags

- `audit/baseline-2026-12-07` is an annotated reference to the inspected pre-hardening backend commit. It does not mark a verified release.
- `g1-backend-verified` is the first proposed team tag. Apply it only to an approved commit on `main` after API checks, migration replay and isolated Supabase integration. Use annotated tags to record verification scope. Apply later gate tags on their own accepted merges.
- Use `v0.1.0` for the first versioned client/backend release after the full G1 acceptance, including seeded two-role checks on mobile. The version is a proposed convention. Never move a published release tag. If a tag is incorrect, document the issue and publish a new version.
- Keep `v*` and `g*-verified` tags annotated and on the history of `main`. The tag job verifies that condition and the ordinary test jobs rerun. Push tags individually to keep historical and local-only markers private.

### Workstream trace tags

Use annotated `work/<feature>-marwan`, `work/<feature>-awni` or `work/<feature>-bushra` tags for verified increments. The suffix identifies the team workstream. Git records the actual author separately. Point a tag at the exact verified commit, record the PR and checks in the annotation, and publish only the intended tag ref. A work tag can point to a draft PR and has no deployment or release effect.

### Technology guide handoff

Bushra's documentation workstream includes the shared `Ajerni - Technology and Learning Guide.pdf` in `ajerni documents`. The guide covers the installed API/mobile stack, local environment, storage and database security, planned document/AI technologies, and official learning exercises. This trace records the artifact checked during delivery.

SHA-256 `49ab5c0c9754b1ca68bf19899ea5a1837f30adf97ee56f016762ff4e69dba929`.

Wait for checks and teammate review before any merge or verified release tag.
