# False Listings Detection

Open **Listing moderation** and select **False Listings Detection**. The queue compares the newest 60 available rental listings with processed photos and returns up to 20 pairs. It flags identical processed images used by listings that claim different cities. City names are trimmed and compared case-insensitively. Archived listings, drafts, and pairs involving the assigned reviewer's own listings are excluded.

An assigned listing reviewer can open either public listing to inspect it and use the existing reporting workflow when follow-up is needed. A flag does not affect publication, create a violation record, or trigger automatic enforcement. The API gives reviewers the public title, city, and listing reference for each ad. It omits private location fields, uploader details, image bytes, and the computed fingerprint.

Tests use synthetic image bytes. The first GP1 rule detects exact matches only. It does not evaluate visually similar edits, spelling variants, or whether the same photo was reused legitimately.
