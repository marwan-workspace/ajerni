# Feature status and evidence matrix

**12 December 2026** · [PR #84](https://github.com/marwan-workspace/ajerni/pull/84) merged into `dev` at [99b7fe4](https://github.com/marwan-workspace/ajerni/commit/99b7fe4401b0eff6c3b5262c8010a028afdf6955). The [post-merge checks](https://github.com/marwan-workspace/ajerni/actions/runs/48976053679) passed. See the [execution record](execution-state.md) and [follow-up review](reliability-review.md).

| ID | Feature | Status at dev / current local branch | Open acceptance |
| --- | --- | --- | --- |
| FR-01 | Accounts and roles | Connected baseline; owner/renter sign-in passed in resumed emulator. | Recovery, hosted email, roles and physical device. |
| FR-02 | Simulated identity review | On dev through #84. The synthetic renter saw the assigned reviewer’s decision. The real verification flag stayed false. | Physical device and loss of access. |
| FR-03 | Simulated ownership review | On dev through #84. The owner saw the assigned decision on the Pixel. The listing stayed reserved. | Physical device and reviewer reassignment. |
| FR-04 | Reporting and appeals | Connected in prior dev history. | Final privacy/role acceptance. |
| FR-05 | Rental Listing Management | Draft/publish/archive/reservation/rented flows in prior history. | Device and moderation-transition acceptance. |
| FR-06 | Listing media | Quarantine, processed gallery and owner controls in prior history. | Physical picker and cleanup/restore. |
| FR-07 | Search, maps and filters | Connected baseline in prior history. | Device map and realistic-load checks. |
| FR-08 | Favorites and saved searches | Connected in prior history. | Device/release acceptance and push decision. |
| FR-09 | Messaging and viewings | Private connected flows, reminders and reports in prior history. | Attachment/contact disclosure and device acceptance. |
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
| FR-20 | Rental lifecycle | Explicit simulated activation after issuance, successor review and overlap guards in 051–052. | Verify full renewal on device and staging schedule. |
| FR-21 | Manual inspections | Findings, photos/review/comparison in prior history. | Physical picker and retention acceptance. |
| FR-22 | YOLO damage detection | Removed. | None. |
| FR-23 | Rent/deposit ledger | Simulated connected flows in prior history. | Device receipt presentation; real funds excluded. |
| FR-24 | Maintenance | Connected participant workflow/media in prior history. | Physical media picker and retention recovery. |
| FR-25 | Property History (formerly Property Passport) | On dev through #84. Participants can see acknowledged inspections and completed repairs in the same tenancy. | Device acceptance. Cross-tenancy sharing remains excluded. |
| FR-26 | Notifications | Private in-app flows in prior history. | Staging schedule and native push. |
| FR-27 | Staff moderation/audit | Reporting, appeals and assigned review on dev. Each synthetic queue dropped from one case to zero after the assigned decision. | Device staff queue, reassignment and escalation acceptance. |
| FR-28 | Arabic/English/JOD/accessibility | Bilingual UI and precision exist. | Physical RTL/LTR, screen reader, scaling, keyboard/media checks. |
| FR-29 | Security/privacy | RLS/JWT/negative tests exist in prior evidence. | Release threat review, staging controls, retention/incident operation. |
| AI-01 | False Listings Detection (formerly FraudShield) | Migration 050 and the staff-reviewed photo reuse rule are on dev through #84. The Pixel queue opened with no signals. | Evaluate positive flags and false positives with authorized data. |
| AI-02 | Jordanian Legal Copilot | [Jordan rental pilot](jordan-copilot.md) on the feature branch. Signed-in local lookup with optional Gemini source ranking. | Expert review of dated texts, representative bilingual evaluation and device acceptance. |
| AI-03 | AI Contract Studio | Removed. | None. |
| AI-04 | AI Property Valuation | [Separate sale and rent estimators](amman-valuation.md). Real sale snapshot tested locally. Rental model tested on synthetic data only. | Representative rental observations and future holdout. |
| AI-05 | Natural-language search | [Synthetic extraction evaluation](gp1-intelligence-evaluation.md) reached 100/100 after tuning. | Unseen relevance and device acceptance. |
| AI-06 | YOLO damage detection | Removed. | None. |

## Evidence locations

The [Pixel 7 rehearsal](https://github.com/marwan-workspace/ajerni/blob/408c61b2173640744b48e026bbce19dfeed119ab/docs/engineering/pixel-rehearsal-2026-12-12.md) records the builds from [#85](https://github.com/marwan-workspace/ajerni/pull/85), the public and private paths exercised, and the limits of the synthetic results. [#86](https://github.com/marwan-workspace/ajerni/pull/86) covers status refresh and access changes. Neither follow-up is a release.

Per-feature runbooks: `g3-simulated-identity-review.md`, `g3-simulated-ownership-review.md`, `g5-private-property-history.md`, `g3-false-listings-detection.md`, `gp1-legal-copilot-fixture.md`, `gp1-rent-valuation-fixture.md`. See [local backend](local-backend.md), [resume audit](gp1-resume-audit-2026-12-11.md), and [historical version catalog](feature-versions.md). Earlier Android screenshots and a PDF are in locally excluded `ajerni documents/engineering/gp1-android-rehearsal/`; see [current handoff](../../AJERNI_HANDOFF.md).

Release tags require an accepted release commit on main.
