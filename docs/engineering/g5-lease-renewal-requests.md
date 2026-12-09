# Lease renewal requests

From an eligible fixed-term active rental in My Contracts, participants may propose a new start date, end date, and monthly JOD rent. The counterpart sees the exact proposed terms and can agree to take them forward or decline them. A new proposal can follow a decline. Agreement to a request records intent for a future agreement review. This increment leaves the original tenancy and its terms intact and keeps formal review, signing and activation pending.

The server grants access through the existing contract participant identities, locks the tenancy for proposal and decision changes, correlates proposal retries through the existing idempotency header, and serializes competing responses. Responses bind a specific immutable set of proposed terms. A changed end date invalidates pending actions. Amounts follow the current offer contract's exact JOD precision, including a third decimal only when it is zero.
