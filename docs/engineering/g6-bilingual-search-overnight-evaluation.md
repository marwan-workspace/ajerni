# Bilingual search evaluation

The initial run used fourteen newly annotated queries, split evenly between English and Arabic. It returned ten exact matches, three partial matches, and one incorrect filter. “Exact” agrees on every field. “Partial” omits a supported field or adds an uncertainty flag. “Incorrect” adds an unsupported filter. The recorded baseline is part of the fixture.

The four regression cases covered a budget clause after a negated English amenity, Arabic conjunctions attached to positive or negative amenity markers, and the Arabic upper-bound form حتى. All fourteen pass after the changes. The four corrected cases now serve as regressions, and the post-change result describes this fixture set. The parser omits negated amenities from positive filters. The listings endpoint has no amenity-exclusion filter.

The PostgreSQL relevance fixture tests two separate query result sets over eight labeled listings. It checks inclusive JOD boundaries, exact currency decimals, cross-language neighborhood aliases, amenities, and visibility. This measures matching candidate sets on synthetic listings. The API still uses stable listing ID order. Broader dialect accuracy, real relevance and ranking quality remain open.

Run `flutter test test/bilingual_listing_evaluation_test.dart` for the labeled regression suite, then run the PostgreSQL fixture replay for result-set relevance. The six cases in `test/fixtures/listing-search-next-holdout.json` are reserved for a future round and are excluded from this report.
