import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Negated furniture leaves a separate Arabic price clause intact', () {
    final result = interpretListingSearch(
      'شقة بدون فرش بسعر بين ٢٥٠ و٤٠٠ دينار',
    );
    expect(result.amenities, isEmpty);
    expect(result.issues, isEmpty);
    expect(result.min, '250');
    expect(result.max, '400');
    expect(
      interpretListingSearch('مش بين ٢٥٠ و٤٠٠ دينار').issues,
      contains(ListingSearchIssue.budget),
    );
  });
  test('Measurements cannot create or replace a budget', () {
    for (final phrase in [
      'at least 2 bathrooms',
      'under 100 sqm',
      'over 100 m²',
      'فوق ٢ حمام',
      'اقل من ١٢٠ م٢',
    ]) {
      final result = interpretListingSearch(
        'rent $phrase between 320.125 and 400 JOD',
      );
      expect(result.issues, isEmpty, reason: phrase);
      expect(result.min, '320.125', reason: phrase);
      expect(result.max, '400', reason: phrase);
    }
  });
  test('Location aliases and dialect amenities use canonical identifiers', () {
    for (final name in ['Jubaiha', 'Jubeiha', 'Al Jubeiha', 'الجبيهة']) {
      final result = interpretListingSearch(
        'شقة مفروشة في $name بأقل من ٣٥٠ دينار',
      );
      expect(result.neighborhood, 'Jubeiha', reason: name);
      expect(result.max, '350');
      expect(result.amenities, {'furnished'});
    }
    final result = interpretListingSearch('بدي شقة غرفتين بخلدا مع كراج ومصعد');
    expect(result.neighborhood, 'Khalda');
    expect(result.amenities, {'parking', 'elevator'});
  });
}
