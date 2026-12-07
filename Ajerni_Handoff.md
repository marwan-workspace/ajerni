# Ajerni (أجرني): Handoff Brief for Coding

> Historical Phase A record. Use the current [README](README.md) and [G1 handoff](docs/engineering/g1-handoff.md) for architecture, security, and implementation decisions.

Paste or attach this in a new chat and say: "Use this as the full context. Start with step 1 of the build order."

Owner: Basil "Awni" Al Aryan, PSUT student, Amman.

## 0. Rules for this build (read first)

1. **Scope is the MVP only** (section 3). Phase 2 / Later items, and the extras in the team handbook (YOLO damage detection, RAG legal chatbot, CliQ payments, deposit escrow, credit ledger, Sanad/DLS integration), are **out of scope** and must not be built or designed. They stay in this file for reference only.
2. **Frontend first.** Build the Flutter app against mock data only. **Do not implement anything on Supabase (no project, tables, auth, storage, functions) until the owner says so.** Section 15 lists what Supabase will need later, so the frontend is built to plug into it.
3. **Design source of truth:** the Rental App Screens artifact and the Design System artifact (section 4). Match them; don't redesign.
4. **Standards:** apple-hig-design skill for UX, the open-source taste skill for visual polish, and Cloudflare's open-source skills where they apply (section 16).
5. **Accounts in Phase A are mock only** (section 17): a login screen with a Skip button, and a separate admin sign-in. No real authentication.
6. **Arabic and English** from the first screen (real RTL).
7. **Do not invent facts.** If something is missing (section 18), ask.

## 1. What the app is

Ajerni is a Jordan rental app. Its core idea is a **digital rental contract with e-signature**.

Three parties in the original project idea: tenant, owner, government.
Flow: listing, offers, mutual acceptance, government verification, e-contract, government record.
Note: the "Smart Rental Platform" project-idea file was only partly read (first ~3,000 of 11,525 characters). The government role in the last step is not confirmed. Re-read that file before building anything government-facing.

Brand: dark green #23402F, tan #E9CF9E, rust #A24F35.
App icon: green house with a 7-point star in the middle, on a #E9CF9E background.
Languages: Arabic and English. Arabic must be right-to-left.

## 2. Assumptions to confirm

- Client app is Flutter (confirmed by the Execution Handbook, section 12). Whether it uses `supabase_flutter` or a FastAPI client depends on the backend decision in section 13.
- "GP" means PSUT graduation project. **The official PSUT GP rules are still not provided.** The Execution Handbook is the team's own competition and engineering plan (with a competition rubric), not the PSUT GP rules. Do not invent GP rules. Ask the owner to paste them, then map this plan to them (required diagrams, testing, documentation, milestones).

## 3. MVP features

### Core (6)
1. Contract generation: Arabic and English lease, auto-filled.
2. Locked terms: once agreed, terms cannot be changed.
3. Identity check before signing: national ID, or manual admin review until a government gateway exists.
4. E-signature for both parties with an OTP.
5. Tamper-evident record: hash plus timestamp at signing.
6. Storage and verification: signed PDF in both accounts, with a verification code or QR.

### Supporting
- Phone-login accounts (tenant and owner).
- Property listing: photos, location, description, size, amenities, term, price.
- Owner price plus a hidden minimum price.
- Search with list and map view; filters for area, price, size, term. Map provider undecided (Google Maps, Mapbox or OpenStreetMap).
- Offers and counter-offers.
- Contract status tracking: offer, agreed, verified, signed, active, ended.
- Utility clause.
- Notifications.
- Admin tools: review reports, remove fake listings, support and disputes.

### Phase 2 and Later (OUT OF SCOPE, do not build)
Approximate location, AI search, rent estimator, key-pair signatures (confirm legal validity with a lawyer), deposit escrow (needs a licensed partner and Central Bank approval), payment tracking, renewal notices. "Later" needs government or partner access.

## 4. Screens the backend must serve

The design artifact holds **20 screens** (files in the artifact's `project/` folder): `Main` (English home) and `Arabic` (Arabic home), plus nine screens each in English and Arabic (`-ar`): Details, MakeOffer, Owner, Counter, Rentals, Verify, Review, Sign, Signed.

Design artifact: https://claude.ai/artifact/9dJKJcMTiL2T9NvYJpWRke

**How to use the screens as a design guide when coding**
1. Export each screen from the artifact (English and Arabic). PNG, one file per screen, is the safest. A PDF with one screen per page also works, but have the coder convert the pages to images first and put them in the repo at `design/screens/en/` and `design/screens/ar/`, named after the file (`Details.png`, `Details-ar.png`). Attach the matching PNG when asking the coder to build a screen.
2. Take colors, fonts, spacing and components from the Design System artifact (https://claude.ai/artifact/RD5b6j8fuzas81bpaQyRtA), and put them in one Flutter theme file (`ThemeData` plus design tokens). Screens must not hard-code colors or sizes.
3. Build one Flutter screen per design screen, with the same name, and check each against its PNG in both languages. Arabic means a real right-to-left layout, not a mirrored English one.
4. Use the screens as the visual spec only. If a screen contradicts the MVP list, the MVP list wins; flag the difference.

**Screens vs MVP features (gaps to confirm)**
Covered by a screen: search/list (Main), listing details, make offer, owner view, counter-offer, rentals/contract status, identity check (Verify), contract review, sign, signed contract.
No screen yet (confirm whether designs will be made): phone login/OTP, create-listing form with photos, search filters and map view, notifications, utility clause, verify-a-contract (QR/code entry), admin tools, profile.
MVP Features doc: https://claude.ai/artifact/BrwhuZsqznK3fWkoQuHgkb
Design System: https://claude.ai/artifact/RD5b6j8fuzas81bpaQyRtA

## 5. Backend stack (Supabase option; conflicts with the team handbook, see section 13)

- **Postgres** with Row Level Security (RLS) on every table. Contracts and offers are relational, which is why Postgres rather than Firebase.
- **Auth:** phone login with a one-time code (OTP).
- **Storage:** listing photos in a public bucket. Signed contract PDFs and ID documents in private buckets.
- **Edge Functions (TypeScript):** contract generation, hashing, signing steps. Anything that must not be trusted to the client.
- **Realtime:** offer and contract status updates.
- **PostGIS:** map search.
- **Environments:** one dev and one prod Supabase project. Migrations kept in git with the Supabase CLI, so the schema history is visible to reviewers.

## 6. Tables (proposed)

| Table | Purpose |
|---|---|
| `profiles` | Role (tenant, owner, admin), name, verification status |
| `listings` | Property details, price, lease term, status |
| `listing_private` | `min_price`, owner-only (kept separate on purpose) |
| `listing_photos` | Storage paths per listing |
| `offers` | Rent, duration, move-in date, status (pending, countered, accepted, rejected) |
| `identity_verifications` | National ID or manual review result per party |
| `contracts` | Locked terms, status, PDF path, hash, timestamp, verification code |
| `contract_signatures` | Who signed, when, OTP confirmation, hash |
| `contract_events` | Append-only audit log |
| `notifications` | Alerts to users |
| `reports` | Reports of fake listings, for the admin |

## 7. How key features map

1. **Locked terms:** accepting an offer calls a function that copies the terms into `contracts`. After that, no client can update those columns (enforce with RLS and a trigger).
2. **Hidden minimum price:** separate owner-only table (`listing_private`) or view. Column-level RLS on `listings` is easy to get wrong.
3. **Identity check:** the signing function refuses to run until both parties are verified. For the MVP, an admin approves each ID manually.
4. **E-signature:** each party confirms with a fresh OTP; the function records the signature.
5. **Tamper-evident record:** the function generates the PDF, computes a SHA-256 hash and timestamp, stores both in `contracts`. A public `verify(code)` function returns match or no match; the QR code points to it.
6. **Admin tools:** an `admin` role with its own RLS policies.

## 8. Build order

1. Create the Supabase project, set up the CLI and migrations, add the schema with RLS.
2. Phone auth and profiles.
3. Listings, photos and search (PostGIS for the map view).
4. Offers and counter-offers with realtime updates.
5. Contract generation, identity check, signing and verification.
6. Notifications and admin tools.
7. RLS tests, load tests and a demo script.

## 9. Risks to settle early

- **SMS OTP in Jordan:** Supabase needs an SMS provider such as Twilio or Vonage. Check delivery to Jordanian numbers. If unreliable, use a demo OTP for the graduation project and say so in the report.
- **Arabic PDFs:** right-to-left text and letter shaping often break in PDF libraries. Test an Arabic contract early.
- **Legal validity:** whether an OTP e-signature is legally valid in Jordan is unverified. Present it as a prototype in the report.
- **Data location:** check whether Supabase has a region close to Jordan. User ID data may have storage-location rules.
- **Arabic copy:** not reviewed by a native speaker.
- **Name:** similar to "Ejar" (Saudi platform). Check before launch.

## 10. Team

Teammates' names and roles were **not** in the handbook or anywhere else in this chat. Fill in:

| Name | Role (tech / business) | Track (Backend & AI / Mobile Client / other) |
|---|---|---|
| Basil "Awni" Al Aryan | ? | ? |
| ? | ? | ? |
| ? | ? | ? |
| ? | ? | ? |

(Separate note: Awni's student competition team at PSUT has four members, two technical and two business. Confirm whether Ajerni is the same team before assuming that.)

## 11. Source: "Ajerni Complete Mobile Engineering & Competition Handbook" (5 pages, dated 23 Oct 2026)

**Reference only. It contains features beyond the MVP (see section 12); build only what section 3 lists.** This is the team's execution plan. Target delivery: **31 Dec 2026**. Summarized faithfully below.

### 11.1 Vision
Mobile-first civic proptech and tenancy infrastructure for Jordan. Closes the whole leasing lifecycle inside an audited, state-machine-governed app (versus OpenSooq-style bulletin boards with phantom listings and cash deposits).

Differentiators:
- **Mandatory cadastral verification:** units validate against simulated Department of Lands & Survey (DLS) parcel records before publishing.
- **Sanad civic identity SSO (simulated):** both parties authenticate with National ID records, including a clean civil-execution check.
- **Bilingual cryptographic leases:** Arabic/English contract, SHA-256 fingerprint plus QR. Handbook claims compliance with Tenancy Law No. 11 of 1994 (not verified, see section 13).

Applied intelligence:
- **Computer-vision damage baseline:** YOLOv8 detects wall cracks, dampness, broken tiles at move-in and move-out.
- **RAG legal tenancy copilot:** in-app assistant explaining clauses in plain language, citing statute articles.

### 11.2 Architecture

| Layer | Technology | Responsibilities |
|---|---|---|
| Mobile client | Flutter (iOS/Android), Riverpod, Dio, Google Maps Flutter SDK, Mobile Scanner | Role-adaptive UI (tenant, landlord, admin), cadastral map, camera audit overlay, in-app PDF viewer, OTP signer |
| API backend | Python 3.11+, FastAPI (async), Pydantic v2, SQLAlchemy, Uvicorn, Celery + Redis | FSM lease engine, JWT auth, bidding, background PDF compilation |
| Data & storage | PostgreSQL 16 + PostGIS, pgvector, MinIO/S3 | 3NF tables, spatial queries for Amman neighborhoods, legal text embeddings, encrypted contract storage |
| Civic mock gateways | FastAPI microservices simulating Sanad, DLS, CliQ/JoPACC | Mock ID lookup, title-deed validation, recurring rent transfers with receipts |

### 11.3 Schema (3NF)

| Table | Key fields | Notes |
|---|---|---|
| `users` | id UUID, phone VARCHAR(15), national_id VARCHAR(10), full_name, role ENUM | phone and national_id unique; holds civic verification flag |
| `properties` | id UUID, owner_id, basin_no INT, parcel_no INT, floor_price NUMERIC, lat/lng FLOAT | FK to users; parcel uniqueness per directorate to stop duplicate listings |
| `offers` | id, property_id, tenant_id, price, duration INT, status ENUM | statuses PENDING, COUNTERED, ACCEPTED |
| `contracts` | id, offer_id, sha256_hash CHAR(64), pdf_url, state ENUM, signed_at | immutable fingerprint; FSM state |
| `inspections` | id, contract_id, audit_type ENUM, photos_json JSONB, defect_boxes JSONB | YOLO boxes at move-in/move-out |
| `payment_ledger` | id, contract_id, due_date, amount, status ENUM, cliq_ref VARCHAR(30) | monthly schedule; tenant credit reputation |

### 11.4 Lease state machine (8 states, server-side)

| # | State | Trigger | Server enforcement |
|---|---|---|---|
| 1 | LISTED | Owner enters parcel details and floor price | DLS mock verifies title; unverified posts blocked |
| 2 | OFFERED | Tenant submits rent, duration, move-in date | Bid rejected if below owner's hidden floor price |
| 3 | MUTUAL_AGREED | Both accept rent and duration | Terms freeze; offer object locked |
| 4 | CIVIC_VERIFIED | Both trigger Sanad verification | Token validated; eviction check clean |
| 5 | SIGNED | Review bilingual PDF, enter SMS/OTP | WeasyPrint compiles PDF, computes SHA-256, binds QR |
| 6 | ACTIVE | Move-in photos logged, keys delivered | Escrow locked; automated CliQ payment schedule starts |
| 7 | TERMINATION | Expiry or early exit agreed | Move-out inspection; YOLO damage differencing |
| 8 | SETTLED | Deposit released minus repair deductions | Updates credit reputation ledger; archives tenancy |

The client renders controls from the state token the API returns.

### 11.5 Roadmap (10 weeks)

| Week | Dates | Focus | Output |
|---|---|---|---|
| 1 | Oct 24-31 | Data modeling and API contracts: DDL migrations, Docker Compose, OpenAPI JSON with mocks | Postman collection running all endpoints on mock data |
| 2 | Nov 1-7 | Auth and gateways: JWT, phone OTP, mock Sanad and DLS | Auth and title check returning verified tokens |
| 3 | Nov 8-14 | Bilingual PDF and crypto: WeasyPrint template, SHA-256, QR | Script producing bilingual PDF with verifiable hash |
| 4 | Nov 15-21 | Flutter setup and maps: Riverpod, Dio, Google Maps, custom pins | App boots, shows Amman map with verified pins |
| 5 | Nov 22-28 | Listing and offer UI: details, landlord wizard, bid/counter dialogs | Tenant bids, landlord counters, terms lock |
| 6 | Nov 29-Dec 5 | Mobile signing: PDF viewer, OTP modal, QR scanner | Review, sign with OTP, verify by QR scan |
| 7 | Dec 6-12 | AI vision: YOLOv8 pipeline, camera checklist overlay | Camera draws bounding boxes on cracks, saves metadata |
| 8 | Dec 13-19 | RAG copilot and ledger: LangChain/ChromaDB, chat widget, CliQ tracker | Assistant answers tenancy questions with article citations |
| 9 | Dec 20-26 | Integration and stress testing: network drops, invalid OTPs, UI polish | Full 8-state lifecycle on real devices |
| 10 | Dec 27-31 | Polish and demo: production APK, backup video, pitch deck, tamper rehearsals | Submission package |

Note: today is 28 Oct 2026, so Week 1 is almost over.

### 11.6 Team workflow
- **Backend & AI track:** never wait for mobile. Publish mock OpenAPI schemas by Day 3. Focus on the FSM validator, WeasyPrint layout, YOLO inference container.
- **Mobile track:** build UI against mock JSON repositories in Week 4. When real endpoints deploy in Week 6, swap the base URL in the Dio interceptors.

### 11.7 Learning curriculum (first 10 days)
1. PostgreSQL and 3NF: FreeCodeCamp PostgreSQL Full Course (youtube.com/watch?v=qw--VYLpxG4)
2. Async FastAPI: Corey Schafer, FastAPI Beginner to Pro (youtube.com/watch?v=iukOehU5aF4)
3. Flutter: Angela Yu / App Brewery, Flutter Complete Bootcamp (youtube.com/watch?v=ZRPn752U8r4)
4. Riverpod: Vandad Nahavandipoor, Riverpod 2.0 In-Depth Guide (youtube.com/watch?v=bbte_Nwb3dE)
5. YOLOv8: Ultralytics / Roboflow YOLOv8 Complete Tutorial (youtube.com/watch?v=m9fH9OWnNi8)
6. RAG with LangChain: Greg Kamradt, RAG Systems with LangChain (youtube.com/watch?v=2xxziIWmaSA)

### 11.8 Primary API contract

| Route | Auth/role | Request | Response |
|---|---|---|---|
| `POST /api/v1/auth/otp/verify` | Public | `{ phone, otp_code }` | JWT, user UUID, role, Sanad verification status |
| `POST /api/v1/properties` | Owner | `{ basin, parcel, price_floor, lat, lng }` | Validates deed with DLS mock; publishes with "Verified Title" |
| `POST /api/v1/offers` | Tenant | `{ property_id, amount, duration_months }` | Enforces price floor; state becomes OFFERED |
| `POST /api/v1/contracts/{id}/sign` | Both parties | `{ contract_id, otp_confirmation }` | Locks signature, computes SHA-256, generates stamped PDF |
| `POST /api/v1/inspections/audit` | Tenant/Owner | Multipart image upload | YOLO inference: bounding boxes and defect severity |

### 11.9 90-second demo script
1. **0:00-0:20 Discovery:** Amman map with verified pins; tap a Jubaiha apartment; show the green "DLS Verified" title badge.
2. **0:20-0:40 Negotiation:** tenant offers 320 JOD (floor 300); push notification to landlord; landlord counters 340; tenant accepts; terms freeze.
3. **0:40-0:60 Sanad and OTP signing:** both tap "Verify via Sanad", enter SMS OTPs; bilingual contract renders with QR and hash within about 2 seconds.
4. **0:60-0:90 Tamper test:** edit rent from 340 to 200 in a PDF editor, upload to the app's verifier; screen flashes red: "TAMPER DETECTED: Cryptographic hash mismatch."

### 11.10 Competition rubric

| Criterion | Weight | How Ajerni answers |
|---|---|---|
| Innovation and originality | 25% | Parcel checks, background verification, CV damage baselines |
| Technical depth and quality | 30% | FSM, 3NF Postgres, async FastAPI, SHA-256 audit trail |
| Local market and civic impact | 25% | Economic Modernization Vision, Tenancy Law No. 11 of 1994, Sanad SSO, court backlog reduction |
| Execution and UI polish | 20% | Native Flutter, bilingual RTL/LTR, live camera overlays |

### 11.11 First 72 hours
1. GitHub repo with protected `main`, base Docker Compose.
2. Deploy 3NF tables (users, properties, offers, contracts) to PostgreSQL.
3. Export mock Swagger JSON so Flutter can start.

## 12. Handbook vs MVP doc: scope differences

| Topic | MVP doc | Handbook |
|---|---|---|
| Contract statuses | 6 (offer, agreed, verified, signed, active, ended) | 8 (adds LISTED, TERMINATION, SETTLED; renames) |
| Identity | National ID or manual review | Sanad SSO (mocked) plus eviction check |
| Listing check | Photos, location, description | Mandatory DLS parcel verification (mocked) |
| Deposit escrow and payment tracking | Phase 2 / Later (needs licensed partner and Central Bank approval) | In scope: escrow lock and CliQ schedule (mocked) |
| AI | Phase 2 (AI search, rent estimator) | In scope: YOLOv8 inspections and RAG legal copilot |
| Backend | Supabase (requested by owner) | FastAPI + Postgres + Redis + MinIO |

## 13. Decisions needed before coding (flagged by Claude)

1. **Backend: Supabase or FastAPI?** The owner asked for Supabase; the handbook specifies FastAPI. A workable hybrid: Supabase as the managed Postgres (with PostGIS and pgvector), Auth and Storage, plus a small FastAPI service for what Supabase does poorly: WeasyPrint PDF, SHA-256 and QR, YOLO inference, RAG, and the mock Sanad/DLS/CliQ gateways. Or drop FastAPI and use Edge Functions, but WeasyPrint and YOLO do not run there. The team must pick one.
2. **Auth:** handbook says FastAPI JWT with phone OTP. Supabase has its own phone auth. Pick one so there are not two user tables.
3. **Scope vs deadline:** the handbook includes YOLO, RAG, escrow and CliQ in 10 weeks. The MVP doc treats escrow and payments as Phase 2. Decide what is demo-only (mocked) and say so in the report.
4. **State list:** pick the 8-state machine or the 6-status list and use one set everywhere (database enums, API, screens).
5. **Legal claims to verify before they go in the report or pitch:** "compliant with Tenancy Law No. 11 of 1994", "document invalid in court", "zero-knowledge background verification" (the handbook uses this phrase, but a mocked ID lookup is not zero-knowledge), and legal validity of an OTP e-signature in Jordan. Also, Sanad, DLS and CliQ are simulated; present them as mocks.
6. **Name:** similar to "Ejar" (Saudi). Check before launch.

## 14. Open items

- Official PSUT GP rules (not provided; the handbook is a competition plan, not those rules).
- Teammates' names, roles and tracks (section 10).
- Rest of the original project-idea file, especially the government role.
- Map provider: handbook says Google Maps SDK; confirm.
- Decisions in section 13.
- First deliverable to write once the backend is chosen: the SQL migration (section 6 for Supabase, or section 11.3 for the handbook schema), with the 8-state enum and access rules.

## 15. Build phases and the Supabase map (nothing here is built yet)

### Phase A: frontend only (start now)
- Flutter app, all data from **mock repositories** (no network, no Supabase).
- Structure (proposed): feature folders, one theme file with design tokens, an abstract repository per area (listings, offers, contracts, auth, notifications, admin) with a mock implementation. When Supabase is approved, only the implementations change; screens stay the same.
- State management and routing: the handbook names Riverpod and Dio; confirm before using. Localization with Arabic and English files and real RTL.
- Mock data should carry the real field names from section 6, so the swap is painless.
- Every screen checked against its exported PNG in English and Arabic.

### Phase B: Supabase (only when the owner says "start the database")
One-time setup: dev and prod projects, CLI migrations in git, SMS provider for OTP, storage buckets, secrets handling, RLS tests, region check.

### MVP feature → what the frontend does now → what Supabase will need later

| # | MVP feature | Frontend now (mock) | Supabase later |
|---|---|---|---|
| 1 | Contract generation (AR/EN) | Contract review screen from mock data | `contracts` table; Edge Function to fill the template and make the PDF |
| 2 | Locked terms | Fields read-only once agreed | Function copies terms on accept; RLS and trigger block edits |
| 3 | Identity check | Verify screen with mock status | `identity_verifications`; private `id-documents` bucket; admin review queue |
| 4 | E-signature with OTP | Sign screen with mock OTP | `contract_signatures`; fresh OTP per signer; signing function |
| 5 | Tamper-evident record | Signed screen shows hash and time | SHA-256 and timestamp stored at signing; `contract_events` audit log |
| 6 | Storage and verification | Signed screen with code/QR | Private `signed-contracts` bucket; public `verify(code)` function |
| 7 | Phone-login accounts | Login/OTP screens (design needed) | Supabase phone Auth; `profiles` with role |
| 8 | Property listing | Create-listing flow (design needed) | `listings`, `listing_photos`, public `listing-photos` bucket |
| 9 | Owner price and hidden minimum | Owner screen | `listing_private` (owner-only) |
| 10 | Search, list and map | Main screen, filters, map (design needed) | PostGIS, indexes, filter queries; map provider decision |
| 11 | Offers and counter-offers | MakeOffer, Counter screens | `offers`; Realtime updates |
| 12 | Contract status tracking | Rentals screen | status enum on `contracts`; `contract_events` |
| 13 | Utility clause | Clause text inside the contract preview | Clause field in the locked terms; wording to be confirmed |
| 14 | Notifications | Notification list (design needed) | `notifications`; push provider (e.g. FCM) |
| 15 | Admin tools | Admin screens (design needed) | `admin` role and RLS; `reports` table |

## 16. Skills and standards for the coder

| Area | Skill | Source | Use |
|---|---|---|---|
| Apple design | `apple-hig-design` | In the owner's Claude account | Load for every screen and flow: forms, permissions, loading, accessibility. Usable for Flutter. |
| Taste / visual polish | **taste-skill** by Leonxlnx | https://github.com/Leonxlnx/taste-skill (free and open source; about 79.7k stars at last check; check the repo for the license and install steps) | Layout, typography and motion quality so the UI doesn't look generic. It targets web frontends in Cursor, Codex and Claude Code, so the coder applies its principles to Flutter by hand. |
| Cloudflare | **cloudflare/skills** (Apache-2.0) | https://github.com/cloudflare/skills. Install in Claude Code: `/plugin marketplace add cloudflare/skills` then `/plugin install cloudflare@cloudflare` | There is no single "Cloudflare security" skill in that repo. The security-related ones are `turnstile-spin` (bot protection and server-side verification), `cloudflare-one` (Access, Gateway, DLP) and `workers-best-practices` (production Workers). |

**Order of authority for how things look:** Ajerni design screens first, then apple-hig-design, then taste-skill. Security rules (below) always apply.

**When Cloudflare applies:** only to web parts, such as a web admin panel or a public "verify a contract" page, and to the domain in front of them (DNS, WAF, rate limiting, Turnstile on forms). It does not protect the Flutter app itself. In Phase A (frontend only, nothing deployed) there is nothing to put behind Cloudflare, so do not add it yet. Whether Cloudflare can sit in front of Supabase's API depends on the plan; check in Phase B.

**Security rules for Phase A (standard practice):** no keys or secrets in the app or repo; tokens in secure storage once real auth exists; no personal data in logs; validate all input on screen; mock data only, with no real IDs or phone numbers.

## 17. Login, accounts and language (Phase A, mock only)

**Login screen**
- Shown at app start, in the Ajerni style: phone number field and Continue (mock, accepts anything), language switch (Arabic / English), and a clear **Skip** button.
- No real authentication and no SMS. Continue and Skip both go into the app.
- Skip opens demo mode. Proposed: ask "Continue as Tenant or Owner" so both flows can be seen (confirm in question 3).
- The real login with phone OTP comes in Phase B with Supabase.

**Admin account (separate from tenants and owners)**
- A small "Admin sign in" link on the login screen opens a separate email-and-password form. Admins never use the phone login. The admin area is a separate set of screens.
- Demo credentials for Phase A, kept in one dev-only mock file and excluded from release builds:
  - Email: `admin@ajerni.test`
  - Password: `YauIXt2uinXwAU!7`
- These are placeholders so the admin screens can be shown. They give no access to anything real. In Phase B, create the real admin user in Supabase Auth with a new strong password, give it the `admin` role, turn on MFA, and delete the mock account. Don't reuse this password anywhere.

**Language**
- Arabic and English, with the device language as the default and a switch on the login screen and in settings. The choice is remembered.
- Real right-to-left layout in Arabic (not a mirrored English layout), Arabic numerals handled consistently, and every string in the translation files (no hard-coded text).
- Native-speaker review of the Arabic copy is still pending.

## 18. Questions for the owner (answer these before coding starts)

1. **Which design is final?** The files attached to the chat include `home-floating-nav`, `home-olive-glass`, `make-offer`, `make-offer-olive-glass`, `property-details`, `property-details-olive-glass` and `owner-response-olive-glass`, as well as the 20 screens in the artifact. Which version should the coder follow?
2. **Rules document:** no Word file reached this chat. The only rules-type file received was the handbook PDF. Please re-attach the Word file (GP rules or team rules).
3. **Skip button:** does Skip go to Tenant, Owner, or a choice between them? (A choice is proposed.)
4. **Screens without a design:** login, create listing, filters and map, notifications, verify-a-contract, admin and profile. Design them first, or let the coder build them in the same style?
5. **Packages:** Riverpod and Dio from the handbook, or something else?
6. **Backend (needed before Phase B):** Supabase only, or the hybrid with FastAPI (section 13)?
7. **Teammates and the official PSUT GP rules:** still missing (sections 10 and 14).
