# Operation-by-Operation Authenticated Endpoint Permission Matrix

## Integration delta for #76

The current [inventory](endpoint-inventory.md) contains 135 operations, including 128 protected operations. The 133-operation live run below predates the new owner actions. Both have HTTP authentication and PostgreSQL permission tests. The updated five-actor script exercises both actions with a disposable listing, verifies outsider denial, repeats each owner action and confirms that drafts disappear from public discovery. A new live run is required before counting these two operations. The updated notification preference response also needs live verification.

| Operation | Allowed | Denied | Retry |
| --- | --- | --- | --- |
| POST /api/v1/properties/mine/{id}/unpublish | Owner of an available listing without commitments | 401 anonymous, 404 outsider, 409 active commitment | Already draft returns 204 |
| POST /api/v1/properties/mine/{id}/unarchive | Owner of an archived listing | 401 anonymous, 404 outsider, 409 invalid state | Already draft returns 204 |

## Historical evidence for PR #120

Generated from [openapi.json](openapi.json) (**133 operations** across **24 groups**: **126 Bearer-protected**, **7 public**) and live 5-actor execution of `backend/scripts/verify-endpoint-permissions.mjs`.

> **Accounting honesty:** Group coverage (24/24 groups touched) is **not** equated with complete per-operation live HTTP coverage. Every operation below is tracked individually across mocked HTTP tests (L1/L2), live 5-actor NestJS + Supabase Auth + PostgreSQL 18 RLS execution (L3), real PG 18 SQL RLS replay (L4), and connected Flutter integration (L5).

## Exact Operation Counts

| Metric | Count | Denominator | Real DB / RLS? |
| --- | ---: | ---: | --- |
| **L1 — Anonymous & invalid-Bearer 401 sweep** (`auth-boundaries.e2e-spec.ts`) | **126** | 126 private ops | No (NestJS + real `SupabaseAuthGuard`) |
| **L2 — Mocked ES256 authenticated e2e** (`property-history-permissions`, `owner-listing-specs`) | **3** | 126 private ops | No (signed ES256 JWT + mocked RPC) |
| **L3 — Live 5-actor API matrix (any check: success or denial)** | **133** | 133 ops | **Yes (real Auth + NestJS + PG 18 RLS)** |
| **L3 — Live authorized HTTP success (200/201/204)** | **133** | 133 ops | **Yes (real Auth + NestJS + PG 18 RLS)** |
| **L3 — Live outsider/wrong-role denial (403/404 or RLS survival)** | **102** | 126 private ops | **Yes (real Auth + NestJS + PG 18 RLS)** |
| **L3 — Both live authorized success AND live outsider/role denial** | **102** | 126 private ops | **Yes (real Auth + NestJS + PG 18 RLS)** |
| **Operations not yet executed in L3** (0 private covered by L1 401 + L4 SQL RLS/L5; 0 public covered by L5/unit) | **0** | 133 ops | L4 SQL RLS is real PG 18 |

## Operation-by-Operation Register (All 133 Operations)

| Group | Operation | L1 (Auth Guard) | L2 (Mocked Auth e2e) | L3 (Live 5-Actor Real PG 18 RLS) | L4 (Real PG 18 SQL RLS) | Remaining Gap |
| --- | --- | --- | --- | --- | --- | --- |
| Amman apartment asking prices | `GET /api/v1/valuation/areas` | 401 anon + invalid JWT | — | Success | `gp1-market-snapshots.sql` | None (self-scoped / authenticated utility route) |
| Amman apartment asking prices | `POST /api/v1/valuation/estimate` | 401 anon + invalid JWT | — | Success | `gp1-market-snapshots.sql` | None (self-scoped / authenticated utility route) |
| Contracts | `GET /api/v1/contracts` | 401 anon + invalid JWT | — | Success | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Contracts | `GET /api/v1/contracts/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `GET /api/v1/contracts/{id}/property-history` | 401 anon + invalid JWT | Mocked ES256 auth e2e | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `GET /api/v1/contracts/{id}/renewal` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `GET /api/v1/contracts/{id}/versions/{versionId}/reviews` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `POST /api/v1/contracts/{id}/renewal` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `POST /api/v1/contracts/{id}/renewal/{proposal}/demo-draft` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `POST /api/v1/contracts/{id}/versions` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `POST /api/v1/contracts/{id}/versions/{versionId}/reviews` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `POST /api/v1/contracts/from-offer` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Contracts | `PUT /api/v1/contracts/{id}/renewal/{proposal}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Conversation reports | `GET /api/v1/conversation-reports` | 401 anon + invalid JWT | — | Success | `g3-conversation-reports.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Conversation reports | `GET /api/v1/conversation-reports/queue` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-conversation-reports.sql` | None (live L3 + PG 18 RLS) |
| Conversation reports | `GET /api/v1/conversation-reports/review-access` | 401 anon + invalid JWT | — | Success | `g3-conversation-reports.sql` | None (self-scoped / authenticated utility route) |
| Conversation reports | `POST /api/v1/conversation-reports` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-conversation-reports.sql` | None (live L3 + PG 18 RLS) |
| Conversation reports | `PUT /api/v1/conversation-reports/queue/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-conversation-reports.sql` | None (live L3 + PG 18 RLS) |
| Conversations | `GET /api/v1/conversations` | 401 anon + invalid JWT | — | Success | `g2a-messaging.sql`, `g2a-message-rate-limit.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Conversations | `GET /api/v1/conversations/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-messaging.sql`, `g2a-message-rate-limit.sql` | None (live L3 + PG 18 RLS) |
| Conversations | `GET /api/v1/conversations/{id}/messages` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-messaging.sql`, `g2a-message-rate-limit.sql` | None (live L3 + PG 18 RLS) |
| Conversations | `POST /api/v1/conversations` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-messaging.sql`, `g2a-message-rate-limit.sql` | None (live L3 + PG 18 RLS) |
| Conversations | `POST /api/v1/conversations/{id}/messages` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-messaging.sql`, `g2a-message-rate-limit.sql` | None (live L3 + PG 18 RLS) |
| Favorites | `DELETE /api/v1/favorites/{id}` | 401 anon + invalid JWT | — | Success | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Favorites | `DELETE /api/v1/favorites/collections/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | None (live L3 + PG 18 RLS) |
| Favorites | `DELETE /api/v1/favorites/collections/{id}/listings/{propertyId}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | None (live L3 + PG 18 RLS) |
| Favorites | `GET /api/v1/favorites` | 401 anon + invalid JWT | — | Success | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Favorites | `GET /api/v1/favorites/collections` | 401 anon + invalid JWT | — | Success | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Favorites | `GET /api/v1/favorites/collections/{id}/listings` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | None (live L3 + PG 18 RLS) |
| Favorites | `PUT /api/v1/favorites/{id}` | 401 anon + invalid JWT | — | Success | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Favorites | `PUT /api/v1/favorites/collections/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | None (live L3 + PG 18 RLS) |
| Favorites | `PUT /api/v1/favorites/collections/{id}/listings/{propertyId}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-listings.sql`, `g6-favorite-collections.sql` | None (live L3 + PG 18 RLS) |
| Fictional source lookup | `POST /api/v1/demo-copilot/lookup` | 401 anon + invalid JWT | — | Success | Stateless fictional fixture (`demo-copilot.controller.spec.ts`) | None (self-scoped / authenticated utility route) |
| Health | `GET /api/v1/health` | Public (200) | — | Success | N/A (public probe) | None (public route — role denial N/A, verified in L3) |
| Health | `GET /api/v1/health/ready` | Public (200) | — | Success | N/A (public probe) | None (public route — role denial N/A, verified in L3) |
| Inspections | `GET /api/v1/inspections` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `GET /api/v1/inspections/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `GET /api/v1/inspections/{id}/evidence-uploads/{uploadId}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `GET /api/v1/inspections/{id}/photos` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `GET /api/v1/inspections/{id}/photos/{photoId}/content` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `GET /api/v1/inspections/{id}/review` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `POST /api/v1/inspections` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `POST /api/v1/inspections/{id}/evidence-uploads` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `PUT /api/v1/inspections/{id}/photos/{photoId}/finalize` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Inspections | `PUT /api/v1/inspections/{id}/review` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql` | None (live L3 + PG 18 RLS) |
| Jordan rental information pilot | `POST /api/v1/legal-copilot/ask` | 401 anon + invalid JWT | — | Success | `gp1-copilot-limits.sql` | None (self-scoped / authenticated utility route) |
| Listing photos | `DELETE /api/v1/properties/mine/{propertyId}/photos/{photoId}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (live L3 + PG 18 RLS) |
| Listing photos | `GET /api/v1/properties/{propertyId}/photos` | Public (200) | — | Success | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (public route — role denial N/A, verified in L3) |
| Listing photos | `GET /api/v1/properties/{propertyId}/photos/{photoId}/content` | Public (200) | — | Success | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (public route — role denial N/A, verified in L3) |
| Listing photos | `GET /api/v1/properties/mine/{propertyId}/photos` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (live L3 + PG 18 RLS) |
| Listing photos | `GET /api/v1/properties/mine/{propertyId}/photos/{photoId}/content` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (live L3 + PG 18 RLS) |
| Listing photos | `PUT /api/v1/properties/mine/{propertyId}/photos/{photoId}/caption` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (live L3 + PG 18 RLS) |
| Listing photos | `PUT /api/v1/properties/mine/{propertyId}/photos/{uploadId}/finalize` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (live L3 + PG 18 RLS) |
| Listing photos | `PUT /api/v1/properties/mine/{propertyId}/photos/order` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql` | None (live L3 + PG 18 RLS) |
| Listing report moderation | `GET /api/v1/moderation/listing-report-appeals` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Listing report moderation | `GET /api/v1/moderation/listing-reports` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Listing report moderation | `GET /api/v1/moderation/listing-reports/access` | 401 anon + invalid JWT | — | Success | `g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (self-scoped / authenticated utility route) |
| Listing report moderation | `GET /api/v1/moderation/listing-reports/false-listing-signals` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Listing report moderation | `POST /api/v1/moderation/listing-report-appeals/{reportId}/decision` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Listing report moderation | `POST /api/v1/moderation/listing-reports/{id}/decision` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql` | None (live L3 + PG 18 RLS) |
| Listing reports | `GET /api/v1/listing-reports` | 401 anon + invalid JWT | — | Success | `g3-listing-report-review.sql`, `g3-listing-report-appeals.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Listing reports | `GET /api/v1/listing-reports/{reportId}/appeal` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-listing-report-appeals.sql` | None (live L3 + PG 18 RLS) |
| Listing reports | `POST /api/v1/listing-reports` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-listing-report-appeals.sql` | None (live L3 + PG 18 RLS) |
| Listing reports | `PUT /api/v1/listing-reports/{reportId}/appeal` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-listing-report-review.sql`, `g3-listing-report-appeals.sql` | None (live L3 + PG 18 RLS) |
| Local Demo Signing | `GET /api/v1/contracts/{id}/versions/{versionId}/demo-document/content` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` | None (live L3 + PG 18 RLS) |
| Local Demo Signing | `GET /api/v1/contracts/{id}/versions/{versionId}/demo-signing` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` | None (live L3 + PG 18 RLS) |
| Local Demo Signing | `GET /api/v1/demo-agreement-verification/{id}` | Public (200) | — | Success | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` | None (public route — role denial N/A, verified in L3) |
| Local Demo Signing | `POST /api/v1/contracts/{id}/versions/{versionId}/demo-document` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` | None (live L3 + PG 18 RLS) |
| Local Demo Signing | `POST /api/v1/contracts/{id}/versions/{versionId}/demo-signing/activate` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` | None (live L3 + PG 18 RLS) |
| Local Demo Signing | `POST /api/v1/contracts/{id}/versions/{versionId}/demo-signing/challenges` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` | None (live L3 + PG 18 RLS) |
| Local Demo Signing | `POST /api/v1/contracts/{id}/versions/{versionId}/demo-signing/confirm` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-contract-reviews.sql`, `g5-demo-tenancy.sql` | None (live L3 + PG 18 RLS) |
| Local identity simulation | `GET /api/v1/demo-identity/me` | 401 anon + invalid JWT | — | Success | `g3-simulated-identity-review.sql` | None (self-scoped / authenticated utility route) |
| Local identity simulation | `GET /api/v1/demo-identity/reviews` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-simulated-identity-review.sql` | None (live L3 + PG 18 RLS) |
| Local identity simulation | `POST /api/v1/demo-identity/me` | 401 anon + invalid JWT | — | Success · 400 invalid | `g3-simulated-identity-review.sql` | None (self-scoped / authenticated utility route) |
| Local identity simulation | `PUT /api/v1/demo-identity/reviews/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-simulated-identity-review.sql` | None (live L3 + PG 18 RLS) |
| Local ownership simulation | `GET /api/v1/demo-ownership/listings/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-simulated-ownership-review.sql` | None (live L3 + PG 18 RLS) |
| Local ownership simulation | `GET /api/v1/demo-ownership/reviews` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-simulated-ownership-review.sql` | None (live L3 + PG 18 RLS) |
| Local ownership simulation | `POST /api/v1/demo-ownership/listings/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-simulated-ownership-review.sql` | None (live L3 + PG 18 RLS) |
| Local ownership simulation | `PUT /api/v1/demo-ownership/reviews/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g3-simulated-ownership-review.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `GET /api/v1/maintenance` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `GET /api/v1/maintenance/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `GET /api/v1/maintenance/{id}/assignment` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `GET /api/v1/maintenance/{id}/photos` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `GET /api/v1/maintenance/{id}/photos/{photoId}/content` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `POST /api/v1/maintenance` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `POST /api/v1/maintenance/{id}/photos` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `POST /api/v1/maintenance/{id}/status` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Maintenance | `PUT /api/v1/maintenance/{id}/assignment` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-maintenance-requests.sql` | None (live L3 + PG 18 RLS) |
| Notifications | `GET /api/v1/notifications` | 401 anon + invalid JWT | — | Success | `g2b-notifications.sql`, `g2b-inbox-preferences.sql`, `g2b-mark-inbox-read.sql`, `g5-lease-expiry-reminders.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Notifications | `GET /api/v1/notifications/preferences` | 401 anon + invalid JWT | — | Success | `g2b-notifications.sql`, `g2b-inbox-preferences.sql`, `g2b-mark-inbox-read.sql`, `g5-lease-expiry-reminders.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Notifications | `POST /api/v1/notifications/{id}/read` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-notifications.sql`, `g2b-inbox-preferences.sql`, `g2b-mark-inbox-read.sql`, `g5-lease-expiry-reminders.sql` | None (live L3 + PG 18 RLS) |
| Notifications | `POST /api/v1/notifications/read-all` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2b-notifications.sql`, `g2b-inbox-preferences.sql`, `g2b-mark-inbox-read.sql`, `g5-lease-expiry-reminders.sql` | None (live L3 + PG 18 RLS) |
| Notifications | `PUT /api/v1/notifications/preferences` | 401 anon + invalid JWT | — | Success | `g2b-notifications.sql`, `g2b-inbox-preferences.sql`, `g2b-mark-inbox-read.sql`, `g5-lease-expiry-reminders.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Offers | `GET /api/v1/offers` | 401 anon + invalid JWT | — | Success | `g2a-offers.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Offers | `GET /api/v1/offers/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-offers.sql` | None (live L3 + PG 18 RLS) |
| Offers | `POST /api/v1/offers` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-offers.sql` | None (live L3 + PG 18 RLS) |
| Offers | `POST /api/v1/offers/{id}/{action}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-offers.sql` | None (live L3 + PG 18 RLS) |
| Offers | `POST /api/v1/offers/{id}/counter` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-offers.sql` | None (live L3 + PG 18 RLS) |
| Profiles | `GET /api/v1/profiles/me` | 401 anon + invalid JWT | — | Success | `g1-self-profile-provision.sql`, `g1-self-profile-editing.sql` | None (self-scoped / authenticated utility route) |
| Profiles | `PATCH /api/v1/profiles/me` | 401 anon + invalid JWT | — | Success | `g1-self-profile-provision.sql`, `g1-self-profile-editing.sql` | None (self-scoped / authenticated utility route) |
| Profiles | `PUT /api/v1/profiles/me` | 401 anon + invalid JWT | — | Success | `g1-self-profile-provision.sql`, `g1-self-profile-editing.sql` | None (self-scoped / authenticated utility route) |
| Properties | `GET /api/v1/properties` | Public (200) | Mocked public e2e | Success · 400 invalid | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (public route — role denial N/A, verified in L3) |
| Properties | `GET /api/v1/properties/{id}` | Public (200) | Mocked public e2e | Success | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (public route — role denial N/A, verified in L3) |
| Properties | `GET /api/v1/properties/drafts/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `GET /api/v1/properties/mine` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `GET /api/v1/properties/mine/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `GET /api/v1/properties/mine/{id}/discovery` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `GET /api/v1/properties/mine/{id}/specs` | 401 anon + invalid JWT | Mocked ES256 auth e2e | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `GET /api/v1/properties/mine/{propertyId}/photo-uploads/{uploadId}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `POST /api/v1/properties` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `POST /api/v1/properties/drafts/{id}/publish` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `POST /api/v1/properties/mine/{id}/archive` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `POST /api/v1/properties/mine/{id}/mark-rented` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `POST /api/v1/properties/mine/{propertyId}/photo-uploads` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `PUT /api/v1/properties/drafts/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `PUT /api/v1/properties/mine/{id}/discovery` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Properties | `PUT /api/v1/properties/mine/{id}/specs` | 401 anon + invalid JWT | Mocked ES256 auth e2e | Success · Outsider/role denied · 400 invalid | `g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql` | None (live L3 + PG 18 RLS) |
| Saved searches | `DELETE /api/v1/saved-searches/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-searches.sql`, `g6-saved-search-alerts.sql` | None (live L3 + PG 18 RLS) |
| Saved searches | `GET /api/v1/saved-searches` | 401 anon + invalid JWT | — | Success | `g6-saved-searches.sql`, `g6-saved-search-alerts.sql` | Self-scoped route; cross-account isolation verified in L4 SQL RLS |
| Saved searches | `PUT /api/v1/saved-searches/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-searches.sql`, `g6-saved-search-alerts.sql` | None (live L3 + PG 18 RLS) |
| Saved searches | `PUT /api/v1/saved-searches/{id}/alerts` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g6-saved-searches.sql`, `g6-saved-search-alerts.sql` | None (live L3 + PG 18 RLS) |
| Simulated deposit ledger | `GET /api/v1/deposit-ledger/{contractId}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-deposit-ledger.sql` | None (live L3 + PG 18 RLS) |
| Simulated deposit ledger | `POST /api/v1/deposit-ledger/{contractId}/events` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-deposit-ledger.sql` | None (live L3 + PG 18 RLS) |
| Simulated rent ledger | `GET /api/v1/rent-ledger` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-rent-ledger.sql` | None (live L3 + PG 18 RLS) |
| Simulated rent ledger | `GET /api/v1/rent-ledger/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-rent-ledger.sql` | None (live L3 + PG 18 RLS) |
| Simulated rent ledger | `POST /api/v1/rent-ledger` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-rent-ledger.sql` | None (live L3 + PG 18 RLS) |
| Simulated rent ledger | `POST /api/v1/rent-ledger/{id}/reconcile` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-rent-ledger.sql` | None (live L3 + PG 18 RLS) |
| Simulated rent ledger | `POST /api/v1/rent-ledger/{id}/simulate-cliq` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-rent-ledger.sql` | None (live L3 + PG 18 RLS) |
| Simulated rent ledger | `POST /api/v1/rent-ledger/{id}/simulate-payment` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g5-simulated-rent-ledger.sql` | None (live L3 + PG 18 RLS) |
| Viewings | `GET /api/v1/viewings/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-viewings.sql`, `g2b-viewing-reminders.sql` | None (live L3 + PG 18 RLS) |
| Viewings | `GET /api/v1/viewings/conversation/{id}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-viewings.sql`, `g2b-viewing-reminders.sql` | None (live L3 + PG 18 RLS) |
| Viewings | `POST /api/v1/viewings` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-viewings.sql`, `g2b-viewing-reminders.sql` | None (live L3 + PG 18 RLS) |
| Viewings | `POST /api/v1/viewings/{id}/{action}` | 401 anon + invalid JWT | — | Success · Outsider/role denied | `g2a-viewings.sql`, `g2b-viewing-reminders.sql` | None (live L3 + PG 18 RLS) |
