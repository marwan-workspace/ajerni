# Ajerni repository audit

Audited on 9 December 2026 against [dev `326ddfb`](https://github.com/marwan-workspace/ajerni/commit/326ddfbdf714d9666770e1081008944c5b33f124) and [main `92d1f5f`](https://github.com/marwan-workspace/ajerni/commit/92d1f5fed5edfaf406367cd4106c067a7d4efeda). These counts capture the baseline before the governance change.

| Area | Observed baseline |
| --- | --- |
| Refs and changes | 76 remote branches and 34 local branches, 78 distinct branch names, 173 commits reachable from audited refs. GitHub reported 73 PRs, of which 50 merged, 22 closed and one remained open as a draft. [Branch inventory](branches.md) · [PR inventory](pull-requests.md) · [Commit inventory](commit-inventory.csv) |
| Versions | 79 annotated feature-history tags and one annotated audit tag. Zero bare release tags and zero GitHub Releases. [Tag inventory](../releases/history.md) |
| Application boundary | Flutter has connected routes and prototype/mock paths. The NestJS app registers 15 feature or infrastructure modules and exposes 90 paths in the generated OpenAPI artifact. PostgreSQL uses its base schema and migrations 001–046 at the baseline. [Architecture](../architecture/README.md) · [API](../api/README.md) · [Data flow](../database/README.md) |
| Integration | The one open feature draft adds simulated identity review, including migration 047. Two historical outliers merit review. One branch has equivalent contents to `main`. The other contains a superseded CI trigger change. [Draft #73](https://github.com/marwan-workspace/ajerni/pull/73) · [Consolidation plan](consolidation.md) |
| Ownership | GitHub actors, Git authors and workstream ownership remain separate evidence. [Attribution findings](consolidation.md#attribution) |

## Verification

| Environment | Evidence and result |
| --- | --- |
| Local backend | Build and lint passed, then 22 unit tests and 37 HTTP tests passed using Node 26. CI is configured for Node 24. A fresh OpenAPI export matched the checked-in contract. |
| Local PostgreSQL | Fresh PostgreSQL 18 replayed the base schema and 46 ordered migrations. Role fixtures and race checks passed across offers, viewing conflicts, reminders, saved-search opt-out, deposit proposals and listing photos. |
| Local Flutter | Static analysis passed. Flutter reported 87 tests passed and 11 skipped. Skipped integration cases depend on the disposable-stack endpoints. |
| Hosted CI | The [#71 feature run](https://github.com/marwan-workspace/ajerni/actions/runs/48194030091) and [#72 feature run](https://github.com/marwan-workspace/ajerni/actions/runs/48194045449) passed. The latest integrated runs [48195571611](https://github.com/marwan-workspace/ajerni/actions/runs/48195571611) and [48195917352](https://github.com/marwan-workspace/ajerni/actions/runs/48195917352) and [#73 run](https://github.com/marwan-workspace/ajerni/actions/runs/48195615821) were blocked by billing before test steps. |
| Device, staging and contingency | Physical Android and iOS acceptance, a hosted staging rehearsal and external private-media restoration remain open. Existing feature CI contains disposable backend evidence scoped to the commits it tested. [Verification guide](../testing/README.md) |

## Risks and next action

| Priority | Finding | Owner and response |
| --- | --- | --- |
| P0 | Hosted checks cannot start on the exact integrated commit. Private repository ruleset and branch-protection API checks return HTTP 403 with a plan eligibility message. | Marwan confirms billing and plan eligibility, reruns hosted checks and enables reviewed rules for `dev` and `main` when available. Continue manual independent review in the meantime. [Enforcement design](automation.md) |
| P0 | Simulation signatures, payments and civic identity handling could be mistaken for production readiness. Archived prototypes and mocks may show flows without a connected service. | Marwan and Awni preserve explicit demo/connected routing. Bushra verifies labeling, participant boundaries, staging and device evidence before pilot. |
| P0 | Private listing and participant evidence require recoverable object storage and database permissions. The repository has local RLS and authorization tests. External restores and retention approvals remain open. | Marwan rehearses DB and private-object restoration in an approved environment. Bushra verifies data minimization, access and retention. [Security checks](../security/README.md) |
| P1 | Unreviewed historical PR refs and inconsistent author/actor metadata can confuse consolidation. | Marwan records team approval for each candidate action. Preserve the history and confirm any repeated contributor metadata with the team. [Proposal](consolidation.md) |
| P1 | Legacy handoff, tracked starter ZIP, mirrored tool skills and previous notes can be mistaken for the current architecture. | Awni and Marwan use the [docs index](../README.md) as the entry point. Inventory the old materials before considering changes. Preserve `Ajerni_Handoff.md`, `lib/ajerni_start/Ajerni_Start.zip` and the historical source material. |
| P1 | Projects access is missing from the active CLI credential. | Marwan enables authorized Projects access and uses the seed and confirmed issues. Requirements can be tracked immediately in the [matrix](../requirements/traceability.md) and [issues #74–82](https://github.com/marwan-workspace/ajerni/issues). |
| P2 | Automated dependency alerts, secret alerts, release tooling and issue synchronization need ownership and platform availability. | Marwan and Bushra review the proposed [automation rollout](automation.md) before enabling organization-level changes. |

The [roadmap](../../ROADMAP.md) tracks dependencies and pilot evidence. The [project design](project.md) records the five views, fields and issue-level tracking.

## GitHub availability on 10 December 2026

Both draft PRs have hosted jobs that GitHub prevented from starting because of the account billing or spending restriction. Project listing failed because the active CLI credential lacks `read:project`. The private repository rulesets endpoint returned HTTP 403 for plan eligibility. The team can use the issue backlog, draft links and local validation while those controls are pending.

[Identity checks](https://github.com/marwan-workspace/ajerni/actions/runs/48195615821) · [Governance checks](https://github.com/marwan-workspace/ajerni/actions/runs/48298284258) · [PR metadata check](https://github.com/marwan-workspace/ajerni/actions/runs/48298284524) · [Project setup](project.md)
