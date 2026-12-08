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

- [The feature version catalog](feature-versions.md) maps numbered tags to feature names and PR evidence. Use an annotated `history/v0.N.0` tag for each verified feature, incrementing the minor number. Record the feature name, workstream, pull request and evidence in the annotation. Use the patch number for corrections within that feature version.
- Use an annotated bare `vMAJOR.MINOR.PATCH` only for an accepted release on `main`. The release tag selects the highest included feature minor. CI checks that bare version tags point to commits on the history of `main`. Push only the intended tag ref and verify the remote target.
- `audit/baseline-2026-12-07` preserves the inspected pre-hardening backend for the audit trail. Archived work tag names and original commits are retained in the team’s version index and local Git bundle. Record new workstream assignments in feature annotations and the catalog.

### Technology guide handoff

Bushra's documentation workstream includes the shared `Ajerni - Technology and Learning Guide.pdf` in `ajerni documents`. The guide covers the installed API/mobile stack, local environment, storage and database security, planned document/AI technologies, and official learning exercises. This trace records the artifact checked during delivery.

SHA-256 `49ab5c0c9754b1ca68bf19899ea5a1837f30adf97ee56f016762ff4e69dba929`.

Wait for integration checks before merging and for teammate review before promoting a release to `main`.
