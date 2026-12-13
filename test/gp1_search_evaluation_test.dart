import 'dart:convert';
import 'dart:io';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter_test/flutter_test.dart';

Set<String> tokens(ListingSearchSuggestion value) => <String>{
  if (value.purpose != null) value.purpose!.name,
  if (value.city != null) value.city!,
  if (value.neighborhood != null)
    '@${value.neighborhood!.replaceAll(' ', '_')}',
  if (value.min.isNotEmpty) 'min${value.min}',
  if (value.max.isNotEmpty) 'max${value.max}',
  ...value.amenities,
  ...value.issues.map((e) => '?${e.name}'),
};

void main() {
  test(
    'distinguishes negating a price from negating the amenity before it',
    () {
      expect(tokens(interpretListingSearch('مش بحد أقصى ٣٧٥')), {'?budget'});
      expect(tokens(interpretListingSearch('without parking under 350 JOD')), {
        'max350',
      });
    },
  );

  test('next six bilingual queries preserve ambiguity and supported prices', () {
    final rows =
        jsonDecode(
              File('test/fixtures/gp1-search-next.json').readAsStringSync(),
            )
            as List<dynamic>;
    expect(rows, hasLength(6));
    final differences = <String>[];
    for (final row in rows) {
      final question = row['query'] as String;
      final actual = tokens(interpretListingSearch(question));
      final expected = (row['expected'] as List<dynamic>)
          .cast<String>()
          .toSet();
      if (!actual.containsAll(expected) || !expected.containsAll(actual)) {
        differences.add(
          '$question | missing ${expected.difference(actual)} | extra ${actual.difference(expected)}',
        );
      }
    }
    expect(differences, isEmpty);
  });
  test('six GP1 follow-up prompts fixed before evaluation', () {
    final rows =
        jsonDecode(
              File('test/fixtures/gp1-search-reserve.json').readAsStringSync(),
            )
            as List<dynamic>;
    expect(rows, hasLength(6));
    for (final row in rows) {
      final question = row['query'] as String;
      final filters = tokens(interpretListingSearch(question));
      expect(
        filters,
        unorderedEquals(row['expected'] as List<dynamic>),
        reason: question,
      );
    }
  });
  test('location prepositions do not cancel an explicit rejection', () {
    expect(interpretListingSearch('not in Amman').city, isNull);
    expect(interpretListingSearch('مش في عمان').city, isNull);
  });
  test('GP1 synthetic bilingual search extraction', () {
    final cases =
        jsonDecode(
              File(
                'test/fixtures/gp1-search-annotated.json',
              ).readAsStringSync(),
            )
            as List<dynamic>;
    expect(cases.length, 100);
    int failures = 0;
    for (final locale in ['ar', 'en']) {
      int exact = 0, partial = 0, incorrect = 0;
      for (final row in cases.where(
        (row) => row['id'].startsWith(locale) as bool,
      )) {
        final value = interpretListingSearch(row['query'] as String);
        final expected = (row['expected'] as List<dynamic>)
            .cast<String>()
            .toSet();
        final actual = tokens(value);
        if (actual.difference(expected).any((t) => !t.startsWith('?'))) {
          incorrect++;
        } else if (actual.difference(expected).isNotEmpty ||
            expected.difference(actual).isNotEmpty) {
          partial++;
        } else {
          exact++;
          continue;
        }
        printOnFailure('${row['id']} expected $expected got $actual');
      }
      printOnFailure(
        '$locale exact $exact partial $partial incorrect $incorrect',
      );
      if (exact != 50) failures++;
    }
    expect(failures, 0);
  });
}
