# Ajerni project status

## GP1 final checkpoint · 24 December 2026

Product code is on `dev` at `c55c81a` after #143 and #144. Read the [acceptance record](docs/engineering/gp1-final-engineering-acceptance.md) for results, the Android build and recovery steps, and the [completion checklist](docs/engineering/gp1-completion-checklist.md) for the feature table and remaining work (#81, #82, #137). The Flutter, backend, integration, search and database checks passed locally, and the emulator rehearsal is complete. Legal review, independent evaluation, permitted rental data and hosted checks remain open. The table below is an earlier checkpoint.

[Backend review through migration 070](docs/engineering/backend-final-handoff.md) covers 139 API operations, optional device alerts and AI evaluation. Mobile integration and external acceptance remain separate.

## V3 engineering checkpoint · 17 December 2026

The [execution record](docs/engineering/v3-execution-state.md) separates branch work and integrated changes. The connected build adds retained customer tabs, bilingual authentication, guided owner drafts, public cover delivery, offline map controls, contract summaries and safer retries. The local database is at 059. The [API inventory](docs/api/endpoint-inventory.md) tracks 131 operations and 105 paths. A hosted release, hardware sign-off, independent legal review and licensed rental training data remain outstanding. Simulations are unchanged.

## Earlier delivery evidence

See the [V3 execution record](docs/engineering/v3-execution-state.md) for the 17 December baseline, active work and verification gates. Earlier checkpoints below are historical.

Development checkpoint · 13 December 2026 · [#93](https://github.com/marwan-workspace/ajerni/pull/93) at [1e9dd7b](https://github.com/marwan-workspace/ajerni/commit/1e9dd7bc2a7e983c3027cc7336f5a7e3abf2b739). See the [GP1 acceptance record](docs/engineering/gp1-acceptance-2026-12-13.md) for reproducible evidence, remaining gates and owners. [PR #96](https://github.com/marwan-workspace/ajerni/pull/96) brought the verified `dev` tree to `main` at [7bc1e26](https://github.com/marwan-workspace/ajerni/commit/7bc1e264d89e3dd5afd562a206d6b9fa7e8e361d) on 13 December 2026. The [post-merge build](https://github.com/marwan-workspace/ajerni/actions/runs/49092319123) passed. GitHub marked all 25 tracked Dependabot alerts fixed and showed zero open at verification. No release tag or deployment was created.

| Scope | Current state | Next gate |
| --- | --- | --- |
| Accounts, discovery and communications | Connected accounts, browsing, opt-in pins, shortlist, comparison, saved searches and alerts, offers, messaging and viewings are on `dev`. | Hosted recovery and Arabic/English device acceptance. |
| Agreements and tenancy | Exact-version drafts, versions and reviews, inspections, maintenance, expiry reminders, renewal proposals and listing reserved-to-rented transition are on `dev`. | Physical QR, eligible-date renewal and staging rehearsal. |
| Signing, documents and money | Local signing, protected PDF/QR and simulated rent/deposit ledger are available as demos. | Approved signers, templates, records retention and payment integration decisions for live use. |
| Trust and moderation | Reporting, appeals, simulated identity and ownership, private Property History and staff review are on `dev`. | Device acceptance and escalation review. |
| AI | Bilingual filter extraction, exact-photo staff signals, a constrained local Jordan rental source lookup and an Amman market pilot are on `dev`. | Independent labels, expert review and licensed property-level rental observations. |
| Deployment and acceptance | Hosted checks passed on the merged integration commit. | Authorized staging, recovery, device acceptance and separate release review. |

Use the [requirements matrix](docs/requirements/traceability.md) and [feature evidence](docs/engineering/feature-status-matrix.md) together.

Earlier G5/G6 checkpoints include [lease reminders #69](https://github.com/marwan-workspace/ajerni/pull/69), [renewal proposals #70](https://github.com/marwan-workspace/ajerni/pull/70), [listing transition #71](https://github.com/marwan-workspace/ajerni/pull/71) and [search evaluation #72](https://github.com/marwan-workspace/ajerni/pull/72). The last observed feature checkpoint is `history/v0.79.0`. The repository has zero published GitHub Releases at baseline. [Release inventory](docs/releases/history.md)
