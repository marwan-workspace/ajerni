# Naming across the connected application

Follow identifiers through the layers before renaming them. The customer
label can differ from a persisted name. Keep public routes, wire keys, Dart
decoders, generated schemas and stored data compatible.

| Concept | Flutter | NestJS | PostgreSQL |
|---|---|---|---|
| Account | ConnectedAccountRepository | profiles | profiles |
| Property listing | PublicListingsRepository | properties | properties |
| Listing photos | ListingGalleryRepository | properties | listing_photo_uploads, listing_photos |
| Rental offer | RentalOffersRepository | offers | rental_offers, offer_revisions |
| Agreement | ContractReviewRepository | contracts | contracts, contract_versions |
| Property History | PropertyHistoryScreen | contracts | Participant-scoped projection over rental records |
| False Listings Detection | FalseListingSignalsScreen | listing-reports | Staff-only exact-photo comparison |

## Code and files

- Use lower_snake_case for Dart files. Name widget tests after behaviour
  rather than contributors, release numbers or the default starter filename.
  Use UpperCamelCase for Dart and TypeScript types.
- Marketplace adapters use the marketplace_ prefix where there are parallel
  repositories. For example, marketplace_owner_listing_repository.dart serves
  the marketplace editor and owner_listings_repository.dart serves the
  connected inventory. Do not swap their draft models based on similar names.
- Use kebab-case for NestJS files with .controller.ts, .service.ts, .dto.ts
  and .spec.ts as appropriate. The valuation implementation and its tests
  now share the property-valuation stem. Existing OpenAPI type names remain.
- Keep neutral parsing in core/l10n/localized_numbers.dart. Codes use
  normalizeDigits and retain leading zeroes. Decimal fields use
  normalizeDecimalInput before exact amount validation.
- PostgreSQL table, column and routine names use lower_snake_case. The
  database generator checks these names before writing the dictionary.
  Use a forward migration with compatibility testing for any necessary
  database rename. Retain applied filenames and version numbers.
- Preserve historical asset names, framework entry points, generated
  files and published API names unless a verified migration requires a change.
