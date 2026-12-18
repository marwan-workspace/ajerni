# Authenticated Endpoint Permission Matrix

Covers all **131 operations across 24 groups** in [endpoint-inventory.md](endpoint-inventory.md), separating **mocked HTTP guard/controller e2e tests** from **real PostgreSQL 18 RLS & live-stack verification**.

## Coverage Layers

| Layer | Suite / Script | Scope | Real DB / RLS? |
| --- | --- | --- | --- |
| **L1 — Anonymous & Invalid-Bearer HTTP Sweep** | `backend/test/auth-boundaries.e2e-spec.ts` | All **124 private operations**: 401 `AUTHENTICATION_REQUIRED` when anonymous AND when given malformed/invalid Bearer JWT; 7 public routes verified unauthenticated | No (isolated NestJS app + real `SupabaseAuthGuard`) |
| **L2 — Contract & Property History Redaction e2e** | `backend/test/property-history-permissions.e2e-spec.ts` | Authenticated `lessor`, `tenant`, `outsider`, `staff` ES256 JWTs: participant read + strict `{kind, recordedAt}` redaction, outsider/staff denial | No (signed ES256 JWTs + mocked RPC) |
| **L3 — Live 5-Actor Authenticated API Matrix** | `backend/scripts/verify-endpoint-permissions.mjs` | Real Supabase Auth JWTs (`owner`, `renter`, `outsider`, `reviewer`, `appeal`) against live NestJS + PostgreSQL 18 RLS across **all 24 API groups / 85 live operations** (**12/12 PASS**): authorized 200/201/204 reads & disposable CRUD round-trips, `Cache-Control: no-store`, PR #115 Property History `{kind, recordedAt}` redaction, participant-only PDF download, outsider DELETE survival, and real 403/404 write/mutation denials across owner, participant, and staff endpoints | **Yes (real Auth + real NestJS + real PG 18 RLS)** |
| **L4 — PostgreSQL Policy & Concurrency Replay** | `node tool/verify.mjs database` (`supabase/tests/*.sql`) | 41 SQL RLS/permission/privacy suites + 8 concurrency race checks across migrations 001–059 | **Yes (real PG 18 RLS & transactions)** |
| **L5 — Connected Flutter Integration** | `node tool/verify.mjs integration` (`test/local_connected_smoke_test.dart`) | 11 multi-actor end-to-end Flutter client flows + 2 private Storage photo restore checks | **Yes (real Flutter + NestJS + Supabase + Storage)** |

## Group-by-Group Matrix (24 Groups, 131 Operations)

| Group | Ops | Auth | Authorized Success Verified | Outsider / Role Denial Verified | Real DB RLS Suite |
| --- | ---: | --- | --- | --- | --- |
| Health | 2 | Public | `health.e2e-spec.ts`, `benchmark-load.mjs` | N/A (public) | N/A |
| Properties (public) | 2 | Public | `check-demo-rentals.mjs`, `public_discovery_test.dart` | Private fields stripped (`check-demo-rentals.mjs`) | `g1-listings.sql`, `g6-map-discovery.sql` |
| Properties (owner & drafts) | 10 | Bearer | L3 (`owner`), L5 | L1 (401), L3 (`outsider` 404/isolated), L4 | `g1-owned-listing-lifecycle.sql`, `g1-mark-reserved-listing-rented.sql` |
| Listing photos | 8 | 2 Public / 6 Bearer | L3 (`owner`), L5 (guest processed photo) | L1 (401), L3 (`outsider` 404), L4 | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` |
| Profiles | 3 | Bearer | L3 (all 5 actors), L5 | L1 (401), L4 | `g1-self-profile-provision.sql`, `g1-self-profile-editing.sql` |
| Favorites & Collections | 9 | Bearer | L3 (`renter`), L5 | L1 (401), L4, L5 (isolated across accounts) | `g6-saved-listings.sql`, `g6-favorite-collections.sql` |
| Saved searches | 4 | Bearer | L3 (`renter`), L4 | L1 (401), L4 | `g6-saved-searches.sql`, `g6-saved-search-alerts.sql` |
| Conversations & Messages | 5 | Bearer | L3 (`renter`/`owner`), L5 | L1 (401), L3 (`outsider` 404), L4, L5 | `g2a-messaging.sql`, `g2a-message-rate-limit.sql` |
| Viewings | 4 | Bearer | L3 (`renter`/`owner`), L5 | L1 (401), L3 (`outsider` 404), L4, L5 | `g2a-viewings.sql`, `g2b-viewing-reminders.sql` |
| Offers | 5 | Bearer | L3 (`renter`/`owner`), L5 | L1 (401), L3 (`outsider` 404), L4, L5 | `g2a-offers.sql` |
| Contracts, Versions, Property History & Renewal | 11 | Bearer | L2, L3 (`renter`/`owner`), L5 | L1 (401), L2, L3 (`outsider`/`staff` denied), L4, L5 | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` |
| Local Demo Signing & PDF/QR | 7 | 1 Public / 6 Bearer | L4, L5, `render-demo-agreement-pdf.spec.ts` | L1 (401), L4 | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` |
| Inspections & Private Photos | 10 | Bearer | L3 (`renter`/`owner`), L5 (photo restore) | L1 (401), L3 (`outsider` 0/denied), L4 | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` |
| Maintenance & Private Photos | 9 | Bearer | L3 (`renter`/`owner`), L5 (photo restore) | L1 (401), L3 (`outsider` 0/denied), L4 | `g5-maintenance-requests.sql` |
| Simulated Rent Ledger | 6 | Bearer | L3 (`renter`/`owner`), L4 | L1 (401), L3 (`outsider` 0/denied), L4 | `g5-simulated-rent-ledger.sql` |
| Simulated Deposit Ledger | 2 | Bearer | L3 (`renter`/`owner`), L4 | L1 (401), L3 (`outsider` denied), L4 | `g5-simulated-deposit-ledger.sql` |
| Notifications | 5 | Bearer | L3 (`renter`), L5 | L1 (401), L4, L5 (recipient-only) | `g2b-notifications.sql`, `g2b-inbox-preferences.sql`, `g2b-mark-inbox-read.sql`, `g5-lease-expiry-reminders.sql` |
| Listing Reports & Appeals | 4 | Bearer | L4, L5 | L1 (401), L4, L5 (private receipts) | `g3-listing-report-review.sql`, `g3-listing-report-appeals.sql` |
| Listing Report Moderation & False Listings | 6 | Bearer (Staff) | L3 (`reviewer`), L5 | L1 (401), L3 (`renter`/`outsider` 403), L4, L5 | `g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql` |
| Conversation Reports | 5 | Bearer / Staff | L3 (`reviewer` queue), L4 | L1 (401), L3 (`outsider` 403), L4 | `g3-conversation-reports.sql` |
| Local Identity Simulation | 4 | Bearer / Staff | L3 (`renter` `/me`, `reviewer` `/reviews`), L4 | L1 (401), L3 (`outsider` 403), L4 | `g3-simulated-identity-review.sql` |
| Local Ownership Simulation | 4 | Bearer / Staff | L3 (`reviewer` `/reviews`), L4 | L1 (401), L3 (`outsider` 403), L4 | `g3-simulated-ownership-review.sql` |
| Amman Apartment Asking Prices | 2 | Bearer | L3 (`renter`), `market.spec.ts` | L1 (401) | `gp1-market-snapshots.sql` |
| Jordan Rental Info Pilot & Fictional Source Lookup | 2 | Bearer | L3 (`renter`), `rental-copilot.controller.spec.ts` | L1 (401) | `gp1-copilot-limits.sql` |
