# Listing message rate limit

Authenticated participants may send up to 30 new listing messages across their conversations in a rolling 60-second window. PostgreSQL serializes sends per account, so opening another thread or calling the data API directly uses the same limit. The limit counts accepted messages. Recipient replies, reports and inbox reads use their existing permissions and do not consume the sender's allowance.

An exact retry returns the existing message even while the sender is rate limited. Reusing the key with a different body or conversation returns a conflict. A new message above the limit returns HTTP 429 with `RATE_LIMITED`. The Flutter composer keeps the draft and the retry button so the user can resend it once a previous message leaves the window.

Migration 038 indexes sender and creation time and replaces the existing message command. Fixtures cover the threshold, window expiry, per-account isolation, the other participant, a second conversation, and retries.
