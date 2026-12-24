# Bilingual search evaluation

The initial run used fourteen newly annotated queries, split evenly between English and Arabic. It returned ten exact matches, three partial matches, and one incorrect filter. “Exact” agrees on every field. “Partial” omits a supported field or adds an uncertainty flag. “Incorrect” adds an unsupported filter. The recorded baseline is part of the fixture.

The four regression cases covered a budget clause after a negated English amenity, Arabic conjunctions attached to positive or negative amenity markers, and the Arabic upper-bound form حتى. All fourteen pass after the changes. The four corrected cases now serve as regressions, and the post-change result describes this fixture set. The parser omits negated amenities from positive filters. The listings endpoint has no amenity-exclusion filter.

The PostgreSQL relevance fixture tests two separate query result sets over eight labeled listings. It checks inclusive JOD boundaries, exact currency decimals, cross-language neighborhood aliases, amenities, and visibility. This measures matching candidate sets on synthetic listings. The API still uses stable listing ID order. Broader dialect accuracy, real relevance and ranking quality remain open.

Run `flutter test test/bilingual_listing_evaluation_test.dart` for the labeled regression suite, then run the PostgreSQL fixture replay for result-set relevance. The six cases in `test/fixtures/listing-search-next-holdout.json` are reserved for a future round and are excluded from this report.

## Room counts in spoken queries (AI-05, #76)

The interpreter recognizes English count words from one to six before bedroom and bathroom units, including hyphenated forms. Arabic forms from three to six complement the existing singular and dual patterns. This narrow normalization does not interpret a written price or turn a balcony count into a bedroom filter. Existing manual specifications and limits take precedence.

The new listing_search_spoken_counts_test.dart suite locks four development examples, twelve separate synthetic transfer queries (six Arabic, six English) and a manual-filter check. The same author wrote both groups before the first run. This measures regression and transfer on these examples, not independent dialect accuracy. An exact match requires purpose, city, neighborhood, property type, room counts, both area bounds, both price bounds, amenities and issue flags to agree, including absent fields. Results describe extraction only. Ranked results and user relevance require separate evaluation.

Before the change, 2/4 development and 5/12 transfer queries matched exactly. The manual-filter check passed. Reproduce with flutter test --no-pub test/listing_search_spoken_counts_test.dart.

The six earlier next-holdout cases now run with bilingual_listing_evaluation_test.dart and should be treated as regressions in future rounds.

After normalization, 4/4 development queries, 12/12 transfer queries and the manual-filter check passed.

## Everyday Jordanian phrasing · 24 December 2026 (AI-05)

`listing_search_jordanian_phrasing_test.dart` holds 16 queries (11 Arabic, 5 English) written by the developer before the first run. On `a2a0e04`, 6 of 16 matched every expected field.

Four expectations were then corrected, because they contradicted recorded behavior. A price without a stated bound, and an amount in thousands such as `90k` or ٩٠ ألف, prompt the user to review the budget. The parser was changed for the other six misses:

- نوم counts as a bedroom unit, and a joined و may precede a digit, as in و٢ حمام.
- اسانسير means elevator, and الزرقا means Zarqa.
- ليرة is read as JOD. Syrian, Lebanese and Turkish lira prompt a budget review.
- ل can join a range. A dash can too when the currency is stated, there are no spaces around it and the lower bound is at least 100.
- In مش مفروشة للايجار the negation applies to the furniture alone. It no longer removes the purpose, place or room count. A following conjunction keeps the earlier cautious reading, except for a room count joined to و.

A separate review of the first version found that a leftover room, area, street or floor number could join the next price and become a budget without a prompt. Examples are `flat for rent 2-3 bedrooms 400 jod` and شقة للايجار طابق 3 - 400 دينار. It also found that lease lengths such as من ٦ الى ١٢ شهر were read as budgets, and that ليرة سوري was read as JOD. These now leave the budget empty, with a prompt when a price is present. The review queries are kept as 16 regression cases.

A second review showed that the first fix for lease lengths could cut digits off a stated price, so لحد ٤٠٠ ل ١٢ شهر became a budget of 4. That is fixed, with 10 more regression cases. A limit below 100, such as من ٢ ل ٣ اشخاص or `floors above 3`, now asks for a budget review. So does an area or room range that starts with ابتداء من. A third review supplied seven more regression queries for these cases. A real price below 100 JOD also asks for a review. A new test joins eight price phrases to 13 other numbered facts in 1,872 combinations. It requires the stated price, or an empty budget with a prompt. It also exposed an older fault in which a comma after a price dropped the budget.

All 16 original queries now match, together with seven boundary cases and the 26 review cases. The earlier search sets are unchanged and still pass. This is a tuned regression score by the same author. It does not estimate accuracy on real user phrasing.
