# Ajerni project requirements and GP1 scope

This tracked summary is the current requirements source for a fresh workspace. Product choices below supersede the historical Phase A handoff. The [feature matrix](feature-status-matrix.md) separates `dev` from local work.

## Purpose

Ajerni is a Jordan rental marketplace and management app with Arabic and English mobile experiences. It supports discovery, offers, accepted rental agreements, exact-version review, simulated signing, and post-agreement workflows. The ledger records simulated JOD amounts; it does **not** move money. Identity/ownership review and signatures are simulations, not live civic verification or claims of legal validity.

## Functional requirements

| ID | Requirement | Acceptance boundary |
| --- | --- | --- |
| FR-01 | Accounts and roles | Supabase Auth, secure mobile sessions, test-data acknowledgment at signup and email-code recovery. Verify hosted mail and physical devices separately. |
| FR-02 | Simulated identity review | Synthetic applicant evidence and assigned human decision; simulation cannot change a real identity status. |
| FR-03 | Simulated ownership review | Owner-linked synthetic submission and scoped human review; no DLS result is implied. |
| FR-04 | Reporting and appeals | Eligible users can report listings/accounts/messages and see status; evidence is private and staff decisions are auditable. Appeals are GP1 trust functionality. |
| FR-05 | Rental Listing Management | Owner draft, publish, archive, reservation and rented transitions are authorized; non-public listings stay out of public browse/map. |
| FR-06 | Listing media | Validated/processed gallery with owner controls and safe public derivatives. |
| FR-07 | Search, filters and map | Arabic/English browse, agreed filters and opt-in approximate map pins. |
| FR-08 | Favorites and saved searches | Private favorites/collections and opt-in in-app alerts. |
| FR-09 | Messaging and viewings | Participant-only text messages and appointments, retry-safe writes and reporting. No automatic contact sharing or attachments in GP1. |
| FR-10 | Arabic/English natural-language discovery | Convert supported phrases into visible/editable deterministic filters; preserve manual choices when ambiguous. No external LLM is implied. |
| FR-11 | Valuation and market insights | [Local Amman research pilot](amman-valuation.md) with sale asking-price estimates and published area rent medians. Individual rent estimates require approved observations and a later holdout. |
| FR-12 | AI negotiation assistance | Removed; ordinary messages/offers remain. |
| FR-13 | Offers and counteroffers | Participants negotiate rental revisions. The agreed revision is immutable and concurrent acceptance has one winner. |
| FR-14 | Rental draft from accepted offer | Only accepted rental offers start an agreement; agreed fields are copied into an exact version. |
| FR-15 | Independent contracts | Removed. |
| FR-16 | AI Contract Studio | Removed. Rental agreements use structured terms and a bilingual template, without AI authoring. |
| FR-17 | My Contracts | Participant-only list/detail, version reviews and active-tenancy links. |
| FR-18 | Consent and signing demonstration | Both parties approve the same current version and complete simulation consent/codes; simulation only. |
| FR-19 | Bilingual PDF and QR verification | Authorized participants get repeat-safe issued bytes; verifier hashes locally without uploading the PDF. QR origin must be reachable by the scanning device. |
| FR-20 | Rental lifecycle | Expiry reminders and renewal proposals cannot silently amend a lease; formal review/sign/activation is separate. |
| FR-21 | Manual inspections | Check-in/out observations, private photos and participant review. YOLO was removed. |
| FR-22 | YOLO damage detection | Removed. |
| FR-23 | Rent/deposit ledger | Simulated JOD records and receipts only; no payment processing or escrow. |
| FR-24 | Maintenance | Participant-only requests/history, coordination and protected evidence. |
| FR-25 | Property History (formerly Property Passport) | Private timeline of approved acknowledged inspections/completed repairs for agreement participants. Not AI or cross-tenancy sharing. |
| FR-26 | Notifications | GP1 uses private in-app notices and preferences. Hosted scheduling needs staging evidence. Native push is deferred. |
| FR-27 | Staff moderation and audit | Narrow staff roles, reasons and private history; human decisions. |
| FR-28 | Arabic, English, JOD and accessibility | RTL/LTR, currency/date formatting and accessible mobile behavior; physical review remains. |
| FR-29 | Security and privacy | RLS, JWT, participant/role checks, private delivery, idempotency and auditability; release operations remain open. |

## AI scope and naming

- **False Listings Detection** (formerly FraudShield): deterministic exact-photo signal for assigned human reviewers. It is not a trained model, fraud score or automatic suspension.
- **Jordanian Legal Copilot** limits the [local research pilot](jordan-copilot.md) to supported Jordan rental topics and recorded sources. Broader use needs qualified legal review and independent bilingual evaluation.
- Natural-language search uses deterministic filter extraction.
- Valuation research keeps sale prices, reported area medians and individual rents separate. See FR-11.
- YOLO, AI Contract Studio, AI negotiation assistance and independent agreements are removed. Property History is a normal private data view.

## Non-functional requirements

- **NFR-01 Privacy:** RLS and safe DTO projections; never expose phone/national ID/private address/private media in public responses.
- **NFR-02 Authorization:** verify JWTs and enforce participant/role policies at API, database and Storage boundaries; default deny.
- **NFR-03 Integrity:** transactional single-winner acceptance, immutable versions, exact-version approvals, idempotency and SHA-256 file checks.
- **NFR-04 Reliability:** bounded retries, concurrency safety, fail-closed sensitive operations and human-reviewed moderation.
- **NFR-05 Localization:** Arabic RTL and English LTR, exact JOD decimal handling, explicit UTC instants vs local date-only terms.
- **NFR-06 Accessibility:** target-device text scale, keyboard, labels, contrast, screen reader and native file/photo flows.
- **NFR-07 Maintainability:** typed Flutter repositories/Nest DTOs, SQL migrations, generated OpenAPI and focused tests.
- **NFR-08 Performance:** measure listing/search/media under representative synthetic load before sizing; no production load result is claimed.
- **NFR-09 Auditability:** attributable staff and lifecycle records without secrets/private content in logs.
- **NFR-10 Isolation:** synthetic disposable local data; report local, CI, staging and physical-device results separately.
- **NFR-11 Honesty:** identify simulated signing, identity and payments as such; no implied legal/civic/payment integration.

See [architecture](current-architecture.md), [decisions](technical-decisions.md), and [status](feature-status-matrix.md).