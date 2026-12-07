# Public discovery filters

`GET /api/v1/properties` supports inclusive JOD bounds for monthly rent or sale. Pass `purpose=rent` or `purpose=sale` when filtering by price. Listings with both purposes match either filter using its own price. `city` remains exact equality, and pagination uses the existing stable UUID cursor. The original unfiltered contract remains usable.

Validation rejects an inverted range, ambiguous price requests and unsupported amount formats. PostgreSQL applies active-listing, city, purpose and price predicates before paging. Partial indexes support common browse paths. The selected fields and RLS continue to exclude private addresses and hidden listings, which the container smoke exercises with synthetic sale, dual-purpose and archived properties.

Neighborhoods, map bounds or radius, structured property details and location-based ranking remain separate discovery work.
