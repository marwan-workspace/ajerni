# Simulated property ownership review

The GP1 ownership check uses predefined property evidence examples and the existing owner listing. It runs on the disposable stack using confirmed synthetic accounts. Approval records a simulation result without changing listing status, publishing the listing, changing actual ownership, or assigning a verification badge.

Start the API with `node backend/scripts/local.mjs api --with-demo-ownership`. Enable `AJERNI_DEMO_OWNERSHIP=true` in the connected Flutter debug or profile build. The owner opens **My listings**, selects a listing, and opens **Simulated ownership review**. A synthetic staff account opens **Ownership review queue** from Account. The API requires its separate simulation flag and the development loopback Supabase origin.

For the disposable stack only, add the synthetic staff profile ID to `ajerni_internal.ownership_reviewers`. The profile must have the `admin` role. Identity review assignments do not grant ownership review. The queue is limited to pending cases for current, non-archived listings. Owners can read only their own requests. The decision records a reviewer and timestamp. Exact retries return the existing result.

The demonstration uses no real identity details, deed files, or civic-service requests.
