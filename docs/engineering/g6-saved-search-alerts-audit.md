# Saved-search alert audit

The alert preference is off by default for new and existing saved searches. A signed-in owner can opt in or out through `PUT /api/v1/saved-searches/:id/alerts`. Updating search terms or a name preserves the current preference.

## Matching and privacy

- The publication transaction matches only listings entering the public available state. Rules use the same exact city, rent or sale purpose, and inclusive JOD bounds as discovery. A dual-purpose listing matches either search using its respective price. Enabling alerts does not backfill existing listings.
- The database locks opted-in matches during publication. A preference update that commits first is rechecked before delivery. Publication and notification inserts commit together. A unique event key limits delivery to one notice per account and listing across matching searches or repeated publication.
- The notice contains a kind and a public listing reference. It excludes the saved search's name, terms, recipient ID and private property fields. Reads and acknowledgments remain limited to the recipient. Opening a notice fetches the current public listing, including its unavailable state after withdrawal.
- Cross-account changes to a preference return the same 404 as a missing search. Direct table access and execution of the internal trigger are restricted.

## Verification and rollout

The SQL fixtures assert default opt-out, wrong city and budget rejection, both rent and sale matches, duplicate prevention, publisher exclusion, recipient isolation, and preservation of opt-out on rename. The overlapping transaction test verifies that publication rechecks an opt-out holding the match row lock.

The disposable API smoke tests rejected anonymous and cross-account preference changes, proved duplicate-free delivery with overlapping searches, and verified that a second listing after opt-out produced no notice. Flutter tests exercise changing the preference and opening a withdrawn listing from the inbox.

Apply migration 021 before deploying its API. It extends the existing search response and adds a notification kind. This increment delivers in-app notices. Push delivery and channel preferences have their own acceptance. Staging should measure publishing latency with representative opt-in volume because match delivery runs in the publication transaction.
