# Ajerni project status

Checked 12 December 2026. [Draft #84](https://github.com/marwan-workspace/ajerni/pull/84) contains additional work described in the [execution record](docs/engineering/execution-state.md). Integration branch `dev` is at `326ddfbdf714d9666770e1081008944c5b33f124`. The default branch `main` is at `92d1f5fed5edfaf406367cd4106c067a7d4efeda`. Governance work is tracked in [issue #74](https://github.com/marwan-workspace/ajerni/issues/74).

| Scope | Current state | Next gate |
| --- | --- | --- |
| Accounts, discovery and communications | Connected accounts, browsing, opt-in pins, shortlist, comparison, saved searches and alerts, offers, messaging and viewings are on `dev`. | Hosted recovery and Arabic/English device acceptance. |
| Agreements and tenancy | Exact-version drafts, versions and reviews, inspections, maintenance, expiry reminders, renewal proposals and listing reserved-to-rented transition are on `dev`. | Pilot journey, agreement scope approval and staging rehearsal. |
| Signing, documents and money | Local signing, protected PDF/QR and simulated rent/deposit ledger are available as demos. | Approved signers, templates, records retention and payment integration decisions for live use. |
| Trust and moderation | Reports, appeals and staff audit are on `dev`. The simulated identity review is in draft [PR #73](https://github.com/marwan-workspace/ajerni/pull/73). | Review and hosted checks for the draft. Draft #84 also includes simulated ownership and participant-only history. |
| AI | Deterministic Arabic/English search and extraction/relevance evaluation are on `dev`. | Review exact-photo flags and the fictional Legal Copilot demo in #84. Real sources remain pending. |
| Deployment and acceptance | Local suites passed on the audited base. Hosted runs for draft #84 resumed after the visibility change. Check the latest commit separately. | Hosted CI, authorized staging, backup and media recovery, and physical device acceptance. |

Use the [requirements matrix](docs/requirements/traceability.md) and [feature evidence](docs/engineering/feature-status-matrix.md) together.

The G5/G6 features most recently verified were [lease reminders #69](https://github.com/marwan-workspace/ajerni/pull/69), [renewal proposals #70](https://github.com/marwan-workspace/ajerni/pull/70), [listing transition #71](https://github.com/marwan-workspace/ajerni/pull/71) and [search evaluation #72](https://github.com/marwan-workspace/ajerni/pull/72). The last observed feature checkpoint is `history/v0.79.0`. The repository has zero published GitHub Releases at baseline. [Release inventory](docs/releases/history.md)
