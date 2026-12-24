import 'dart:io';

import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

// The numeric suffix is the synthetic sample code in fixture-rentals.sql.
// Compare membership, independently of server ordering and other demo rows.
void main() {
  const labels = <String, Set<int>>{
    'Rent furnished in Amman up to 350 JOD': {1, 3, 9, 11},
    'شقة مفروشة للإيجار في عمان لحد ٣٥٠ دينار': {1, 3, 9, 11},
    'Furnished apartment for rent in Amman up to 350 JOD': {1, 3, 9, 11},
    'Furnished villa for rent in Amman up to 350 JOD': {},
    'Rent furnished in Sweifieh up to 350 JOD': {9},
    'إيجار مفروش في الصويفية لحد ٣٥٠ دينار': {9},
    'Rent furnished in Sweifieh up to 349.99 JOD': {},
    'إيجار مفروش في الصويفية لحد ٣٤٩٫٩٩ دينار': {},
    'Khalda rental with parking and lift up to 400': {5},
    'إيجار بخلدا مع موقف ومصعد تحت ٤٠٠ دينار': {5},
    'Rent a place in Jubeiha with a balcony': {2},
    'شقة بالجبيهة للإيجار مع شرفة': {2},
    'Monthly rent from 290.50 to 370 with a/c': {3},
    'إيجار من ٢٩٠٫٥٠ الى ٣٧٠ مع تكييف': {3},
    'Shmeisani rentals with an elevator': {4},
    'للإيجار في الشميساني مع مصعد': {4},
    'Rent furnished in Abdoun up to 500': {},
    'إيجار مفروش في عبدون لحد ٥٠٠': {},
  };

  test(
    'bilingual search returns the expected seeded rental IDs',
    () async {
      final client = http.Client();
      addTearDown(client.close);
      final repo = PublicListingsRepository(
        ConnectedApi(
          'http://127.0.0.1:3000/api/v1',
          client,
          allowDebugHttp: true,
        ),
      );
      Future<Set<int>> results(
        PublicListingQuery filters, {
        String prefix = '00dd7600-4452-4000-8000-',
      }) async {
        final ids = <int>{};
        final seen = <String>{};
        String? cursor;
        do {
          final page = await repo.browse(filters, cursor: cursor);
          for (final listing in page.items) {
            if (listing.id.startsWith(prefix)) {
              expect(
                ids.add(int.parse(listing.id.substring(prefix.length))),
                isTrue,
              );
            }
          }
          cursor = page.nextCursor;
          if (cursor != null) {
            expect(seen.add(cursor), isTrue);
            expect(seen.length, lessThan(100));
          }
        } while (cursor != null);
        return ids;
      }

      const empty = PublicListingQuery();
      expect(
        await results(empty),
        {for (var i = 1; i <= 12; i++) i},
        reason: 'Seed fresh local rentals before running this test.',
      );
      for (final entry in labels.entries) {
        final suggestion = interpretListingSearch(entry.key);
        expect(suggestion.issues, isEmpty, reason: entry.key);
        final query = suggestion.fillEmpty(empty);
        expect(query.isValid, isTrue, reason: entry.key);
        expect(await results(query), equals(entry.value), reason: entry.key);
      }

      const extra = '00dd7601-4452-4000-8000-';
      expect(await results(empty, prefix: extra), {1, 2, 3, 4, 5, 6});
      const labelled = <String, Set<int>>{
        'Two bedroom apartment for rent in Amman up to 450 JOD': {2, 5},
        'شقة غرفتين للإيجار في عمان لحد ٤٥٠ دينار': {2, 5},
        'Rent three bedrooms in Khalda with parking and elevator': {3},
        'شقة ثلاث غرف في خلدا مع موقف ومصعد للإيجار': {3},
        'Apartment for rent in Amman with 2 bathrooms up to 450 JOD': {2},
        'شقة للإيجار في عمان مع حمامين لحد ٤٥٠ دينار': {2},
        'شقة للإيجار في عمان بحمامين لحد ٤٥٠ دينار': {2},
        'Apartment for rent in Amman between 100 and 120 sqm': {6},
        'شقة للإيجار في عمان بين ١٠٠ و ١٢٠ متر': {6},
        'Rent furnished in Amman up to 350 JOD': {1},
        'شقة مفروشة للإيجار في عمان لحد ٣٥٠ دينار': {1},
        'Rent furnished in Abdoun up to 500': {},
        'إيجار مفروش في عبدون لحد ٥٠٠': {},
      };
      for (final entry in labelled.entries) {
        final suggestion = interpretListingSearch(entry.key);
        expect(suggestion.issues, isEmpty, reason: entry.key);
        final query = suggestion.fillEmpty(empty);
        expect(query.isValid, isTrue, reason: entry.key);
        expect(
          await results(query, prefix: extra),
          equals(entry.value),
          reason: entry.key,
        );
      }
    },
    skip: Platform.environment['AJERNI_SEARCH_DEMO'] != '1',
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
