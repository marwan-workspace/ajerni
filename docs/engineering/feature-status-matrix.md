# Feature status and evidence matrix

**Checkpoint:** `feat/gp1-valuation-fixtures` at `93a2e7c26bf1e5dff0167120421e0e587332bdbd`; `dev` remains `326ddfbdf714d9666770e1081008944c5b33f124`. “Local branch” means code has not yet integrated into dev. Prior verification is distinguished from resumed emulator checks.

| ID | Feature | Status at dev / current local branch | Open acceptance |
| --- | --- | --- | --- |
| FR-01 | Accounts and roles | Connected baseline; owner/renter sign-in passed in resumed emulator. | Recovery, hosted email, roles and physical device. |
| FR-02 | Simulated identity review | Integrated on local stack; synthetic submit/review tests passed previously. | Full target-device applicant/reviewer run. |
| FR-03 | Simulated ownership review | Local branch; assigned-review tests passed previously. | Full mobile applicant/reviewer run. |
| FR-04 | Reporting and appeals | Connected in prior dev history. | Final privacy/role acceptance. |
| FR-05 | Rental Listing Management | Draft/publish/archive/reservation/rented flows in prior history. | Device and moderation-transition acceptance. |
| FR-06 | Listing media | Quarantine, processed gallery and owner controls in prior history. | Physical picker and cleanup/restore. |
| FR-07 | Search, maps and filters | Connected baseline in prior history. | Device map and realistic-load checks. |
| FR-08 | Favorites and saved searches | Connected in prior history. | Device/release acceptance and push decision. |
| FR-09 | Messaging and viewings | Private connected flows, reminders and reports in prior history. | Attachment/contact disclosure and device acceptance. |
| FR-10 | Natural-language discovery | Deterministic extraction in prior dev history. | Representative held-out relevance/device evaluation. |
| FR-11 | Valuation | Not selected for GP1 product; local synthetic fixture only. | No product work without scope decision and authorized data. |
| FR-12 | AI negotiation | Removed. | None. |
| FR-13 | Offers/counteroffers | Connected rental revision/acceptance in prior history. | Clarify any sale scope independently; device acceptance. |
| FR-14 | Rental agreement from accepted offer | Connected versioning; resumed UI showed revision/version 2. | Production template/legal review separate. |
| FR-15 | Independent agreements | Removed. | None. |
| FR-16 | AI Contract Studio | Removed. | Use structured rental template. |
| FR-17 | My Contracts | Connected; both resumed participant sessions opened the same contract. | Physical-device flow and lifecycle links. |
| FR-18 | Consent/demo signing | Both current approvals/signatures displayed in both sessions. | Physical consent flow; production/legal status not established. |
| FR-19 | PDF and QR | Native Android save/digest matched. Existing verifier tests cover exact and changed bytes. New issuance supports an explicit private-LAN QR origin with matching-port validation and a bind restricted to that private IPv4 address. | Run host match/mismatch; issue a new synthetic document for LAN QR; verify on a physical phone. |
| FR-20 | Rental lifecycle | Reminders/renewal code in prior history. | Formal renewal review/sign/activation and staging schedule. |
| FR-21 | Manual inspections | Findings, photos/review/comparison in prior history. | Physical picker and retention acceptance. |
| FR-22 | YOLO damage detection | Removed. | None. |
| FR-23 | Rent/deposit ledger | Simulated connected flows in prior history. | Device receipt presentation; real funds excluded. |
| FR-24 | Maintenance | Connected participant workflow/media in prior history. | Physical media picker and retention recovery. |
| FR-25 | Property History (formerly Property Passport) | Local branch `c5c7f86`; backend/DB/mobile/connected checks passed previously. | Device check; no cross-tenancy sharing without decision. |
| FR-26 | Notifications | Private in-app flows in prior history. | Staging schedule and native push. |
| FR-27 | Staff moderation/audit | Guarded reporting/review in prior history; new rule is local. | Device staff queue and escalation acceptance. |
| FR-28 | Arabic/English/JOD/accessibility | Bilingual UI and precision exist. | Physical RTL/LTR, screen reader, scaling, keyboard/media checks. |
| FR-29 | Security/privacy | RLS/JWT/negative tests exist in prior evidence. | Release threat review, staging controls, retention/incident operation. |
| AI-01 | False Listings Detection (formerly FraudShield) | Local branch `343d2f6`; exact processed-photo rule, migration 050, Flutter staff queue entry and signal review screen exist. Previously tested; rule-based, not an AI model. | Integrate to dev; verify staff roles on target device and evaluate false positives. |
| AI-02 | Jordanian Legal Copilot | Local branch `991effe`; four offline fictional-fixture tests. Not a legal corpus or app integration. | Approved Jordanian source corpus, expert review, bilingual evaluation and safe provider design. |
| AI-03 | AI Contract Studio | Removed. | None. |
| AI-04 | AI Property Valuation | Local branch `93a2e7c`; four synthetic fixture tests only, not selected product scope. | Separate scope approval and authorized dated comparables/holdout. |
| AI-05 | Natural-language search | Deterministic extraction in prior dev history; no LLM. | Held-out bilingual relevance and device acceptance. |
| AI-06 | YOLO damage detection | Removed. | None. |

## Evidence locations

Per-feature runbooks: `g3-simulated-identity-review.md`, `g3-simulated-ownership-review.md`, `g5-private-property-history.md`, `g3-false-listings-detection.md`, `gp1-legal-copilot-fixture.md`, `gp1-rent-valuation-fixture.md`. See [local backend](local-backend.md), [resume audit](gp1-resume-audit-2026-12-11.md), and [historical version catalog](feature-versions.md). The newest Android screenshots and PDF are in locally excluded `ajerni documents/engineering/gp1-android-rehearsal/`; see [current handoff](../../AJERNI_HANDOFF.md).

Do not assign release tags to the unintegrated local feature stack.
