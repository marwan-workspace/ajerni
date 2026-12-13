# Contributing to Ajerni

## GitHub Flow

- Identify a tracking issue and the related `FR-`, `AI-`, or `REL-` IDs. Write measurable acceptance criteria and note migration, data, or device dependencies.
- Fetch `origin` and branch from current `dev`. Name branches `feat/<issue>-<slug>`, `fix/<issue>-<slug>`, `chore/<issue>-<slug>`, `docs/<issue>-<slug>`, or `test/<issue>-<slug>`. For a dependent PR, link the parent and retarget to `dev` after it lands.
- Use Conventional Commits for new commits and PR titles. Examples include `feat(leases): add expiry reminder` and `fix(auth): preserve retry state`. Put the tracking issue on a line such as `Tracking issue #74` in the PR description. Reserve automatic closing keywords for changes that satisfy the entire tracked issue.
- For `dev`, request feedback when useful. Marwan reviews backend, schema, authorization, and release changes. Awni reviews mobile and localization changes. Bushra reviews acceptance evidence, privacy and traceability. Ask the affected owners when a change crosses modules. Use a merge commit for a dependency stack so child branches retain ancestry. A release PR promotes reviewed `dev` to `main`.

Keep the branch up to date, resolve review threads and pass all five [required checks](docs/governance/automation.md). The author may merge a PR into `dev` without another approval. Promotion to `main` requires one independent approval after the latest push.

## Definition of done

- The PR links the issue, requirements, acceptance criteria, and prerequisites.
- The verifier records positive and negative cases, permission boundaries, retry behavior, and exact results appropriate to the change. The author records any accepted scope exclusions in the issue.
- Required PR checks pass. The author verifies the evidence and addresses review feedback. For a release, the independent reviewer also approves the latest revision. Record staging and device evidence when relevant. A blocked check keeps acceptance pending.
- Relevant docs, OpenAPI, or migration and rollback notes reflect the changed behavior. The issue and the requirements matrix state what was delivered and what remains.
- The review and Git history remain attributable. Release publication follows the [release policy](docs/releases/README.md).

## Enforcement

The repository includes a PR metadata check and a [CODEOWNERS file](.github/CODEOWNERS). Follow the [verification guide](docs/testing/README.md) and the [ruleset rollout plan](docs/governance/automation.md). Before changing visibility, confirm that GitHub can still enforce the rules for each branch.
