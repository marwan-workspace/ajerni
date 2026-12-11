import 'dart:convert';
import 'dart:io';

import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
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

  test('uncertain search preserves existing manual location and budget', () {
    final suggestion = interpretListingSearch(
      'For rent in Irbid or Jerash for no more than 500 USD with a balcony',
    );
    const manual = PublicListingQuery(
      purpose: DiscoveryPurpose.rent,
      city: 'Amman',
      min: '300',
      max: '375.25',
      amenities: {'parking'},
    );
    final result = suggestion.fillEmpty(manual);
    expect(result.filterParameters, manual.filterParameters);
  });
}
