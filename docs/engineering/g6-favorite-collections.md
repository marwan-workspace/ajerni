# Private favorites collections

In **Saved listings**, use **Collections** to create, rename or delete a collection. Use **Add to collections** on a listing to select any of your collections. Removing a listing from a collection preserves the favorite. Removing a global favorite removes its collection memberships. Archived listings disappear from collections as well as from regular favorites.

Migration `202612080025` creates internal tables keyed by profile and collection ID. Membership is linked to an existing favorite by a composite foreign key. There is no direct client access to the tables. The API uses the bearer user's PostgREST client, and the SQL procedures derive ownership from `auth.uid()`. Account state changes discard the Flutter view. Collection names are limited to 60 characters and are case-insensitively unique per account. Each account may have up to 24 collections.

The major-feature audit exercises anonymous denial, another account's list and membership, case-insensitive duplicate names, idempotent saves, an attempt to add an unsaved listing, and withdrawal when a listing is archived. The disposable Supabase smoke test checks the same API flow against real Auth and Data API. Apply the migration before the new backend routes in a staged environment.
