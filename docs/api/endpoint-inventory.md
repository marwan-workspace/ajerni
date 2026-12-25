# HTTP endpoint inventory

Rebuild from the repository root with `node docs/api/inventory.mjs`. Run with `--check` to detect drift. The [OpenAPI contract](openapi.json) supplies the routes, inputs and response declarations. Links open the corresponding controller source.

## Scope and checks

- 143 operations across 113 paths and 24 groups.
- 136 operations declare bearer authentication and have a matching direct Supabase guard. 136 document a 401 response. The remaining 7 routes require no bearer token in the contract.
- 60 of 60 authenticated GET handlers declare a no-store header. A dash in the cache column means no direct no-store decorator was found.
- 21 operations declare a required Idempotency-Key header. Actual replay behavior requires separate database or integration tests.
- 0 operations have a success status without a declared payload schema, excluding 204 responses.

The [authentication test](../../backend/test/auth-boundaries.e2e-spec.ts) sends requests without credentials to private handlers in an isolated application. The [health tests](../../backend/test/health.e2e-spec.ts) simulate dependency failures. These checks do not establish successful business flows, role permissions or cross-account isolation. Consult the [permission matrix](../database/rls-policy-matrix.md) and [testing guide](../testing/README.md) for those separate checks.

## Routes without a bearer token

- `GET /api/v1/agreement-verification/{id}`
- `GET /api/v1/health`
- `GET /api/v1/health/ready`
- `GET /api/v1/properties`
- `GET /api/v1/properties/{id}`
- `GET /api/v1/properties/{propertyId}/photos`
- `GET /api/v1/properties/{propertyId}/photos/{photoId}/content`

Public listing reads are limited to published projections. The simulation verifier requires the local signing configuration. Its HTML supports digest comparison, while agreement downloads require participant access. The health endpoints report process and public data API state separately.

## Reading the tables

The input column lists the JSON body type and query names. An asterisk marks a required query parameter. Braces in paths indicate path parameters. The key column marks the required idempotency header. Error codes include globally declared responses and do not imply every status is reachable for every operation.

### Agreement signing (simulation)

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/agreement-verification/{id}`<br>[SimulatedDocumentVerificationController_verify](../../backend/src/contracts/simulated-document.controller.ts) | Public | — | — | 200 `text/html` | 400, 404, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/versions/{versionId}/document`<br>[SimulatedDocumentController_issue](../../backend/src/contracts/simulated-document.controller.ts) | Bearer | `FrozenVersionDigestDto` | — | 201 `SimulatedDocumentDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/contracts/{id}/versions/{versionId}/document/content`<br>[SimulatedDocumentController_read](../../backend/src/contracts/simulated-document.controller.ts) | Bearer | — | — | 200 `application/pdf` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/contracts/{id}/versions/{versionId}/signing`<br>[SimulatedSigningController_status](../../backend/src/contracts/simulated-signing.controller.ts) | Bearer | — | — | 200 `SimulatedSigningStatusDto` | 400, 401, 404, 409, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/versions/{versionId}/signing/activate`<br>[SimulatedSigningController_activate](../../backend/src/contracts/simulated-signing.controller.ts) | Bearer | `FrozenVersionDigestDto` | — | 204 no body | 400, 401, 403, 404, 409, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/versions/{versionId}/signing/challenges`<br>[SimulatedSigningController_issue](../../backend/src/contracts/simulated-signing.controller.ts) | Bearer | `FrozenVersionDigestDto` | — | 201 `SimulatedSigningChallengeDto` | 400, 401, 403, 404, 409, 429, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/versions/{versionId}/signing/confirm`<br>[SimulatedSigningController_confirm](../../backend/src/contracts/simulated-signing.controller.ts) | Bearer | `ConfirmSimulatedSignatureDto` | — | 200 `SimulatedSigningStatusDto` | 400, 401, 404, 409, 500, 503 | no-store |

### Amman apartment asking prices

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/valuation/areas`<br>[ValuationController_areas](../../backend/src/valuation/valuation.controller.ts) | Bearer | — | — | 200 `MarketArea[]` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/valuation/estimate`<br>[ValuationController_estimate](../../backend/src/valuation/valuation.controller.ts) | Bearer | `MarketInput` | — | 200 `Estimate` | 400, 401, 404, 500, 503 | no-store |

### Contracts

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/contracts`<br>[ContractsController_list](../../backend/src/contracts/contracts.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `ContractPageDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/contracts/from-offer`<br>[ContractsController_draft](../../backend/src/contracts/contracts.controller.ts) | Bearer | `DraftFromOfferDto` | — | 201 `ContractDetailDto` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/contracts/{id}`<br>[ContractsController_find](../../backend/src/contracts/contracts.controller.ts) | Bearer | — | — | 200 `ContractDetailDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/contracts/{id}/property-history`<br>[ContractsController_propertyHistory](../../backend/src/contracts/contracts.controller.ts) | Bearer | — | — | 200 `PropertyHistoryDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/contracts/{id}/renewal`<br>[ContractsController_renewal](../../backend/src/contracts/contracts.controller.ts) | Bearer | — | — | 200 `LeaseRenewalStateDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/renewal`<br>[ContractsController_proposeRenewal](../../backend/src/contracts/contracts.controller.ts) | Bearer | `ProposeLeaseRenewalDto` | Yes | 201 `LeaseRenewalReceiptDto` | 400, 401, 404, 409, 500, 503 | no-store |
| PUT | `/api/v1/contracts/{id}/renewal/{proposal}`<br>[ContractsController_respondToRenewal](../../backend/src/contracts/contracts.controller.ts) | Bearer | `RespondToLeaseRenewalDto` | — | 204 no body | 400, 401, 404, 409, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/renewal/{proposal}/renewal-draft`<br>[ContractsController_prepareRenewal](../../backend/src/contracts/contracts.controller.ts) | Bearer | — | — | 201 `LeaseRenewalReceiptDto` | 400, 401, 404, 409, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/versions`<br>[ContractsController_proposeVersion](../../backend/src/contracts/contracts.controller.ts) | Bearer | `ProposeContractVersionDto` | Yes | 201 `ContractVersionDto` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/contracts/{id}/versions/{versionId}/reviews`<br>[ContractReviewsController_list](../../backend/src/contracts/contract-reviews.controller.ts) | Bearer | — | — | 200 `VersionReviewsDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/contracts/{id}/versions/{versionId}/reviews`<br>[ContractReviewsController_record](../../backend/src/contracts/contract-reviews.controller.ts) | Bearer | `RecordVersionReviewDto` | — | 201 `VersionReviewDto` | 400, 401, 404, 409, 500, 503 | — |

### Conversation reports

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/conversation-reports`<br>[ConversationReportsController_list](../../backend/src/conversation-reports/conversation-reports.controller.ts) | Bearer | `limit`, `cursor`, `status` | — | 200 `ConversationReportPage` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/conversation-reports`<br>[ConversationReportsController_submit](../../backend/src/conversation-reports/conversation-reports.controller.ts) | Bearer | `SubmitConversationReportDto` | Yes | 201 `ConversationReportReceipt` | 400, 401, 404, 500, 503 | — |
| GET | `/api/v1/conversation-reports/queue`<br>[ConversationReportsController_queue](../../backend/src/conversation-reports/conversation-reports.controller.ts) | Bearer | `limit`, `cursor`, `status` | — | 200 `ConversationReportPage` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/conversation-reports/queue/{id}`<br>[ConversationReportsController_decide](../../backend/src/conversation-reports/conversation-reports.controller.ts) | Bearer | `DecideConversationReportDto` | — | 204 no body | 400, 401, 404, 500, 503 | — |
| GET | `/api/v1/conversation-reports/review-access`<br>[ConversationReportsController_access](../../backend/src/conversation-reports/conversation-reports.controller.ts) | Bearer | — | — | 200 `ConversationReportAccess` | 400, 401, 404, 500, 503 | no-store |

### Conversations

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/conversations`<br>[MessagingController_list](../../backend/src/messaging/messaging.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `ConversationPageDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/conversations`<br>[MessagingController_open](../../backend/src/messaging/messaging.controller.ts) | Bearer | `OpenConversationDto` | — | 201 `ConversationDto` | 400, 401, 403, 404, 500, 503 | — |
| GET | `/api/v1/conversations/{id}`<br>[MessagingController_find](../../backend/src/messaging/messaging.controller.ts) | Bearer | — | — | 200 `ConversationDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/conversations/{id}/messages`<br>[MessagingController_listMessages](../../backend/src/messaging/messaging.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `MessagePageDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/conversations/{id}/messages`<br>[MessagingController_send](../../backend/src/messaging/messaging.controller.ts) | Bearer | `SendMessageDto` | Yes | 201 `MessageDto` | 400, 401, 404, 409, 429, 500, 503 | — |

### Favorites

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/favorites`<br>[PropertyFavoritesController_list](../../backend/src/properties/property-favorites.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `PropertyPage` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/favorites/collections`<br>[PropertyFavoritesController_collections](../../backend/src/properties/property-favorites.controller.ts) | Bearer | `propertyId` | — | 200 `FavoriteCollections` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/favorites/collections/{id}`<br>[PropertyFavoritesController_saveCollection](../../backend/src/properties/property-favorites.controller.ts) | Bearer | `FavoriteCollectionName` | — | 204 no body | 400, 401, 404, 500, 503 | — |
| DELETE | `/api/v1/favorites/collections/{id}`<br>[PropertyFavoritesController_deleteCollection](../../backend/src/properties/property-favorites.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | — |
| GET | `/api/v1/favorites/collections/{id}/listings`<br>[PropertyFavoritesController_collectionListings](../../backend/src/properties/property-favorites.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `PropertyPage` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/favorites/collections/{id}/listings/{propertyId}`<br>[PropertyFavoritesController_addToCollection](../../backend/src/properties/property-favorites.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | — |
| DELETE | `/api/v1/favorites/collections/{id}/listings/{propertyId}`<br>[PropertyFavoritesController_removeFromCollection](../../backend/src/properties/property-favorites.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | — |
| PUT | `/api/v1/favorites/{id}`<br>[PropertyFavoritesController_save](../../backend/src/properties/property-favorites.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | — |
| DELETE | `/api/v1/favorites/{id}`<br>[PropertyFavoritesController_remove](../../backend/src/properties/property-favorites.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | — |

### Fictional source lookup

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| POST | `/api/v1/sample-copilot/lookup`<br>[SimulatedCopilotController_lookup](../../backend/src/legal-copilot/simulated-copilot.controller.ts) | Bearer | `QuestionDto` | — | 200 `LookupDto` | 400, 401, 404, 500, 503 | no-store |

### Health

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/health`<br>[HealthController_check](../../backend/src/health/health.controller.ts) | Public | — | — | 200 `Liveness` | 400, 404, 500, 503 | no-store |
| GET | `/api/v1/health/ready`<br>[HealthController_ready](../../backend/src/health/health.controller.ts) | Public | — | — | 200 `Readiness` | 400, 404, 500, 503 | no-store |

### Inspections

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/inspections`<br>[InspectionsController_list](../../backend/src/inspections/inspections.controller.ts) | Bearer | `limit`, `cursor`, `contractId`* | — | 200 `InspectionPageDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/inspections`<br>[InspectionsController_submit](../../backend/src/inspections/inspections.controller.ts) | Bearer | `SubmitInspectionDto` | Yes | 201 `InspectionDetailDto` | 400, 401, 404, 409, 500, 503 | — |
| GET | `/api/v1/inspections/{id}`<br>[InspectionsController_find](../../backend/src/inspections/inspections.controller.ts) | Bearer | — | — | 200 `InspectionDetailDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/inspections/{id}/evidence-uploads`<br>[InspectionEvidenceController_reserve](../../backend/src/inspections/inspection-evidence.controller.ts) | Bearer | `ReserveEvidenceUploadDto` | Yes | 201 `EvidenceUploadReceiptDto` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/inspections/{id}/evidence-uploads/{uploadId}`<br>[InspectionEvidenceController_getReceipt](../../backend/src/inspections/inspection-evidence.controller.ts) | Bearer | — | — | 200 `EvidenceUploadReceiptDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/inspections/{id}/photos`<br>[InspectionPhotosController_list](../../backend/src/inspections/inspection-photos.controller.ts) | Bearer | — | — | 200 `InspectionPhotosDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/inspections/{id}/photos/{photoId}/content`<br>[InspectionPhotosController_read](../../backend/src/inspections/inspection-photos.controller.ts) | Bearer | — | — | 200 `image/webp` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/inspections/{id}/photos/{photoId}/finalize`<br>[InspectionPhotosController_finish](../../backend/src/inspections/inspection-photos.controller.ts) | Bearer | — | — | 200 `EvidenceUploadReceiptDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/inspections/{id}/review`<br>[InspectionsController_review](../../backend/src/inspections/inspections.controller.ts) | Bearer | — | — | 200 `InspectionReviewDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/inspections/{id}/review`<br>[InspectionsController_respond](../../backend/src/inspections/inspections.controller.ts) | Bearer | `RespondToInspectionDto` | — | 200 `InspectionReviewDto` | 400, 401, 404, 409, 500, 503 | no-store |

### Jordan rental information pilot

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| POST | `/api/v1/legal-copilot/ask`<br>[RentalCopilotController_ask](../../backend/src/legal-copilot/rental-copilot.controller.ts) | Bearer | `RentalQuestion` | — | 200 `RentalAnswer` | 400, 401, 404, 500, 503 | no-store |

### Listing photos

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/properties/mine/{propertyId}/photos`<br>[OwnerListingGalleryController_list](../../backend/src/properties/listing-gallery.controller.ts) | Bearer | — | — | 200 `ListingGalleryDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/properties/mine/{propertyId}/photos/order`<br>[OwnerListingGalleryController_order](../../backend/src/properties/listing-gallery.controller.ts) | Bearer | `ListingPhotoOrderDto` | — | 204 no body | 400, 401, 404, 500, 503 | — |
| DELETE | `/api/v1/properties/mine/{propertyId}/photos/{photoId}`<br>[OwnerListingGalleryController_delete](../../backend/src/properties/listing-gallery.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | — |
| PUT | `/api/v1/properties/mine/{propertyId}/photos/{photoId}/caption`<br>[OwnerListingGalleryController_caption](../../backend/src/properties/listing-gallery.controller.ts) | Bearer | `ListingPhotoCaptionDto` | — | 204 no body | 400, 401, 404, 500, 503 | — |
| GET | `/api/v1/properties/mine/{propertyId}/photos/{photoId}/content`<br>[OwnerListingGalleryController_photo](../../backend/src/properties/listing-gallery.controller.ts) | Bearer | — | — | 200 `image/webp` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/properties/mine/{propertyId}/photos/{uploadId}/finalize`<br>[OwnerListingGalleryController_finalize](../../backend/src/properties/listing-gallery.controller.ts) | Bearer | — | — | 200 `ListingPhotoDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/properties/{propertyId}/photos`<br>[PublicListingGalleryController_list](../../backend/src/properties/listing-gallery.controller.ts) | Public | — | — | 200 `ListingGalleryDto` | 400, 404, 500, 503 | no-store |
| GET | `/api/v1/properties/{propertyId}/photos/{photoId}/content`<br>[PublicListingGalleryController_photo](../../backend/src/properties/listing-gallery.controller.ts) | Public | — | — | 200 `image/webp` | 400, 404, 500, 503 | no-store |

### Listing report moderation

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/moderation/listing-report-appeals`<br>[ListingReportAppealModerationController_queue](../../backend/src/listing-reports/listing-report-appeals.controller.ts) | Bearer | `limit`, `cursor`, `status` | — | 200 `ListingReportAppealQueuePageDto` | 400, 401, 403, 404, 500, 503 | no-store |
| POST | `/api/v1/moderation/listing-report-appeals/{reportId}/decision`<br>[ListingReportAppealModerationController_decide](../../backend/src/listing-reports/listing-report-appeals.controller.ts) | Bearer | `DecideListingReportAppealDto` | — | 204 no body | 400, 401, 403, 404, 409, 500, 503 | — |
| GET | `/api/v1/moderation/listing-reports`<br>[ListingReportModerationController_queue](../../backend/src/listing-reports/listing-reports.controller.ts) | Bearer | `limit`, `cursor`, `status` | — | 200 `ListingReportQueuePageDto` | 400, 401, 403, 404, 500, 503 | no-store |
| GET | `/api/v1/moderation/listing-reports/access`<br>[ListingReportModerationController_access](../../backend/src/listing-reports/listing-reports.controller.ts) | Bearer | — | — | 200 `ListingModerationAccessDto` | 400, 401, 403, 404, 500, 503 | no-store |
| GET | `/api/v1/moderation/listing-reports/false-listing-signals`<br>[ListingReportModerationController_falseListingSignals](../../backend/src/listing-reports/listing-reports.controller.ts) | Bearer | `include` | — | 200 `FalseListingSignalsDto` | 400, 401, 403, 404, 500, 503 | no-store |
| POST | `/api/v1/moderation/listing-reports/{id}/decision`<br>[ListingReportModerationController_decide](../../backend/src/listing-reports/listing-reports.controller.ts) | Bearer | `ReviewListingReportDto` | — | 204 no body | 400, 401, 403, 404, 409, 500, 503 | — |

### Listing reports

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/listing-reports`<br>[ListingReportsController_listMine](../../backend/src/listing-reports/listing-reports.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `ListingReportPageDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/listing-reports`<br>[ListingReportsController_submit](../../backend/src/listing-reports/listing-reports.controller.ts) | Bearer | `SubmitListingReportDto` | Yes | 201 `ListingReportDto` | 400, 401, 403, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/listing-reports/{reportId}/appeal`<br>[ListingReportAppealsController_findMine](../../backend/src/listing-reports/listing-report-appeals.controller.ts) | Bearer | — | — | 200 `ListingReportAppealDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/listing-reports/{reportId}/appeal`<br>[ListingReportAppealsController_submit](../../backend/src/listing-reports/listing-report-appeals.controller.ts) | Bearer | `SubmitListingReportAppealDto` | — | 200 `ListingReportAppealDto` | 400, 401, 404, 409, 500, 503 | no-store |

### Local identity simulation

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/identity-checks/me`<br>[SimulatedIdentityController_status](../../backend/src/profiles/simulated-identity.controller.ts) | Bearer | — | — | 200 `SimulatedIdentityStateDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/identity-checks/me`<br>[SimulatedIdentityController_submit](../../backend/src/profiles/simulated-identity.controller.ts) | Bearer | `SubmitSimulatedIdentityDto` | — | 201 `SimulatedIdentityCaseDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/identity-checks/reviews`<br>[SimulatedIdentityController_queue](../../backend/src/profiles/simulated-identity.controller.ts) | Bearer | — | — | 200 `SimulatedIdentityQueueDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/identity-checks/reviews/{id}`<br>[SimulatedIdentityController_decision](../../backend/src/profiles/simulated-identity.controller.ts) | Bearer | `DecideSimulatedIdentityDto` | — | 200 `SimulatedIdentityCaseDto` | 400, 401, 404, 500, 503 | no-store |

### Local ownership simulation

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/ownership-checks/listings/{id}`<br>[SimulatedOwnershipController_status](../../backend/src/properties/simulated-ownership.controller.ts) | Bearer | — | — | 200 `SimulatedOwnershipStateDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/ownership-checks/listings/{id}`<br>[SimulatedOwnershipController_submit](../../backend/src/properties/simulated-ownership.controller.ts) | Bearer | `SubmitSimulatedOwnershipDto` | — | 201 `SimulatedOwnershipCaseDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/ownership-checks/reviews`<br>[SimulatedOwnershipController_queue](../../backend/src/properties/simulated-ownership.controller.ts) | Bearer | — | — | 200 `SimulatedOwnershipQueueDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/ownership-checks/reviews/{id}`<br>[SimulatedOwnershipController_decision](../../backend/src/properties/simulated-ownership.controller.ts) | Bearer | `DecideSimulatedOwnershipDto` | — | 200 `SimulatedOwnershipCaseDto` | 400, 401, 404, 500, 503 | no-store |

### Maintenance

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/maintenance`<br>[MaintenanceController_list](../../backend/src/maintenance/maintenance.controller.ts) | Bearer | `limit`, `cursor`, `contractId`* | — | 200 `MaintenancePage` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/maintenance`<br>[MaintenanceController_submit](../../backend/src/maintenance/maintenance.controller.ts) | Bearer | `SubmitMaintenance` | Yes | 201 `MaintenanceDetail` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/maintenance/{id}`<br>[MaintenanceController_find](../../backend/src/maintenance/maintenance.controller.ts) | Bearer | — | — | 200 `MaintenanceDetail` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/maintenance/{id}/assignment`<br>[MaintenanceAssignmentController_read](../../backend/src/maintenance/maintenance-assignment.controller.ts) | Bearer | `before` | — | 200 `MaintenanceAssignmentDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/maintenance/{id}/assignment`<br>[MaintenanceAssignmentController_assign](../../backend/src/maintenance/maintenance-assignment.controller.ts) | Bearer | `SetMaintenanceAssignmentDto` | Yes | 200 `MaintenanceAssignmentDto` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/maintenance/{id}/photos`<br>[MaintenancePhotosController_list](../../backend/src/maintenance/maintenance-photos.controller.ts) | Bearer | — | — | 200 `MaintenancePhotosDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/maintenance/{id}/photos`<br>[MaintenancePhotosController_add](../../backend/src/maintenance/maintenance-photos.controller.ts) | Bearer | `AddMaintenancePhotoDto` | Yes | 201 `MaintenancePhotoIdDto` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/maintenance/{id}/photos/{photoId}/content`<br>[MaintenancePhotosController_read](../../backend/src/maintenance/maintenance-photos.controller.ts) | Bearer | — | — | 200 `image/webp` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/maintenance/{id}/status`<br>[MaintenanceController_advance](../../backend/src/maintenance/maintenance.controller.ts) | Bearer | `AdvanceMaintenance` | Yes | 200 `MaintenanceDetail` | 400, 401, 404, 409, 500, 503 | no-store |

### Notifications

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/notifications`<br>[NotificationsController_list](../../backend/src/notifications/notifications.controller.ts) | Bearer | `limit`, `cursor`, `unread` | — | 200 `NotificationPageDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/notifications/devices/{installationId}`<br>[NotificationsController_registerDevice](../../backend/src/notifications/notifications.controller.ts) | Bearer | `InboxDeviceDto` | — | 204 no body | 400, 401, 404, 409, 500, 503 | no-store |
| DELETE | `/api/v1/notifications/devices/{installationId}`<br>[NotificationsController_removeDevice](../../backend/src/notifications/notifications.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/notifications/preferences`<br>[NotificationsController_preferences](../../backend/src/notifications/notifications.controller.ts) | Bearer | — | — | 200 `NotificationPreferencesDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/notifications/preferences`<br>[NotificationsController_savePreferences](../../backend/src/notifications/notifications.controller.ts) | Bearer | `SaveNotificationPreferencesDto` | — | 200 `NotificationPreferencesDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/notifications/read-all`<br>[NotificationsController_markAllRead](../../backend/src/notifications/notifications.controller.ts) | Bearer | `ReadNotificationsDto` | — | 204 no body | 400, 401, 404, 500, 503 | — |
| POST | `/api/v1/notifications/{id}/read`<br>[NotificationsController_markRead](../../backend/src/notifications/notifications.controller.ts) | Bearer | — | — | 200 `NotificationAcknowledgementDto` | 400, 401, 404, 500, 503 | — |

### Offers

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/offers`<br>[OffersController_list](../../backend/src/offers/offers.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `OfferPageDto` | 400, 401, 403, 404, 500, 503 | no-store |
| POST | `/api/v1/offers`<br>[OffersController_create](../../backend/src/offers/offers.controller.ts) | Bearer | `CreateOfferDto` | Yes | 201 `OfferCommandDto` | 400, 401, 403, 404, 409, 500, 503 | — |
| GET | `/api/v1/offers/{id}`<br>[OffersController_find](../../backend/src/offers/offers.controller.ts) | Bearer | — | — | 200 `OfferDetailDto` | 400, 401, 403, 404, 500, 503 | no-store |
| POST | `/api/v1/offers/{id}/counter`<br>[OffersController_counter](../../backend/src/offers/offers.controller.ts) | Bearer | `CounterOfferDto` | Yes | 200 `OfferCommandDto` | 400, 401, 403, 404, 409, 500, 503 | — |
| POST | `/api/v1/offers/{id}/{action}`<br>[OffersController_decide](../../backend/src/offers/offers.controller.ts) | Bearer | `DecideOfferDto` | Yes | 200 `OfferCommandDto` | 400, 401, 403, 404, 409, 500, 503 | — |

### Profiles

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/profiles/me`<br>[ProfilesController_getMe](../../backend/src/profiles/profiles.controller.ts) | Bearer | — | — | 200 `ProfileMeResponse` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/profiles/me`<br>[ProfilesController_provision](../../backend/src/profiles/profiles.controller.ts) | Bearer | `ProvisionProfileDto` | — | 200 `ProfileMeResponse` | 400, 401, 403, 404, 409, 500, 503 | no-store |
| PATCH | `/api/v1/profiles/me`<br>[ProfilesController_rename](../../backend/src/profiles/profiles.controller.ts) | Bearer | `RenameProfileDto` | — | 200 `ProfileMeResponse` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/profiles/me/details`<br>[ProfilesController_details](../../backend/src/profiles/profiles.controller.ts) | Bearer | — | — | 200 `ProfileDetailsDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/profiles/me/details`<br>[ProfilesController_saveDetails](../../backend/src/profiles/profiles.controller.ts) | Bearer | `ProfileDetailsDto` | — | 200 `ProfileDetailsDto` | 400, 401, 404, 409, 500, 503 | no-store |
| PUT | `/api/v1/profiles/me/picture`<br>[ProfilesController_savePicture](../../backend/src/profiles/profiles.controller.ts) | Bearer | `AddMaintenancePhotoDto` | — | 200 `ProfileMeResponse` | 400, 401, 404, 500, 503 | no-store |
| DELETE | `/api/v1/profiles/me/picture`<br>[ProfilesController_removePicture](../../backend/src/profiles/profiles.controller.ts) | Bearer | — | — | 200 `ProfileMeResponse` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/profiles/{id}/picture`<br>[ProfilesController_picture](../../backend/src/profiles/profiles.controller.ts) | Bearer | — | — | 200 `image/webp` | 400, 401, 404, 500, 503 | no-store |

### Properties

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/properties`<br>[PropertiesController_list](../../backend/src/properties/properties.controller.ts) | Public | `limit`, `cursor`, `city`, `purpose`, `minPriceJod`, `maxPriceJod`, `minBedrooms`, `minBathrooms`, `minAreaSqm`, `maxAreaSqm`, `propertyType`, `neighborhood`, `amenities`, `centerLatitudeE2`, `centerLongitudeE2`, `radiusKm` | — | 200 `PropertyPage` | 400, 404, 500, 503 | no-store |
| POST | `/api/v1/properties`<br>[PropertiesController_createDraft](../../backend/src/properties/properties.controller.ts) | Bearer | `SavePropertyDraft` | — | 201 `PropertyDraft` | 400, 401, 403, 404, 500, 503 | — |
| GET | `/api/v1/properties/deals/{id}`<br>[PropertiesController_dealHome](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 200 `DealHome` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/properties/drafts/{id}`<br>[PropertiesController_findDraft](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 200 `PropertyDraft` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/properties/drafts/{id}`<br>[PropertiesController_replaceDraft](../../backend/src/properties/properties.controller.ts) | Bearer | `SavePropertyDraft` | — | 200 `PropertyDraft` | 400, 401, 403, 404, 500, 503 | — |
| POST | `/api/v1/properties/drafts/{id}/publish`<br>[PropertiesController_publish](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 403, 404, 500, 503 | — |
| GET | `/api/v1/properties/mine`<br>[PropertiesController_ownedList](../../backend/src/properties/properties.controller.ts) | Bearer | `limit`, `cursor`, `status` | — | 200 `OwnedPropertyPage` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/properties/mine/{id}`<br>[PropertiesController_ownedDetail](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 200 `OwnedProperty` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/properties/mine/{id}/archive`<br>[PropertiesController_archive](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 409, 500, 503 | — |
| GET | `/api/v1/properties/mine/{id}/discovery`<br>[PropertiesController_ownedDiscovery](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 200 `OwnedListingDiscovery` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/properties/mine/{id}/discovery`<br>[PropertiesController_updateDiscovery](../../backend/src/properties/properties.controller.ts) | Bearer | `OwnedListingDiscovery` | — | 204 no body | 400, 401, 404, 500, 503 | — |
| POST | `/api/v1/properties/mine/{id}/mark-rented`<br>[PropertiesController_markRented](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 403, 404, 409, 500, 503 | — |
| GET | `/api/v1/properties/mine/{id}/specs`<br>[PropertiesController_ownedSpecs](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 200 `OwnedListingSpecs` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/properties/mine/{id}/specs`<br>[PropertiesController_updateSpecs](../../backend/src/properties/properties.controller.ts) | Bearer | `OwnedListingSpecs` | — | 204 no body | 400, 401, 404, 500, 503 | — |
| POST | `/api/v1/properties/mine/{id}/unarchive`<br>[PropertiesController_unarchive](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 409, 500, 503 | — |
| POST | `/api/v1/properties/mine/{id}/unpublish`<br>[PropertiesController_unpublish](../../backend/src/properties/properties.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 409, 500, 503 | — |
| POST | `/api/v1/properties/mine/{propertyId}/photo-uploads`<br>[ListingPhotosController_reserve](../../backend/src/properties/listing-photos.controller.ts) | Bearer | `ReserveListingPhotoDto` | Yes | 201 `ListingPhotoReceiptDto` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/properties/mine/{propertyId}/photo-uploads/{uploadId}`<br>[ListingPhotosController_getReceipt](../../backend/src/properties/listing-photos.controller.ts) | Bearer | — | — | 200 `ListingPhotoReceiptDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/properties/{id}`<br>[PropertiesController_find](../../backend/src/properties/properties.controller.ts) | Public | — | — | 200 `PublicProperty` | 400, 404, 500, 503 | no-store |

### Saved searches

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/saved-searches`<br>[SavedSearchesController_list](../../backend/src/saved-searches/saved-searches.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `SavedSearchPageDto` | 400, 401, 404, 500, 503 | no-store |
| PUT | `/api/v1/saved-searches/{id}`<br>[SavedSearchesController_save](../../backend/src/saved-searches/saved-searches.controller.ts) | Bearer | `SaveSearchDto` | — | 204 no body | 400, 401, 403, 404, 500, 503 | — |
| DELETE | `/api/v1/saved-searches/{id}`<br>[SavedSearchesController_remove](../../backend/src/saved-searches/saved-searches.controller.ts) | Bearer | — | — | 204 no body | 400, 401, 404, 500, 503 | — |
| PUT | `/api/v1/saved-searches/{id}/alerts`<br>[SavedSearchesController_setAlerts](../../backend/src/saved-searches/saved-searches.controller.ts) | Bearer | `SetSavedSearchAlertsDto` | — | 204 no body | 400, 401, 404, 500, 503 | — |

### Simulated deposit ledger

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/deposit-ledger/{contractId}`<br>[DepositLedgerController_read](../../backend/src/rent-ledger/deposit-ledger.controller.ts) | Bearer | `before` | — | 200 `DepositLedgerDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/deposit-ledger/{contractId}/events`<br>[DepositLedgerController_record](../../backend/src/rent-ledger/deposit-ledger.controller.ts) | Bearer | `RecordDepositDto` | Yes | 200 `DepositLedgerDto` | 400, 401, 404, 409, 500, 503 | no-store |

### Simulated rent ledger

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GET | `/api/v1/rent-ledger`<br>[RentLedgerController_list](../../backend/src/rent-ledger/rent-ledger.controller.ts) | Bearer | `limit`, `cursor`, `contractId`* | — | 200 `RentLedgerPage` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/rent-ledger`<br>[RentLedgerController_create](../../backend/src/rent-ledger/rent-ledger.controller.ts) | Bearer | `CreateRentCharge` | Yes | 201 `RentCharge` | 400, 401, 404, 409, 500, 503 | no-store |
| GET | `/api/v1/rent-ledger/{id}`<br>[RentLedgerController_find](../../backend/src/rent-ledger/rent-ledger.controller.ts) | Bearer | — | — | 200 `RentCharge` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/rent-ledger/{id}/reconcile`<br>[RentLedgerController_reconcile](../../backend/src/rent-ledger/rent-ledger.controller.ts) | Bearer | — | Yes | 200 `RentCharge` | 400, 401, 404, 409, 500, 503 | no-store |
| POST | `/api/v1/rent-ledger/{id}/simulate-cliq`<br>[RentLedgerController_simulateCliq](../../backend/src/rent-ledger/rent-ledger.controller.ts) | Bearer | — | Yes | 200 `RentCharge` | 400, 401, 404, 409, 500, 503 | no-store |
| POST | `/api/v1/rent-ledger/{id}/simulate-payment`<br>[RentLedgerController_simulate](../../backend/src/rent-ledger/rent-ledger.controller.ts) | Bearer | — | Yes | 200 `RentCharge` | 400, 401, 404, 409, 500, 503 | no-store |

### Viewings

| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| POST | `/api/v1/viewings`<br>[ViewingsController_request](../../backend/src/viewings/viewings.controller.ts) | Bearer | `RequestViewingDto` | Yes | 201 `ViewingDto` | 400, 401, 403, 404, 409, 500, 503 | — |
| GET | `/api/v1/viewings/conversation/{id}`<br>[ViewingsController_list](../../backend/src/viewings/viewings.controller.ts) | Bearer | `limit`, `cursor` | — | 200 `ViewingPageDto` | 400, 401, 404, 500, 503 | no-store |
| GET | `/api/v1/viewings/{id}`<br>[ViewingsController_find](../../backend/src/viewings/viewings.controller.ts) | Bearer | — | — | 200 `ViewingDto` | 400, 401, 404, 500, 503 | no-store |
| POST | `/api/v1/viewings/{id}/{action}`<br>[ViewingsController_decide](../../backend/src/viewings/viewings.controller.ts) | Bearer | — | — | 200 `ViewingDto` | 400, 401, 403, 404, 409, 500, 503 | — |
