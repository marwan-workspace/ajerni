# Ajerni project status

Checked 12 December 2026. [PR #84](https://github.com/marwan-workspace/ajerni/pull/84) merged into `dev` at [99b7fe4](https://github.com/marwan-workspace/ajerni/commit/99b7fe4401b0eff6c3b5262c8010a028afdf6955). The [post-merge checks](https://github.com/marwan-workspace/ajerni/actions/runs/48976053679) passed. Default branch `main` remains at `92d1f5f`. [Reliability review](docs/engineering/reliability-review.md) tracks follow-up work on `fix/79-prototype-reliability`.

| Scope | Current state | Next gate |
| --- | --- | --- |
| Accounts, discovery and communications | Connected accounts, browsing, opt-in pins, shortlist, comparison, saved searches and alerts, offers, messaging and viewings are on `dev`. | Hosted recovery and Arabic/English device acceptance. |
| Agreements and tenancy | Exact-version drafts, versions and reviews, inspections, maintenance, expiry reminders, renewal proposals and listing reserved-to-rented transition are on `dev`. | Pilot journey, agreement scope approval and staging rehearsal. |
| Signing, documents and money | Local signing, protected PDF/QR and simulated rent/deposit ledger are available as demos. | Approved signers, templates, records retention and payment integration decisions for live use. |
| Trust and moderation | Reporting, appeals, simulated identity and ownership, private Property History and staff review are on `dev`. | Independent reviewer and participant access evidence. |
| AI | Bilingual filter extraction, a staff-reviewed exact-photo rule and a fictional source lookup are on `dev`. | Representative labels and approved sources for real-world evaluation. |
| Deployment and acceptance | Hosted checks passed on the merged integration commit. | Independent review of follow-up changes, authorized staging, recovery, device acceptance and separate release review. |

Use the [requirements matrix](docs/requirements/traceability.md) and [feature evidence](docs/engineering/feature-status-matrix.md) together.

The G5/G6 features most recently verified were [lease reminders #69](https://github.com/marwan-workspace/ajerni/pull/69), [renewal proposals #70](https://github.com/marwan-workspace/ajerni/pull/70), [listing transition #71](https://github.com/marwan-workspace/ajerni/pull/71) and [search evaluation #72](https://github.com/marwan-workspace/ajerni/pull/72). The last observed feature checkpoint is `history/v0.79.0`. The repository has zero published GitHub Releases at baseline. [Release inventory](docs/releases/history.md)
