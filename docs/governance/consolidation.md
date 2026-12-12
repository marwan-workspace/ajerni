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

## 10 December ref refresh

The GitHub CLI confirmed `marwanshashtari`. The checkout and remote agreed on all 80 tag names, annotated objects, and peeled commit targets. GitHub reported 77 remote branches and 74 PRs, including 50 merged, 22 closed without merge, and two open drafts. The [branch guide](branches.md) captures the starting tips and source PRs. It treats the governance branch as active and keeps draft #73 on its existing branch.

- The only two inactive remote tips outside the ancestry of both long-lived branches are `codex/release-review-marwan` at [`9f567821a4`](https://github.com/marwan-workspace/ajerni/commit/9f567821a4e5cc459b6589a2c76ebf335aa7fcbe) and `feat/g1-secure-listings` at [`2273f29831`](https://github.com/marwan-workspace/ajerni/commit/2273f29831f4bc4e47f7efba3dbaca102a854051). The former matches the full tree of `main`. The latter has one CI trigger commit outside both branches. That behavior appears in the current checks workflow, so retain the ref as a review candidate.
- `feat/g1-flutter-integration` and `test/g1-supabase-sandbox` have the same exact tip, [`ec30bec8d4`](https://github.com/marwan-workspace/ajerni/commit/ec30bec8d45f87c76977dfe87fcc57d374dd6b3b). The local-only `de` and `feat/backend-foundation` share [`b155ebfb36`](https://github.com/marwan-workspace/ajerni/commit/b155ebfb3695b9b8bd2ca40d4c15e9974a5567c4). Both pairs are reachable from `dev`. Historical PR links and workflow patterns are listed in the [branch guide](branches.md).
- The initial merge records and GitHub actor names remain attribution evidence. Issue ownership identifies current responsibility and does not determine who contributed historical work.

## Tag review

All 79 feature tags point to commits reachable from `dev` or `main`. GitHub returned zero release objects and no official bare version tags. The audit ref `audit/baseline-2026-12-07` points to [`b155ebfb36`](https://github.com/marwan-workspace/ajerni/commit/b155ebfb3695b9b8bd2ca40d4c15e9974a5567c4) and preserves audit provenance. The comparison found no confirmed feature duplicates or incorrect published targets.

The 77 PR references named by the annotations were compared with live GitHub metadata. Thirty tags match the cited PR head, 25 match the merge commit, and 18 contain the cited head. The four G1 entries (`history/v0.3.0` through `history/v0.6.0`) point to the same early integration merge, [`5357ff28c2`](https://github.com/marwan-workspace/ajerni/commit/5357ff28c2d8ffc2a792efc40e1d66ac7773256f). That merge includes the parent of closed [PR #1](https://github.com/marwan-workspace/ajerni/pull/1)'s final tip. Its only excluded commit is the superseded CI trigger change [`2273f29`](https://github.com/marwan-workspace/ajerni/commit/2273f29831f4bc4e47f7efba3dbaca102a854051). The two original `main` baseline tags have commit evidence without an associated PR.

Eight commits carry multiple distinct feature annotations. The largest group records 22 features included in the early baseline integration merge. Its tag annotations point to individual features and earlier PRs. The shared commit provides the integrated checkpoint. Renumbering those tags would break historical links and would obscure earlier evidence.

| Shared exact target | Historical feature tags |
| --- | --- |
| [`5357ff28c2`](https://github.com/marwan-workspace/ajerni/commit/5357ff28c2d8ffc2a792efc40e1d66ac7773256f) | `history/v0.3.0` through `history/v0.24.0` (22 checkpoint names) |
| [`28ea6e5ddf`](https://github.com/marwan-workspace/ajerni/commit/28ea6e5ddf045a78cddfaee6a839d067f5a298b2) | `history/v0.26.0`, `history/v0.27.0` |
| [`d6a98cc65a`](https://github.com/marwan-workspace/ajerni/commit/d6a98cc65af443428e1cbd56928bd509264052ea) | `history/v0.33.0`, `history/v0.34.0` |
| [`194c025c49`](https://github.com/marwan-workspace/ajerni/commit/194c025c499712b4a453cdca6a6a1ea29d7ee064) | `history/v0.35.0`, `history/v0.36.0`, `history/v0.37.0` |
| [`b520c3cb08`](https://github.com/marwan-workspace/ajerni/commit/b520c3cb083e3cd842e2d6030626c9fb827fb30b) | `history/v0.38.0`, `history/v0.39.0` |
| [`ae7689a19a`](https://github.com/marwan-workspace/ajerni/commit/ae7689a19acdeddf606636005393b6fe0e473af1) | `history/v0.41.0`, `history/v0.42.0` |
| [`b6b748e4a7`](https://github.com/marwan-workspace/ajerni/commit/b6b748e4a767f0f1cd0d62a954206e55ff4811f3) | `history/v0.47.0`, `history/v0.48.0` |
| [`f03cfd95c4`](https://github.com/marwan-workspace/ajerni/commit/f03cfd95c4a50774371c69a01c7b26f482c73849) | `history/v0.55.0`, `history/v0.56.0` |

The proposed disposition is to retain these refs and use descriptive titles and exact targets in the [version catalog](../releases/history.md). Archive candidates in the branch guide still require approval. No replacement refs are proposed for either active draft.
