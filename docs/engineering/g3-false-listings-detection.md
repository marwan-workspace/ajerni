# False Listings Detection

Open **Listing moderation** and select **False Listings Detection**. The queue compares the newest 60 available rental listings with processed photos and returns up to 20 pairs. It flags identical processed images used by listings that claim different cities. City names are trimmed and compared case-insensitively. Archived listings, drafts, and pairs involving the assigned reviewer's own listings are excluded.

An assigned listing reviewer can open either public listing to inspect it and use the existing reporting workflow when follow-up is needed. A flag does not affect publication, create a violation record, or trigger automatic enforcement. The API gives reviewers the public title, city, and listing reference for each ad. It omits private location fields, uploader details, image bytes, and the computed fingerprint.

Tests use synthetic image bytes. The first GP1 rule detects exact matches only. It does not evaluate visually similar edits, spelling variants, or whether the same photo was reused legitimately.

## Evaluation on synthetic pairs

Run `node tool/verify.mjs database`. The [evaluation fixture](../../supabase/tests/gp1-signal-evaluation.sql) checks the original five labeled pairs and two separate exclusions for an archived listing and a reviewer conflict. A second cohort has ten new pairs. A separate Codex agent assigned yes/no referral labels from scenario descriptions before execution. No human or university sign-off is implied. A positive label means the scenario warrants human review. It does not establish fraud.

The second cohort runs the real queue as an assigned reviewer and compares an **offline-only** rule that matches identical processed bytes across different owners, irrespective of city. Only the isolated fixture reads owner IDs for this comparison. The application still uses the city rule. Both sets use synthetic byte strings and distinct markers per pair. They test decisions after media processing and do not measure image decoding or visual similarity.

| Cohort and rule | TP | FP | TN | FN | Precision | Recall | F1 | Pairs sent for review |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Original five, current city rule | 1 | 1 | 2 | 1 | 50% | 50% | 50% | 2 / 5 |
| New ten, current city rule | 2 | 2 | 4 | 2 | 50% | 50% | 50% | 4 / 10 |
| New ten, offline owner comparison | 3 | 2 | 4 | 1 | 60% | 75% | 66.7% | 5 / 10 |

Precision counts warranted referrals among flagged pairs. Recall counts flagged pairs among warranted referrals. F1 is their harmonic mean. Workload counts flagged pairs among the preselected cases. These fractions do not estimate marketplace prevalence, reviewer time or performance above the queue limits.

The city rule flags the authorized banner and regional brochure. It misses a copied same-city interior and an altered image. The offline comparison finds the copied interior and avoids the banner, but flags an approved courtyard photo and still flags the regional brochure. It also misses the altered image. The additional referral and changed false positives need evaluation with independently reviewed, permitted examples. An owner may legitimately represent several properties or share advertising material with others. Keep the operational rule unchanged until a larger holdout includes these cases, mixed-language city names, edits and high-volume queue behavior.
