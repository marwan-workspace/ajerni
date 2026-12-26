import 'package:ajerni_app/src/core/geo/place_names.dart';
import 'package:ajerni_app/src/core/providers/listing_filter.dart';
import 'package:flutter/material.dart';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:ajerni_app/src/features/listing/smart_search_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unclear budgets retain manual limits and selected amenities', () {
    const current = ListingFilter(price: RangeValues(300, 500), minBedrooms: 2, amenities: {'parking'});
    final found = interpretListingSearch('furnished Khalda under 450 USD');
    expect(found.issues, contains(ListingSearchIssue.budget));
    final result = filterFromSearch(found, current: current);
    expect(result.query, 'Khalda');
    expect(result.price, current.price);
    expect(result.minBedrooms, 2);
    expect(result.amenities, {'parking', 'furnished'});
  });

  test('paired area bounds never become a monthly budget', () {
    for (final text in [
      'Khalda min 100 max 150 sqm under 450 JOD',
      'خلدا حد أدنى ١٠٠ حد أقصى ١٥٠ متر بأقل من ٤٥٠ دينار',
    ]) {
      final found = interpretListingSearch(text);
      expect(found.minAreaSqm, 100, reason: text);
      expect(found.maxAreaSqm, 150, reason: text);
      expect(found.min, isEmpty);
      expect(found.max, '450');
      expect(found.issues, isEmpty);
    }
  });

  test('an Arabic sentence becomes Home filters', () {
    final filter = filterFromSearch(interpretListingSearch('شقة مفروشة غرفتين للإيجار في خلدا بأقل من ٤٥٠ دينار'));
    expect(filter.query, 'Khalda');
    expect(filter.minBedrooms, 2);
    expect(filter.propertyType, 'apartment');
    expect(filter.amenities, {'furnished'});
    expect(filter.price?.start, 0);
    expect(filter.price?.end, 450);
  });

  test('a sale price is never applied as rent', () {
    final filter = filterFromSearch(interpretListingSearch('شقة للبيع في عبدون أقل من ٩٠٠٠٠ دينار'));
    expect(filter.price, isNull);
    expect(filter.query, 'Abdoun');
  });

  test('a place is found under either spelling', () {
    expect(placeSpellings('خلدا'), contains('khalda'));
    expect(placeSpellings('Jubeiha'), contains('الجبيهة'));
    expect(placeSpellings('somewhere'), ['somewhere']);
  });
}
