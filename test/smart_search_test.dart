import 'package:ajerni_app/src/core/geo/place_names.dart';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:ajerni_app/src/features/listing/smart_search_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an Arabic sentence becomes Home filters', () {
    final filter = filterFromSearch(interpretListingSearch('شقة مفروشة غرفتين للإيجار في خلدا بأقل من ٤٥٠ دينار'));
    expect(filter.query, 'Khalda');
    expect(filter.minBedrooms, 2);
    expect(filter.propertyType, 'apartment');
    expect(filter.amenities, {'furnished'});
    expect(filter.price?.start, 0);
    expect(filter.price?.end, 450);
  });

  test('a sale price filters homes for sale, never rentals', () {
    final filter = filterFromSearch(interpretListingSearch('شقة للبيع في عبدون أقل من ٩٠٠٠٠ دينار'));
    expect(filter.forSale, isTrue);
    expect(filter.price?.end, 90000);
    expect(filter.query, 'Abdoun');
  });

  test('a place is found under either spelling', () {
    expect(placeSpellings('خلدا'), contains('khalda'));
    expect(placeSpellings('Jubeiha'), contains('الجبيهة'));
    expect(placeSpellings('somewhere'), ['somewhere']);
  });
}
