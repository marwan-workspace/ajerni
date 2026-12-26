# False Listings Detection

## Connected look-alike signals · 26 December 2026

The staff queue now includes a visual comparison alongside the earlier
exact-photo rules. For listings in the same city with matching bedroom counts
and size within 5% of the smaller home, one similar scene is sufficient.
Otherwise different owners and two distinct matched scenes are required.
Resized copies of one scene cannot establish a second match. Ordering the
listings differently must produce the same decision. Only staff decide
whether a referral warrants action.

After building the backend, run `node backend/scripts/evaluate-photo-signals.mjs`.
The compiled classifier referred 48 of 80 synthetic pairs, including 40 true
positives and eight false positives. It correctly rejected 24 pairs and missed
eight. Precision, recall and F1 were each 83.3%. All eight licensed-stock
scenarios were flagged and all eight heavy overlays were missed. These
constructed examples test visual matching. They do not establish marketplace
fraud accuracy or independently reviewed precision. The earlier measurements
below describe different rules and datasets.

## Earlier exact-photo rules

Open **Listing moderation** and select **False Listings Detection**. The queue compares the newest 60 available rental listings with processed photos and returns up to 20 pairs. It flags identical processed images used by listings that claim different cities. The current app also requests same-city matches between different owners sharing two or more distinct processed images. City names are trimmed and compared case-insensitively. Archived listings, drafts, and pairs involving the assigned reviewer's own listings are excluded.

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

## Additional 20 synthetic pairs

The [additional SQL fixture](../../supabase/tests/gp1-signal-additional.sql) runs the live reviewer function in a disposable transaction. These authored scenarios are regression examples, without independent labels. The offline alias comparison treats Amman and عمان as one city. The owner comparison uses internal identifiers only inside the fixture.

| Rule | TP | FP | TN | FN | Precision | Recall | F1 | False positive rate | Referrals |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Current city | 5 | 4 | 8 | 3 | 55.6% | 62.5% | 58.8% | 33.3% | 9/20 |
| Offline different owners | 6 | 3 | 9 | 2 | 66.7% | 75% | 70.6% | 25% | 9/20 |
| Offline city alias | 4 | 3 | 9 | 4 | 57.1% | 50% | 53.3% | 25% | 7/20 |

The owner comparison misses changed imagery and a misleading same-owner repost. Shared covers and authorized common areas can still generate false referrals. Keep reviewer decisions manual and collect independently labeled examples before changing the operational rule.

## Shared gallery review (#82)

Apply forward migration 071 before the API, then release the client. The new optional include=gallery query selects list_listing_photo_reuse. Omitting it preserves the cross-city queue. Both RPCs check the reviewer assignment. No records are changed. To roll back, omit the query in the client before reverting the API and retain the compatible database functions.

Run supabase/tests/gp1-gallery-review.sql on a clean disposable database. Six of twelve synthetic pairs warrant referral by construction.

| Queue | TP | FP | TN | FN | Precision | Recall | F1 | Reviewer workload |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Cross-city | 2 | 1 | 5 | 4 | 66.7% | 33.3% | 44.4% | 3 pairs |
| With shared galleries | 4 | 2 | 4 | 2 | 66.7% | 66.7% | 66.7% | 6 pairs |

The extra referrals include one licensed gallery. A single copied image in the same city and an edited image remain undetected. These deliberately constructed scenarios exercise the deterministic rule and its trade-offs. They do not estimate real-world fraud rates or replace independent review.

## Scoring independent reviews (#82)

Before inspecting system output, have an independent reviewer label all pairs, including permitted shared imagery. Assign opaque IDs such as pair-001. Keep labels and system decisions in separate private CSV files with headers pair_id,refer and pair_id,flagged respectively. Use 1 for a referral and 0 otherwise. Adjudicate undecided cases before scoring. Include both positive and negative predictions from the same bounded candidate set.

Run node backend/scripts/gp1-ai/score-referrals.mjs LABELS.csv PREDICTIONS.csv. Missing, extra and duplicate pairs fail validation. Undefined ratios return null. The automated check reproduces the existing 12 synthetic examples. It does not provide independent judgments or change moderation policy.

## Additional scenario evaluation · 24 December 2026

Cases 13–24 in gp1-gallery-review.sql use AI-authored synthetic labels assigned before inspecting the rule. The labels ask whether human review is warranted. The narratives include facts unavailable to the SQL rules. The twelve original fixtures remain separate.

| Rule | TP | FP | TN | FN | Precision | Recall | F1 | Workload |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Cross-city | 1 | 2 | 4 | 5 | 33.3% | 16.7% | 22.2% | 3/12 |
| Including shared galleries | 2 | 4 | 2 | 4 | 33.3% | 33.3% | 33.3% | 6/12 |

For example, pairs 13 and 14 have identical measured signals but opposite review labels. Shared amenities and licensed images can trigger review. Conflicting occupancy or payment claims without photo matches cannot. No new permissions, automated decisions or thresholds were introduced. Obtain independent human labels and privacy review before changing the rule.

## Offline photo experiment · 24 December 2026

The backend verification group runs photo-similarity.test.mjs. Normalized grayscale pixel correlation on 24 by 24 thumbnails identified 12 resized JPEG versions and rejected 12 different synthetic frames at a provisional 0.98 threshold. Uniform inputs abstain. No user photos are read or retained. Simple geometric fixtures cannot measure performance on real apartments. Crops may be missed and visually similar interiors may match. This experiment has no access to staff queues or enforcement. Independent review and privacy approval remain prerequisites for deployment.
