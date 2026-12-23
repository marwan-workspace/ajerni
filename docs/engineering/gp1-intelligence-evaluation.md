# GP1 search, signal and citation evaluation

12 December 2026 · Local synthetic cases · Branch descended from `1595798`

## Extracting public listing filters

The new [100-query set](../../test/fixtures/gp1-search-annotated.json) was labeled before changing the parser. It consists of paired and independent synthetic prompts, 50 primarily Arabic and 50 primarily English, including code switching. No independent human review has been recorded. This is a regression set. Its results do not estimate accuracy on user traffic.

Each expected array describes the supported filters. Plain words represent purpose, city or amenities. The prefix `@` marks a neighborhood and `?` marks ambiguity. The prefixes `min` and `max` carry the exact JOD text. Unsupported fields such as rooms and floor area must not affect the budget. A query with no supported terms should yield no filters.

| Baseline language | Exact | Partial | Incorrect |
| --- | ---: | ---: | ---: |
| Arabic | 43 | 4 | 3 |
| English | 42 | 5 | 3 |
| Total | 85 | 9 | 6 |

After the parser changes the same set produced 50 exact matches per language, with zero partial and zero incorrect on these known queries. All 55 Flutter test cases passed across the three files below, including the six NEXT cases. This is a post-tuning regression score.

An incorrect result adds at least one unsupported filter. Partial means omissions or unmatched uncertainty flags without an extra filter. Exact requires matching every filter and flag. On the original code Arabic cases 39, 40 and 49 and English cases 39, 40 and 49 produced extra filters. The other errors came from negation scope, vocabulary and budget wording. In particular, a size smaller than 120 square meters should never set a maximum monthly rent of 120 JOD.

Run `flutter test --no-pub test/gp1_search_evaluation_test.dart test/bilingual_listing_evaluation_test.dart test/listing_search_interpreter_test.dart`. The older six NEXT cases are now included with the original 14. The [six reserved prompts](../../test/fixtures/gp1-search-reserve.json) were evaluated on 13 December using the unchanged interpreter from `821e756`. All six matched on the first run, with no partial or incorrect results. These prompts are now regression cases. The [next six proposed labels](../../test/fixtures/gp1-search-next.json) were then scored provisionally against `7b34b9e`. Four matched exactly and two were partial. The Madaba rental missed the purpose and price cap after a negated amenity. The Amman purchase missed the purpose and elevator. After the Arabic parser fixes all six are regression cases. The tuned result is not an independent accuracy estimate. Bushra should review the proposed labels and collect new unseen phrasing. Listing relevance needs its own judgments.

### Connected rental search

After seeding the twelve fictional apartments on a disposable stack and starting the simulation API, run the following in an initialized PowerShell session.

```powershell
$env:AJERNI_SEARCH_DEMO = '1'
flutter test --no-pub test/fixture_rental_retrieval_test.dart
Remove-Item Env:AJERNI_SEARCH_DEMO
```

This optional test goes through the Flutter interpreter, filter merge, repository, local NestJS API and PostgreSQL. It checks membership by seeded ID across all result pages. All twelve queries (six per language) matched on the first local run, including two empty results, a decimal range and a list-only apartment. The test ignores unrelated listings. It requires unchanged sample listings and measures neither result order nor user satisfaction.

Measure retrieval separately using [the eight-listing SQL fixture](../../supabase/tests/g6-bilingual-search-relevance.sql). It checks two sets of listing IDs. This does not assess ranking quality. Bedroom count and property type have no filter in the connected public query contract. Negation suppresses a positive amenity without enforcing an exclusion. Existing manual filters take precedence.

## Staff photo reuse signals

The separate eight-listing relevance fixture passed in disposable PostgreSQL and rolled back. All four mobile simulated-verification tests passed, including the new fictional source widget and local entry condition.

[PostgreSQL evaluation](../../supabase/tests/gp1-signal-evaluation.sql) calls the real staff RPC with a synthetic assigned reviewer and rolls back its transaction. Fourteen synthetic listings supply seven specified pairs. Two excluded pairs check archived properties and conflicts of interest. The comparison uses synthetic binary equality fixtures and does not measure image recognition.

| Label | Flagged | Unflagged |
| --- | ---: | ---: |
| Suspicious reuse | 1 | 1 |
| Legitimate | 1 | 2 |

This disposable run measured 50% precision, 50% recall and a 33.3% false-positive rate on the five eligible examples. The RPC excluded both ineligible pairs. Shared promotional artwork across cities triggered a false alarm. Copying within the same city escaped detection. A reviewer must check the pair before taking action. The rule applies to recent available rentals with processed photos and sees no previous staff verdict. Reusing an image across cities alone cannot establish wrongdoing. Five examples cannot support deployment claims.

## Source lookup

See the [fictional handbook runbook](gp1-legal-copilot-fixture.md). Four existing retrieval checks and five NestJS controller checks passed locally. They test Arabic and English retrieval, source citations, refusal on unsupported evidence and configuration gates. Jordanian law, factual legal advice, trained models and production provider integrations were outside these tests.

## V3 discovery regressions

Run `flutter test --no-pub test/listing_search_interpretation_test.dart test/listing_search_interpreter_test.dart test/gp1_search_evaluation_test.dart test/bilingual_listing_evaluation_test.dart`. The added cases exercise Jubeiha aliases, an Arabic price range following negated furniture, and bathroom and area measurements alongside JOD filters. All 62 tests passed locally. Measurements are excluded from pricing. The public API still lacks separate bedroom, bathroom and area predicates. The cases are synthetic regressions and cannot measure independent ranking quality.
