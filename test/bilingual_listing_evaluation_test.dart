import 'dart:convert';
import 'dart:io';

import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _filters(ListingSearchSuggestion value) => {
  'purpose': value.purpose?.name,
  'city': value.city,
  'neighborhood': value.neighborhood,
  'min': value.min,
  'max': value.max,
  'amenities': value.amenities.toList()..sort(),
  'issues': value.issues.map((issue) => issue.name).toList()..sort(),
};

void main() {
  final samples = [
    for (final file in ['overnight-evaluation', 'next-holdout'])
      ...jsonDecode(
            File('test/fixtures/listing-search-$file.json').readAsStringSync(),
          )
          as List<dynamic>,
  ];

  for (final sample in samples.cast<Map<String, dynamic>>()) {
    test(
      '${sample['id']} bilingual extraction matches the annotated filters',
      () {
        expect(
          _filters(interpretListingSearch(sample['query'] as String)),
          sample['expected'],
        );
      },
    );
  }


}
