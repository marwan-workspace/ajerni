# Feature status and evidence matrix

For the 24 December 2026 GP1 result per feature see the [completion checklist](gp1-completion-checklist.md). The table below is an earlier checkpoint.

Migration 069 renames the frozen review copy and eight protected records. See the [database rollout](../database/README.md) and [local verification](v3-execution-state.md).

For the V3 changes after the following baseline see [the execution record](v3-execution-state.md), [connected routes](v3-connected.md), [JOD rollout](jod-fils.md) and [API inventory](../api/endpoint-inventory.md).

Development checkpoint · 13 December 2026 · [#93](https://github.com/marwan-workspace/ajerni/pull/93) at [1e9dd7b](https://github.com/marwan-workspace/ajerni/commit/1e9dd7bc2a7e983c3027cc7336f5a7e3abf2b739). See the [GP1 acceptance record](gp1-acceptance-2026-12-13.md) for environments and limits.

| ID | Feature | Status at dev / current local branch | Open acceptance |
| --- | --- | --- | --- |
| FR-01 | Accounts and roles | Connected sign-in and disposable inbox recovery passed. | Hosted delivery and secure physical-device recovery. |
| FR-02 | Simulated identity review | Simulated applicant and assigned decision on Pixel. Revocation tested in PostgreSQL. | Independent device checks. |
| FR-03 | Simulated ownership review | Simulated ownership decisions and reassignment verified in fixtures. | Independent device checks. |
| FR-04 | Reporting and appeals | Connected in prior dev history. | Final privacy/role acceptance. |
| FR-05 | Rental Listing Management | Draft/publish/archive/reservation/rented flows in prior history. | Device and moderation-transition acceptance. |
| FR-06 | Listing media | Quarantine, processed gallery and owner controls in prior history. | Physical picker and cleanup/restore. |
| FR-07 | Search, maps and filters | Owner opt-in and map privacy checked. [#92](https://github.com/marwan-workspace/ajerni/pull/92) separates nearby pins. | Physical map and realistic-load checks. |
| FR-08 | Favorites and saved searches | Connected in prior history. | Device/release acceptance and push decision. |
| FR-09 | Messaging and viewings | Private messages survive a lost acknowledgement with one delivery and one notification. Viewings use participant access. | Physical reconnection, attachments and disclosure scope. |
| FR-10 | Natural-language discovery | Deterministic extraction in prior dev history. | Representative held-out relevance/device evaluation. |
| FR-11 | Property valuation | [Experimental Amman apartment estimates](amman-valuation.md) and dated rent benchmarks. | Authorized property-level rent samples and later market evaluation. |
| FR-12 | AI negotiation | Removed. | None. |
| FR-13 | Offers/counteroffers | The owner countered and the renter accepted revision 2 on the Pixel. | Physical-device acceptance. |
| FR-14 | Rental agreement from accepted offer | The renter and owner approved the same revised agreement at 363.250 JOD on the Pixel. | Review any template for real use separately. |
| FR-15 | Independent agreements | Removed. | None. |
| FR-16 | AI Contract Studio | Removed. | Use structured rental template. |
| FR-17 | My Contracts | Connected; both resumed participant sessions opened the same contract. | Physical-device flow and lifecycle links. |
| FR-18 | Consent/demo signing | Each participant completed a separate simulated Mailpit challenge on the emulator. | Physical consent flow. No live signature claim. |
| FR-19 | PDF and QR | Two identical Android saves. The local browser accepted the original and rejected a changed byte. | Physical camera scan with approved networking. |
| FR-20 | Rental lifecycle | Local activation, retry-safe renewal, exact successor approvals, simulated signing and distinct PDFs passed. Early activation returned 409. | Eligible-date transition on device and staging schedule. |
| FR-21 | Manual inspections | Findings, photos/review/comparison in prior history. | Physical picker and retention acceptance. |
| FR-22 | YOLO damage detection | Removed. | None. |
| FR-23 | Rent/deposit ledger | Simulated connected flows in prior history. | Device receipt presentation; real funds excluded. |
| FR-24 | Maintenance | Connected participant workflow/media in prior history. | Physical media picker and retention recovery. |
| FR-25 | Property History (formerly Property Passport) | On dev through #84. Participants can see acknowledged inspections and completed repairs in the same tenancy. | Device acceptance. Cross-tenancy sharing remains excluded. |
| FR-26 | Notifications | Private in-app flows in prior history. | Staging schedule and native push. |
| FR-27 | Staff moderation/audit | Staff access follows assignments. Revoked staff and cross-tenancy reads are denied in fixtures. | Device queue and escalation acceptance. |
| FR-28 | Arabic/English/JOD/accessibility | English and Arabic account entry at 320 logical pixels and 2× text passed in widgets. | Physical RTL/LTR, screen reader, scaling, keyboard and media checks. |
| FR-29 | Security/privacy | RLS/JWT/negative tests exist in prior evidence. | Release threat review, staging controls, retention/incident operation. |
| AI-01 | False Listings Detection (formerly FraudShield) | Exact-photo staff signal evaluated on five labeled synthetic pairs. One false flag and one miss. No automatic visibility change. | Representative permitted data and independent labels. |
| AI-02 | Jordanian Legal Copilot | [Jordan rental pilot](jordan-copilot.md) on dev. Local source selection with optional Gemini ranking. Bilingual fixture citations and abstention tested separately. | Expert review, approved versions, independent bilingual evaluation and devices. |
| AI-03 | AI Contract Studio | Removed. | None. |
| AI-04 | AI Property Valuation | [Separate sale and rent estimators](amman-valuation.md). Real sale snapshot tested locally. Rental model tested on synthetic data only. | Representative rental observations and future holdout. |
| AI-05 | Natural-language search | [Extraction evidence](gp1-intelligence-evaluation.md) includes the next six cases. Four exact before fixes, six after tuning. | Fresh unseen phrasing and independent relevance judgments. |
| AI-06 | YOLO damage detection | Removed. | None. |

## Evidence locations

The [Pixel 7 rehearsal](https://github.com/marwan-workspace/ajerni/blob/408c61b2173640744b48e026bbce19dfeed119ab/docs/engineering/pixel-rehearsal-2026-12-12.md) records the builds from [#85](https://github.com/marwan-workspace/ajerni/pull/85), the public and private paths exercised, and the limits of the synthetic results. [#86](https://github.com/marwan-workspace/ajerni/pull/86) covers status refresh and access changes. Neither follow-up is a release.

Per-feature runbooks: `g3-simulated-identity-review.md`, `g3-simulated-ownership-review.md`, `g5-private-property-history.md`, `g3-false-listings-detection.md`, `gp1-legal-copilot-fixture.md`, `gp1-rent-valuation-fixture.md`. See [local backend](local-backend.md), [resume audit](gp1-resume-audit-2026-12-11.md), and [historical version catalog](feature-versions.md). Earlier Android screenshots and a PDF are in locally excluded `ajerni documents/engineering/gp1-android-rehearsal/`; see [current handoff](../../AJERNI_HANDOFF.md).

Release tags require an accepted release commit on main.
