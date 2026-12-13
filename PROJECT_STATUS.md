# Ajerni project status

Development checkpoint · 13 December 2026 · [#93](https://github.com/marwan-workspace/ajerni/pull/93) at [1e9dd7b](https://github.com/marwan-workspace/ajerni/commit/1e9dd7bc2a7e983c3027cc7336f5a7e3abf2b739). See the [GP1 acceptance record](docs/engineering/gp1-acceptance-2026-12-13.md) for reproducible evidence, remaining gates and owners. The default branch remains a separate release decision.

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
