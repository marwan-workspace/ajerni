# Issues #75–#82 Criterion-by-Criterion Acceptance Register

See [the post-merge results](v3-execution-state.md) and live GitHub checklists for current status. The table below records the earlier 133-operation baseline.

Reconciled against `origin/dev` at `6b1754b` (including merged PRs #115 `c97bc54`, #116 `a50e358`, #117 `cc09305`, #118 `fabc8d7`, #119 `6b1754b`) plus follow-up branch `test/79-full-op-coverage-and-staging-checks`.

> **Closure rule:** An issue is closed only when **every** acceptance criterion is satisfied. At this checkpoint, **all 8 issues (#75–#82) remain OPEN** because physical-device, hosted staging, or external legal/data gates remain open and are explicitly assigned as **Marwan-owned, awaiting results**. Historical attribution (earlier PRs #84–#116, Awni, Bushra, Marwan) is preserved.

---

## Issue #75 — Complete account and mobile release acceptance (`FR-01`, `FR-28`)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Account signup, disposable email recovery, session boundaries & replay rejection | Connected profile/account flows, form clearing on tab exit, test-data acknowledgment (`PR #85`, `#93`, `#95`, `#97`, `#104`, `#105`, `#116`) | `test/connected_signup_recovery_test.dart`, `test/connected_account_boundary_test.dart`, `test/local_connected_smoke_test.dart`, Pixel 7 emulator restart & sign-out checks (`c0b0458`, `a50e358`) | Hosted email delivery & secure session recovery on physical Android and iOS | Marwan-owned, awaiting results |
| Role boundaries across accounts | `SupabaseAuthGuard`, PG 18 RLS, 5-actor live matrix (`PR #116`, `#117`, `#119` + `test/79-full-op-coverage-and-staging-checks`) | `backend/test/auth-boundaries.e2e-spec.ts` (126/126 private ops 401), `backend/scripts/verify-endpoint-permissions.mjs` (**133/133 live ops**, 133 authorized success, **102/126** outsider/role denial, **15/15 PASS**) | Staged cross-account verification | Marwan-owned, awaiting results |
| Arabic & English parity, RTL, 320 px / 200% font scaling & dark/light themes | `AppSurfaceTokens`, `splitBilingualTitle`, RTL moderation dropdown fix (`PR #93`, `#116`, `#118`, `#119`) | `test/connected_acceptance_a11y_test.dart`, `test/flagship_polish_test.dart` (14/14 PASS), **213/213** standard Flutter tests PASS on `6b1754b` | Physical Android/iOS TalkBack & VoiceOver, keyboard/autofill, contrast & touch-target verification | Marwan-owned, awaiting results |
| Phone, consent & settings product scope | GP1 uses email-only + prototype acknowledgment | Documented in `#75` & `docs/requirements/traceability.md` | Product scope decision for post-GP1 rollout | Marwan-owned, awaiting results |

---

## Issue #76 — Complete listings, media and discovery readiness (`FR-05`, `FR-06`, `FR-07`, `FR-08`, `FR-10`, `AI-05`)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Owner draft, two-step editor, property specs, review & publication (`FR-05`, `FR-10`) | Connected owner draft flow, inline JOD checks, owner property specifications editor (`bedrooms`, `bathrooms`, `areaSqm`, `propertyType`) in both draft creation/editing and discovery editor, public detail/card display (`PR #84`, `#85`, `#104`, `#116`, `#118`, `#119`) | `backend/test/owner-listing-specs.e2e-spec.ts`, `supabase/tests/g6-discovery-search-predicates.sql` (PG 18 PASS), `test/owner_listing_specs_test.dart` (7/7 PASS), `test/owner_draft_flow_test.dart`, `test/owner_listings_test.dart`, `test/local_connected_smoke_test.dart` (11/11 PASS) | Manual fresh owner creation (with specs) → publication → reservation walkthrough on final APK | Marwan-owned, awaiting results |
| Processed listing gallery & cover projection (`FR-06`) | Quarantine upload, processed WebP cover in public projection (`PR #104`, `#105`, `#116`) | `test/listing_gallery_test.dart`, `supabase/tests/g6-processed-listing-photos.sql`, guest photo read in `local_connected_smoke_test.dart` | Physical photo picker, cover change & staged storage cleanup/restore | Marwan-owned, awaiting results |
| Approximate map discovery & public inventory privacy (`FR-07`) | Offline schematic map with clusters, exact 3-decimal JOD pins, `Choose area center` shortcut, removable radius chip & `Search this map area` viewport-to-list sync snapped to even-grid approximate coordinates (`PR #92`, `#116`, `#118`) | `backend/scripts/check-fixture-rentals.mjs` (6/6 unit + live PASS, 12 rentals / 10 pins, zero private fields), `test/public_discovery_test.dart`, `test/offline_listing_map_test.dart`, `test/search_predicates_and_map_sync_test.dart` (6/6 PASS) | Large-inventory physical-device usability check; street-level tiles remain separate if desired beyond offline approximate map | Marwan-owned, awaiting results |
| Favorites, collections, comparison & saved-search alerts (`FR-08`) | Private collections, in-app alerts, listing comparison (`PR #95`, `#97`, `#116`) | `supabase/tests/g6-favorite-collections.sql`, `g6-saved-search-alerts.sql`, live CRUD + outsider DELETE survival in `verify-endpoint-permissions.mjs` | Physical device save/compare/alert & account-switch checks; native push remains post-GP1 | Marwan-owned, awaiting results |
| Bilingual natural-language discovery (`FR-10`, `AI-05`) | Deterministic bilingual filter extraction + end-to-end `bedrooms`, `bathrooms`, `areaSqm`, `propertyType` across PG 18 migration `060`, NestJS API, OpenAPI, Flutter interpreter & editable UI filters (`PR #89`, `#93`, `#103`, `#116`, `#118`) | `supabase/tests/g6-discovery-search-predicates.sql` (PG 18 PASS), `test/search_predicates_and_map_sync_test.dart` (6/6 PASS), `test/listing_search_interpretation_test.dart`, `test/gp1_search_evaluation_test.dart`, `AJERNI_SEARCH_DEMO=1 test/fixture_rental_retrieval_test.dart` (12/12 PASS), `docs/engineering/staging-and-ai-acceptance-kit.md` | Independent unseen human relevance & ranking evaluation | Marwan-owned, awaiting results |

---

## Issue #77 — Complete rental communication and negotiation acceptance (`FR-09`, `FR-13`)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Participant-only messaging & repeat-safe retry (`FR-09`) | Idempotency-key retry preserving body & key, outsider 404 denial (`PR #93`, `#95`, `#97`, `#105`, `#116`) | `test/listing_messages_test.dart`, `test/local_connected_smoke_test.dart`, `supabase/tests/g2a-messaging.sql`, `verify-endpoint-permissions.mjs` (outsider read & write denied) | Two-phone disconnect/reconnect retry rehearsal on physical devices | Marwan-owned, awaiting results |
| Viewing requests, confirmation & reminders (`FR-09`) | Private viewing lifecycle & reminders (`PR #93`, `#105`, `#116`) | `test/listing_viewings_test.dart`, `supabase/tests/g2a-viewings.sql`, `g2b-viewing-reminders.sql`, `verify-endpoint-permissions.mjs` | Manual viewing reschedule/cancel check on physical devices | Marwan-owned, awaiting results |
| Offers, counteroffers & single accepted revision (`FR-13`) | Exact 3-decimal JOD offers, bilingual summaries, single accepted offer → agreement (`PR #102`, `#105`, `#116`) | `test/connected_offer_summary_test.dart`, `test/rental_offers_test.dart`, `supabase/tests/g2a-offers.sql`, `verify-endpoint-permissions.mjs` | Two-device counteroffer → acceptance → listing transition walkthrough | Marwan-owned, awaiting results |
| Scope boundaries (sale/preliminary offers, attachments, contact disclosure) | Excluded from GP1 rental negotiation scope (`PR #97`) | Documented in `#77` & `docs/requirements/traceability.md` | Confirm post-GP1 scope if needed | Marwan-owned, awaiting results |

---

## Issue #78 — Complete rental agreement, PDF verification and simulated renewal (`FR-14`, `FR-17`–`FR-20`)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Offer-linked structured bilingual revisions & concurrency (`FR-14`, `FR-15` excluded) | Immutable versions, exact-fils revisions, `expectedVersionId` optimistic concurrency (`PR #108`, `#109`, `#115`, `#116`, `#119`) | `test/agreement_preview_test.dart`, `backend/test/*` (**65/65** HTTP e2e incl. PR #115 & #119), `node tool/verify.mjs database` (8/8 concurrency checks incl. `contract_revision`) | Physical-device revision diff & superseded approval rejection walkthrough; qualified legal template review | Marwan-owned, awaiting results |
| Participant agreement list & version switching (`FR-17`) | Dedicated Rentals tab, current-vs-historical version switching (`PR #104`, `#108`, `#109`, `#116`) | `test/connected_contracts_dashboard_test.dart`, `test/local_connected_smoke_test.dart` | Physical Android/iOS document reopen check | Marwan-owned, awaiting results |
| Version-bound simulated signing (`FR-18`) | Separate local email-code challenges bound to frozen digest (`PR #84`, `#93`, `#116`; intentionally simulated) | `test/simulated_signing_panel_test.dart`, `supabase/tests/g2b-contract-reviews.sql`, `verify-endpoint-permissions.mjs` (participant 200, outsider 403/404) | Physical-device challenge expiry/replay rehearsal; live e-signing is a separate post-GP1 decision | Marwan-owned, awaiting results |
| Protected PDF bytes & QR integrity verification (`FR-19`) | Protected `application/pdf` download (`no-store`) + HTML SHA-256 verifier (`PR #84`, `#108`, `#116`) | `backend/src/contracts/render-simulated-agreement-pdf.spec.ts`, emulator repeat-save identical SHA-256 + 1-byte edit rejection (`#108`), `verify-endpoint-permissions.mjs` (outsider denied PDF) | Physical camera QR scan & repeat native Downloads hash check on presentation device | Marwan-owned, awaiting results |
| Eligible-date activation & successor renewal (`FR-20`) | Date-gated activation & successor draft preserving predecessor history (`PR #93`, `#95`, `#99`, `#109`, `#116`) | `supabase/tests/g5-simulated-tenancy.sql`, `g5-lease-renewal-requests.sql`, `test/local_connected_smoke_test.dart` | Manual eligible-date successor activation walkthrough with two signed-in accounts | Marwan-owned, awaiting results |

---

## Issue #79 — Finish rental operations and release assurance (`FR-21`, `FR-23`, `FR-24`, `FR-26`, `FR-29`)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Manual inspections & private evidence photos (`FR-21`) | Check-in/out, review, comparison, private WebP storage (`PR #91`, `#99`, `#116`) | `test/inspection_photos_test.dart`, `test/inspection_review_test.dart`, `node tool/verify.mjs integration` (2/2 private photo restore PASS), `verify-endpoint-permissions.mjs` | Physical camera/picker permissions & staged storage restore | Marwan-owned, awaiting results |
| Simulated rent & deposit ledger (`FR-23`) | Whole-fils rent charges, simulated CliQ/payment receipts, deposit ledger (`PR #102`, `#116`; intentionally simulated) | `supabase/tests/g5-simulated-rent-ledger.sql`, `g5-simulated-deposit-ledger.sql`, `test/simulated_deposit_receipt_test.dart`, `test/jod_precision_test.dart`, `verify-endpoint-permissions.mjs` | Manual partial-payment & disputed-deposit walkthrough; live payments are a separate post-GP1 decision | Marwan-owned, awaiting results |
| Maintenance lifecycle & private photos (`FR-24`) | Assignment, status transitions, private photos (`PR #91`, `#99`, `#116`) | `test/maintenance_photo_panel_test.dart`, `test/maintenance_assignment_test.dart`, `supabase/tests/g5-maintenance-requests.sql`, `node tool/verify.mjs integration` | Physical attachment & staged private photo restore | Marwan-owned, awaiting results |
| Private notifications & reminders (`FR-26`) | Recipient-only inbox, preferences, lease/viewing reminders (`PR #95`, `#116`) | `test/private_inbox_test.dart`, `supabase/tests/g2b-notifications.sql`, `g5-lease-expiry-reminders.sql`, `verify-endpoint-permissions.mjs` | Staged scheduled-job execution, retry & timezone verification; native push post-GP1 | Marwan-owned, awaiting results |
| Per-operation authenticated success & permission coverage (`FR-29`) | Operation-by-operation tracking across all 133 OpenAPI ops (`L1` 126/126 401, `L2` 3 auth + 2 public e2e, `L3` live 5-actor real PG 18 RLS + Storage + Mailpit: **133/133** distinct ops = **133** authorized success / **102** outsider or role denial / **0** uncovered; 24 remaining private ops are self-scoped `/me`, personal list/prefs, or stateless authenticated utility/AI routes; 7 public routes role denial N/A; `L4` 42 PG 18 SQL RLS suites) (`PR #116`, `#117`, `#119`, `test/79-full-op-coverage-and-staging-checks`) | `backend/test/auth-boundaries.e2e-spec.ts` (126/126 401), `backend/scripts/verify-endpoint-permissions.mjs` (**15/15 PASS**, **133/133** ops), generated 133-row `docs/api/endpoint-permission-matrix.md` | Staged cross-account & revocation audit on hosted Supabase (`afyuwvxtygaxjrcopxyh`: read-only MCP confirmed `ACTIVE_HEALTHY` PG `17.11` & 0 edge functions, while advisors returned hibernated `62474494` and SQL metadata returned `28P01` auth failure) | Marwan-owned, awaiting results |
| Local DB replay, backup/restore & sustained-load performance (`FR-29`) | PG 18 replay 001–061, populated upgrade, isolated disposable PG 18 restore, 60s sustained-load + lock-wait benchmark (`PR #95`, `#116`, `#117`, `#119`, `test/79-full-op-coverage-and-staging-checks`) | `node tool/verify.mjs database` (42 SQL + 8 race PASS); `supabase/tests/Test-LocalMigrations.ps1 -VerifyRestore` (**PASS 65s**, 001–061 restored to isolated PG 18 target + actor isolation + 7 restored suites; private Storage WebP restore separately verified 2/2 in `integration`); `tool/benchmark-sustained-load.mjs` (60.01s steady-state after 5s warmup, 20 workers, 8 mixed public+auth routes: **92,811 reqs**, **1,546.57 req/s**, **0 errors**, p50 `13.21 ms`, p95 `20.43 ms`, p99 `26.47 ms`, PG 18 peak `22/100` conns, **0 waiting locks**, **0 deadlocks**) | Hosted staging backup/restore drill (DB + private objects), hosted PG 17.11 vs. PG 18 drift check, hosted sustained-load test, physical Android phone APK (`83958E5D...53C9B49`) `--profile` startup (<3s) & 60 FPS check, retention/incident sign-off | Marwan-owned, awaiting results |

---

## Issue #80 — Verify simulated identity, ownership, appeals and private Property History (`FR-02`, `FR-03`, `FR-04`, `FR-25`, `FR-27`)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Simulated identity & ownership reviews (`FR-02`, `FR-03`) | Local synthetic applicant/owner submission & assigned reviewer queues (`PR #73`, `#84`, `#116`; intentionally simulated) | `test/simulated_verification_test.dart`, `supabase/tests/g3-simulated-identity-review.sql`, `g3-simulated-ownership-review.sql`, `verify-endpoint-permissions.mjs` | Independent physical-device approval, rejection & revocation rehearsal; live civic calls excluded | Marwan-owned, awaiting results |
| Reports, independent appeals & revoked reviewer denial (`FR-04`, `FR-27`) | Separate appeal reviewer queue, conflict exclusion, revoked access denial (`PR #90`, `#95`, `#116`) | `test/listing_moderation_test.dart`, `supabase/tests/gp1-reviewer-and-history-boundaries.sql`, `g3-listing-report-appeals.sql`, `g3-conversation-reports.sql`, `verify-endpoint-permissions.mjs` | Independent physical-device moderation, appeal & revocation rehearsal | Marwan-owned, awaiting results |
| Participant-only redacted Property History (`FR-25`) | Same-tenancy timeline returning only `{kind, recordedAt}`, denied to outsiders, staff & appeal reviewers (`PR #115` `c97bc54`, `#116` `a50e358`) | `backend/test/property-history-permissions.e2e-spec.ts`, `test/property_history_privacy_test.dart`, `verify-endpoint-permissions.mjs` (asserts exact keys `['kind','recordedAt']` + 403/404 for outsider/reviewer/appeal) | Physical-device predecessor/successor tenancy separation rehearsal; cross-tenancy sharing excluded | Marwan-owned, awaiting results |

---

## Issue #81 — Evaluate bilingual Legal Copilot retrieval and citation quality (`AI-02`; `FR-16`/`AI-03` excluded)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Bilingual source-grounded routing, strict links & refusal guardrails | Connected Copilot screen, deterministic routing + optional Gemini ranking, refusal clearing prior citations (`PR #88`, `#93`, `#95`, `#103`, `#104`, `#116`) | `backend/src/legal-copilot/rental-copilot.controller.spec.ts` (92 checks), `test/connected_copilot_test.dart`, `node tool/verify.mjs ai` (8/8 PASS), `verify-endpoint-permissions.mjs` (`POST /legal-copilot/ask` & `/sample-copilot/lookup` 200 `no-store`) | Qualified Jordanian legal reviewer approval of source editions, applicability & translations; independent unseen bilingual evaluation set | Marwan-owned, awaiting results |
| Official PDF digest verification | Recorded SHA-256 digests (`PR #97`) | `docs/engineering/jordan-copilot.md` | Periodic source currency review before public reliance | Marwan-owned, awaiting results |

---

## Issue #82 — Evaluate False Listings Detection and preserve valuation research (`AI-01`, `FR-11`/`AI-04`; `FR-12`/`FR-22`/`AI-06` excluded)

| Criterion | Implementation | Exact evidence | Remaining task | Owner |
| --- | --- | --- | --- | --- |
| Deterministic cross-city exact-photo referral rule (`AI-01`) | Staff-reviewed signal queue, owner excluded, no automatic enforcement (`PR #87`, `#93`, `#103`, `#116`) | `supabase/tests/gp1-signal-evaluation.sql` (synthetic 50% P/R/F1 across 10 cases), `verify-endpoint-permissions.mjs` (reviewer 200, renter/outsider 403) | Independent human labels, permitted real duplicate/shared-artwork evaluation & privacy review | Marwan-owned, awaiting results |
| Separate sale model, area rent references & individual rent abstention (`FR-11`, `AI-04`) | Fail-closed inference, validated importer/trainer, abstention on individual monthly rent (`PR #87`, `#95`, `#97`, `#103`, `#116`) | `backend/scripts/valuation/test_train.py` (13/13 Python tests PASS), `backend/src/valuation/property-valuation.spec.ts`, `test/market_and_source_test.dart`, `verify-endpoint-permissions.mjs` (`GET /valuation/areas` & `POST /valuation/estimate` 200 `no-store`) | Permitted dated property-level rental dataset (≥150 unique rental groups, ≥3 dates, 100 train / 8 per area / 20 cal / 20 test + disjoint later holdout) | Marwan-owned, awaiting results |
