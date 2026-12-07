# Owner listing management

The owner list and detail under `/api/v1/properties/mine` show lifecycle status and the private address to the listing owner. Public responses continue to use the existing projection. Owners can archive a draft or available listing without removing its history. A reserved, rented or sold listing and a listing with an unresolved offer, contract or appointment return a conflict.

The archive transaction locks the property row. Offer commands already use the same boundary. The appointment trigger holds a shared lock before a new request or confirmation, so a competing archive cannot leave a new viewing on a hidden listing. Existing participants can still cancel or decline. Exact archive retries succeed and outsiders receive a generic missing-resource response. SQL fixtures and the container smoke check cover privacy, commitment checks, retry and the public disappearance of an archived listing.

Awni can replace the My Listings mock with the owner list and status filter and wire the archive action. Bushra can test the private address, conflict display and repeated archive on two devices. Marwan owns staging migration review and legacy listing reconciliation.
