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
