# GP1 completion checklist

Checkpoint 24 December 2026. Update this file when an item changes state. Evidence is in the [acceptance record](gp1-final-engineering-acceptance.md).

## Execution checklist

| # | Work | Owner | Depends on | Accepted when | State |
| --- | --- | --- | --- | --- | --- |
| 1 | Confirm the repository baseline | Marwan | None | Every worktree and open pull request is accounted for | Done |
| 2 | Copilot and search corrections (#143) | Marwan | 1 | AI review session, hosted checks, merge | Done |
| 3 | Emulator rehearsal | Marwan | 2 | Each journey recorded with its result and gaps | Done |
| 4 | Rehearsal corrections (#144) | Marwan | 3 | AI review session, hosted checks, merge | Done |
| 5 | Final Android build | Marwan | 4 | Source commit and SHA-256 recorded | Done |
| 6 | Connected checks on the final commit | Marwan | 4 | Integration, search, Copilot scope and database groups pass | Done |
| 7 | Report and presentation | All | 3, 6 | Revised copies rendered and inspected, team approval | Prepared, team approval open |
| 8 | Acceptance record and handoff | Marwan | 5, 6 | AI review session, hosted checks, merge | Done when this file is on `dev` |

The documents in item 7 are stored outside Git.

## Feature completion

**Emulator** means the journey was observed on 24 December 2026. **Tests** means automated evidence only. An open item does not block the GP1 emulator demonstration.

| ID | Feature | Acceptance for GP1 | Evidence | Open beyond GP1 |
| --- | --- | --- | --- | --- |
| FR-01 | Accounts and roles | Register, confirm, recover, sign in and restore a session | Emulator, tests | Hosted delivery |
| FR-02 | Identity review (simulated) | Assigned staff decide a synthetic case | Tests, earlier Pixel rehearsal | Real provider |
| FR-03 | Ownership review (simulated) | Assigned staff decide a synthetic case | Emulator, tests | Real provider |
| FR-04 | Reports and appeals | One reviewer decides, another decides the appeal | Emulator for the report, tests for the appeal | Escalation review |
| FR-05 | Listing management | Draft, edit, publish and archive | Emulator for draft and publish, tests | Hosted checks |
| FR-06 | Listing photos | Private upload, processed public gallery | Emulator, tests | Staged cleanup |
| FR-07 | Search, filters and map | Correct results, approximate pins only | Emulator, tests | Realistic load |
| FR-08 | Favorites, collections, comparison and alerts | Private to the account | Emulator for favorites and collections, tests | Push decision |
| FR-09 | Messages and viewings | One delivery after a retry, participants only | Emulator, tests | Hosted reconnection |
| FR-10 / AI-05 | Natural-language search | Editable filters, unclear budgets go to review | Emulator in English, tests in both languages | Independent relevance judgments |
| FR-11 / AI-04 | Property valuation | Sale range, separate rent references, insufficient data stated | Emulator, evaluation | Permitted apartment-level rents |
| FR-13 | Offers and counteroffers | Acceptance selects one exact revision | Emulator, tests | None recorded |
| FR-14 | Agreement from an offer | Terms match the accepted revision | Emulator, tests | Legal review of the template |
| FR-17 | My Contracts | Both participants open the same agreement | Emulator, tests | None recorded |
| FR-18 | Consent and signing (simulated) | Separate code for each participant, exact version | Emulator, tests | Legally recognized signing |
| FR-19 | PDF and QR check | Original matches, altered copy does not | Emulator for the file check, tests | Camera scan on a phone |
| FR-20 | Rental lifecycle and renewal | Activation and a separate renewal version | Emulator for activation and proposal, tests | Eligible-date transition |
| FR-21 | Inspections | Submitted by one party, acknowledged by the other | Emulator, tests | Retention approval |
| FR-23 | Rent and deposit ledger (simulated) | Exact JOD records, no money moves | Emulator, tests | Payment provider |
| FR-24 | Maintenance | Request with a private photo, visible to participants | Emulator for the request, tests | Retention approval |
| FR-25 | Property History | Acknowledged records in the same tenancy only | Emulator, tests | Sharing across tenancies is excluded |
| FR-26 | Notifications | Private in-app alerts | Emulator, tests | Live push and staging schedule |
| FR-27 | Staff moderation | Assigned staff only, decisions recorded | Emulator, tests | Escalation review |
| FR-28 | Arabic, English, JOD and accessibility | Right-to-left layout, 200% text, three-decimal amounts | Emulator on the screens opened, tests | Screen reader check, translated neighborhood names |
| FR-29 | Security and privacy | Unrelated accounts learn nothing | Emulator, permission matrix, policy tests | Hosted controls and threat review |
| AI-01 | False Listings Detection | Staff signal, no automatic action | Emulator, synthetic evaluation | Independent labels and privacy review |
| AI-02 | Jordanian Legal Copilot | Cited answer or refusal | Emulator, scope check | Qualified legal review |

FR-12, FR-15, FR-16, FR-22, AI-03 and AI-06 were removed from the approved scope.

## External requirements

| Requirement | Needed from | Issue |
| --- | --- | --- |
| Review of Copilot sources, dates and translations | Qualified Jordanian reviewer | #81 |
| Independent bilingual questions and refusal cases | People who did not build the feature | #81 |
| Independent labels and privacy review for photo matching | People who did not build the feature | #82 |
| At least 150 permitted apartment groups over three dates, plus a later holdout | Data provider | #82 |
| Hosted accounts, recovery, schedules and restore checks | Approved staging environment | #137 |
| Independent bilingual search relevance judgments | People who did not build the feature | #137 |

Keep #81, #82 and #137 open until these are met.
