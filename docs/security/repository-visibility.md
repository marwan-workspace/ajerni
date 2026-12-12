# Public and private repository checks

## Before a visibility change

1. Confirm the repository owner and current visibility. Inventory all public-facing branches, tags, PRs, issues, releases, Actions logs and artifacts. Include old revisions, archives, commit author information and reviewer comments. A clean checkout only describes one revision.
2. Scan committed history with a locally verified scanner. Keep reports redacted and outside version control. Check findings against their provenance. Avoid pasting sensitive material into PRs or logs. Follow [the reporting policy](../../SECURITY.md) for any live secret and arrange rotation before cleanup.
3. Record branch protections, rulesets, required checks, fork approvals, token permissions, Actions secrets and environment protections with a maintainer. Verify the same controls after switching. Check fork visibility, access and cache/storage allowances. Switching back cannot revoke copies already downloaded.

## Reviewing pull requests

- Use the existing standard Ubuntu runners and read-only checks. Keep checkout credential persistence off. Use synthetic disposable data for database, Auth and Storage tests. Never attach a developer desktop runner to untrusted submissions.
- Examine changes to workflows, test helpers, migrations, dependency manifests, build hooks and caches before approving an external run. A passing contributor-modified check still requires independent review. Keep untrusted code away from repository secrets and write tokens. Avoid privileged triggers for PR builds.
- Pass contributor text through quoted environment variables. Review release work separately. The manual release draft is main-only and uses a write token. Never run it to repair ordinary CI.
- Verify the check run annotations before attributing a failure to billing. A denied startup gives no test result. For a transient dependency failure record the error and rerun the failed job on the same SHA. Fix a reproducible source failure with a regression test. A skipped tag-only job on a branch is expected.

## Returning to private

Recheck Actions availability and required reviews before starting runs. Private compute draws on the repository owner's allowance. Keep [local verification](../engineering/local-ci.md) available when hosted checks cannot start. Local evidence cannot replace required GitHub checks. Preserve all branch and tag targets until the normal approval process allows changes.

GitHub references include [billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions), [visibility changes](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/setting-repository-visibility) and [workflow security](https://docs.github.com/en/actions/reference/security/secure-use).
