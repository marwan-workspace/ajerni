# Consolidation and attribution

## Branch and PR decisions

- Retain `dev` as the integration target and `main` as the existing release target and default branch. The [branch inventory](branches.md) and [PR inventory](pull-requests.md) capture every audited reference and its recommended disposition.
- PRs #1–#21 preserve the initial dependency stack. Most closed head tips are reachable through the integration history. The extra commit on `origin/feat/g1-secure-listings` is `2273f29`. It widens historical feature-branch push checks that the current CI already runs. A new code merge would duplicate that behavior.
- `origin/codex/release-review-marwan` has the same tree as `main` at `92d1f5f`. Treat it as a historical release snapshot. The two G1 integration/sandbox refs at `ec30bec` share one commit. The local `de` and `feat/backend-foundation` names share `b155ebf`.
- Draft [PR #73](https://github.com/marwan-workspace/ajerni/pull/73) is the only pre-existing active feature PR. Its unique change includes migration 047 and local-only identity UI, API and fixtures. Hosted Actions availability and independent review gate integration.

## Recommended integration order

1. Review this governance branch against `dev`, then apply the new policies after team acceptance. The application work in #73 can be reviewed in parallel.
2. Restore Actions availability and rerun the two billing-blocked post-merge checks for #71 and #72 and the hosted checks for #73. Resolve actual failures before merging #73. The governance PR and #73 both touch documentation and verification surfaces. Refresh the later PR from current `dev` and resolve any overlap while preserving an auditable ancestry.
3. Accept a staging and physical-device pilot with the target versions and authorized migrations recorded. Promote through a release PR from `dev` to `main` once release evidence is accepted.
4. Review the archival candidates with the team. Any deletion, rename, author correction, merge or tag change needs explicit approval under the current brief.

## Attribution

The [commit inventory](commit-inventory.csv) records 173 reachable-by-ref commits as observed, including commits on historical branches. Its names come from Git metadata. The author column in [PR history](pull-requests.md) comes from GitHub. Team workstream responsibility is recorded separately in the [requirements matrix](../requirements/traceability.md).

The reported authentication problem makes the GitHub account on these PRs an attribution review candidate: [#10](https://github.com/marwan-workspace/ajerni/pull/10), [#11](https://github.com/marwan-workspace/ajerni/pull/11), [#12](https://github.com/marwan-workspace/ajerni/pull/12), [#13](https://github.com/marwan-workspace/ajerni/pull/13), [#14](https://github.com/marwan-workspace/ajerni/pull/14), [#15](https://github.com/marwan-workspace/ajerni/pull/15), [#16](https://github.com/marwan-workspace/ajerni/pull/16), [#17](https://github.com/marwan-workspace/ajerni/pull/17), [#18](https://github.com/marwan-workspace/ajerni/pull/18), [#19](https://github.com/marwan-workspace/ajerni/pull/19), [#20](https://github.com/marwan-workspace/ajerni/pull/20), [#21](https://github.com/marwan-workspace/ajerni/pull/21), [#22](https://github.com/marwan-workspace/ajerni/pull/22), [#23](https://github.com/marwan-workspace/ajerni/pull/23), [#24](https://github.com/marwan-workspace/ajerni/pull/24), [#25](https://github.com/marwan-workspace/ajerni/pull/25), [#26](https://github.com/marwan-workspace/ajerni/pull/26), [#27](https://github.com/marwan-workspace/ajerni/pull/27), [#28](https://github.com/marwan-workspace/ajerni/pull/28), [#29](https://github.com/marwan-workspace/ajerni/pull/29), [#30](https://github.com/marwan-workspace/ajerni/pull/30). The nine Git commits credited to `bushraalhabahbeh` are merge commits corresponding to #22–#30, with GitHub recorded as committer. The source commits in these PRs and teammate confirmation determine any implementation credit. Use the inventory to record confirmed credit in the project, keeping existing author, committer, and review evidence intact unless the team later approves a history change.

Preserve Awni's recorded initial Flutter application (`1924f92`) and README update (`889fe39`). Preserve independently verified Bushra contributions, including validation and graduation evidence. The coexistence of two Marwan display names and an email formatting variant can be documented with future identity settings. It does not require changing historic commits.
