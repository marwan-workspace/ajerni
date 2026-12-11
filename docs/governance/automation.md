# Governance automation

| Candidate | Decision | Rollout and evidence |
| --- | --- | --- |
| Existing CI and tests | Keep and use the existing suites. | `.github/workflows/checks.yml` runs backend, PostgreSQL policies, Flutter and local-backend verification. Use the correct exact target SHA. Run the local scripts when hosted runs are unavailable and attach results to the PR. |
| Conventional Commits and Commitlint | Check new PR titles and branch/issue alignment. | The metadata workflow covers future PRs into `dev` and `main`. Full-history lint would evaluate older commits under rules that did not yet apply. Revisit Commitlint if new commits require individual gates. |
| Release Please and changelog | Start with GitHub-generated notes and a reviewed changelog. | The manually triggered workflow drafts a release only from an existing eligible tag. Evaluate Release Please once actual published release cadence supports version automation. [Policy](../releases/README.md) |
| Dependabot | Evaluate read-only alerts and propose weekly grouped backend npm and Actions updates. | Verify private-repository availability and nominate an owner. Enable update PRs after the team approves scope and hosted checks are available. Keep Flutter dependency updates under mobile review until registry support is verified. |
| Secret and vulnerability checks | Verify organization eligibility, coordinate alert ownership and keep least privilege. | Keep secrets out of Git. Review GitHub secret scanning, dependency review and code scanning availability for this private repository. Review lockfile findings through approved tooling. Record findings and mitigations privately. |
| Database verification | Keep automatic replay and permission tests. | Every schema change includes ordered replay, restricted role checks, representative concurrency or retry evidence, and staging verification and recovery steps when needed. |
| CODEOWNERS | Add review routing for the three confirmed collaborators. | Review cross-module changes with affected owners, and request an independent reviewer. CODEOWNERS is separate from enforced approval settings. |
| Projects synchronization | Prepare seed and fields; activate after Projects access. | Connect the existing issues to the organization Project, verify views and statuses, then consider issue/PR-linked automations. [Project rollout](project.md) |

## Proposed branch rules

Apply separate rules to `main` and `dev` once available and approved. Require a PR and one independent approval, dismiss stale approvals on changed scope, require conversation resolution and green applicable CI, and block branch deletion and force pushes. Use the four existing PR jobs and PR metadata once they run successfully against the intended target. Require explicit release review before promoting from `dev` into `main`. Keep existing tags immutable. [GitHub rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets)

The rulesets and protection APIs returned HTTP 403 for this private repository on the current plan. GitHub Actions also reported a billing restriction on the latest audited runs. Resolve those settings with an authorized organization maintainer. Monitor [issue #74](https://github.com/marwan-workspace/ajerni/issues/74) for rollout evidence.
