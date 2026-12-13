# Governance automation

| Candidate | Decision | Rollout and evidence |
| --- | --- | --- |
| Existing CI and tests | Keep and use the existing suites. | `.github/workflows/checks.yml` runs backend, PostgreSQL policies, Flutter and local-backend verification. Use the correct exact target SHA. Run the local scripts when hosted runs are unavailable and attach results to the PR. |
| Conventional Commits and Commitlint | Check new PR titles and branch/issue alignment. | The metadata workflow covers future PRs into `dev` and `main`. Full-history lint would evaluate older commits under rules that did not yet apply. Revisit Commitlint if new commits require individual gates. |
| Release Please and changelog | Start with GitHub-generated notes and a reviewed changelog. | The manually triggered workflow drafts a release only from an existing eligible tag. Evaluate Release Please once actual published release cadence supports version automation. [Policy](../releases/README.md) |
| Dependabot | Alerts enabled and verified on 12 December. | Marwan checks the default branch after reviewed releases. Grouped update PRs need a separate decision. |
| Secret and vulnerability checks | Secret scanning and push protection enabled. | Check open findings privately. Require approval for workflow runs from all external contributors. Keep permissions read-only for pull requests. |
| Database verification | Keep automatic replay and permission tests. | Every schema change includes ordered replay, restricted role checks, representative concurrency or retry evidence, and staging verification and recovery steps when needed. |
| CODEOWNERS | Keep review routing for the three collaborators. | Review requests can still appear on either branch. Both branches allow the author to merge once the checks pass and all threads are resolved. |
| Projects synchronization | Prepare seed and fields; activate after Projects access. | Connect the existing issues to the organization Project, verify views and statuses, then consider issue/PR-linked automations. [Project rollout](project.md) |

## Branch enforcement verified on 13 December 2026

Both branches require an up-to-date PR and resolved conversations. The controls cover administrators. Force pushes and branch deletion are disabled.

| Target | Approvals | Merge procedure |
| --- | ---: | --- |
| `dev` | 0 | The author can merge after all five checks pass. The latest push needs no separate sign-off. |
| `main` | 0 | Open a separate promotion PR from `dev`. Verify the latest head, resolve conversations and wait for the same five checks. |

When several PRs target `dev`, update each branch after the preceding merge. Verify the new head and let CI finish again. For dependent PRs, merge the parent first and then retarget the child to `dev`. The solo workflow leaves staging, data rights and release decisions separate.

Required GitHub Actions jobs are **backend**, **postgres-policies**, **mobile**, **local-backend** and **metadata**. The tag-only job is separate. Auto-merge can wait for review and checks. The temporary metadata exception for the merged identity PR has been retired. Release promotion requires a separate PR from the same repository's **dev** branch to **main**.

The earlier private-plan API restriction and Actions billing block occurred before the temporary public visibility change. See the [visibility runbook](../security/repository-visibility.md) and the [post-merge run](https://github.com/marwan-workspace/ajerni/actions/runs/48976053679). Before returning to private, verify plan support for each protection, recheck the five jobs and compare alert availability. No spending or billing changes were made.
