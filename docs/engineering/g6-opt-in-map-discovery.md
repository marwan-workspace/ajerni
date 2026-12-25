# Opt-in map discovery

The connected Flutter browsing screen offers a list and an interactive map of the same paginated results. Use the filter panel to select a neighborhood, any of the five supported amenities, or a search center and distance. Tap a marker to open the public listing. Listings sharing a grid cell appear under one marker. The map count shows how many loaded listings have a public pin.

Owners open **Neighborhood, amenities and map** from **My listings**. Choosing an area previews the approximate point. The owner must turn on sharing and save to publish it. A saved draft's pin stays private until the listing is available. Owners can turn sharing off, and archived listings disappear from public discovery. Neighborhood and amenities may be used independently of a pin. Use the public neighborhood name in the text field.

## Contract and privacy

- `GET /api/v1/properties` accepts `neighborhood`, comma-separated `amenities`, and the three radius fields `centerLatitudeE2`, `centerLongitudeE2` and `radiusKm`. Neighborhood matching is case-insensitive. All selected amenities must match. Radius is inclusive from 1 to 100 km, measured against the public pin. Existing cursor, city, purpose and inclusive JOD price filters still apply.
- Public listing summaries and details may include `neighborhood`, `amenities` and `mapPin`. The public pin is a separate latitude and longitude pair in hundredths of a degree on a 0.02° grid. The owner chooses it independently of the listing's private address and precise coordinates. The public SQL function projects only available listings and approved public fields. Public HTTP results use `Cache-Control: no-store` so a subsequent fetch reflects opt-out or archival.
- `GET` and `PUT /api/v1/properties/mine/{id}/discovery` use the bearer account and are scoped to the owner in PostgreSQL. Send both coordinates as null to remove a pin. Migration `202612080026` installs the functions and the internal settings table. Apply the migration before deploying the API changes.
- Saved searches still support city, purpose and price. The mobile screen explains that the additional location and amenity filters are only used in live browsing.
- The home map uses OpenStreetMap tiles through `flutter_map`. It needs no key or billing account. It needs an internet connection, and OpenStreetMap sees the area being viewed. The app shows the required credit. The public tile server suits a demonstration, not a large launch ([tile policy](https://operations.osmfoundation.org/policies/tiles/)). Location is asked for only when the user taps the location button.

## Verification

PostgreSQL fixtures cover default privacy, other-account access, off-grid and incomplete coordinates, draft and archived visibility, combined price and area filters, and pin removal. The Flutter test covers grouped markers and visibility of listings without pins. Fastify tests check query validation, owner authorization, rejection of raw coordinates and the cache header. The disposable Supabase check in `backend/scripts/verify-local.mjs` exercises the same HTTP flow against GoTrue and PostgREST.
