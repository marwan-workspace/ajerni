# Private saved listings

This increment covers the favorites slice of FR-08. `GET /api/v1/favorites` returns a paged list of public listing summaries owned by the current profile's shortlist. `PUT /api/v1/favorites/{id}` saves a listing and `DELETE` removes it. Both commands accept retries. PostgreSQL enforces one favorite per profile and listing.

The authenticated caller cannot supply a profile ID or read the table directly. A new favorite requires an available listing. Archived or otherwise unavailable listings disappear from the collection immediately and the user can still remove an old reference. The API uses the public price and address projection. The SQL and container tests cover cross-account access, identical saves and removals, and archive visibility.

Awni can use these routes for the existing local favorite toggle. Bushra can verify toggle replay and cross-account isolation. Comparisons, user collections and saved-search alerts follow separately.
