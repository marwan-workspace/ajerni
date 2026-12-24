import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> fields(ListingSearchSuggestion s) => {
  'purpose': s.purpose,
  'city': s.city,
  'neighborhood': s.neighborhood,
  'type': s.propertyType,
  'beds': s.minBedrooms,
  'baths': s.minBathrooms,
  'minArea': s.minAreaSqm,
  'maxArea': s.maxAreaSqm,
  'min': s.min,
  'max': s.max,
  'amenities': s.amenities,
  'issues': s.issues,
};

void main() {
  const rent = DiscoveryPurpose.rent;
  const sale = DiscoveryPurpose.sale;
  const development = [
    (
      'two-bedroom apartment with one bath and parking',
      ListingSearchSuggestion(
        propertyType: 'apartment',
        minBedrooms: 2,
        minBathrooms: 1,
        amenities: {'parking'},
      ),
    ),
    (
      'بدي شقة ثلاث غرف وحمامين بخلدا مع كراج ومصعد',
      ListingSearchSuggestion(
        propertyType: 'apartment',
        minBedrooms: 3,
        minBathrooms: 2,
        neighborhood: 'Khalda',
        amenities: {'parking', 'elevator'},
      ),
    ),
    (
      'rent in Irbid without two bedrooms',
      ListingSearchSuggestion(purpose: rent, city: 'Irbid'),
    ),
    (
      'rent a place near someone bedrooms, below 400',
      ListingSearchSuggestion(purpose: rent, max: '400'),
    ),
  ];
  // Locked before running the baseline. Compare every field, including omissions.
  const transfer = [
    (
      'Three bedroom flat in Amman with two bathrooms under 425.500 JD',
      ListingSearchSuggestion(
        propertyType: 'apartment',
        city: 'Amman',
        minBedrooms: 3,
        minBathrooms: 2,
        max: '425.500',
      ),
    ),
    (
      'شقة للايجار في اربد اربع غرف نوم مع موقف',
      ListingSearchSuggestion(
        purpose: rent,
        propertyType: 'apartment',
        city: 'Irbid',
        minBedrooms: 4,
        amenities: {'parking'},
      ),
    ),
    (
      'buy a villa in Zarqa with five bedrooms and three baths',
      ListingSearchSuggestion(
        purpose: sale,
        propertyType: 'villa',
        city: 'Zarqa',
        minBedrooms: 5,
        minBathrooms: 3,
      ),
    ),
    (
      'شقة ثلاث غرف نوم في عبدون مع شرفة بحد أقصى ٥٠٠ دينار',
      ListingSearchSuggestion(
        propertyType: 'apartment',
        neighborhood: 'Abdoun',
        minBedrooms: 3,
        amenities: {'balcony'},
        max: '500',
      ),
    ),
    (
      'rent a one-bed studio in Aqaba with a/c',
      ListingSearchSuggestion(
        purpose: rent,
        propertyType: 'studio',
        city: 'Aqaba',
        minBedrooms: 1,
        amenities: {'air_conditioning'},
      ),
    ),
    (
      'فيلا للبيع في عمان خمس غرف وثلاث حمامات',
      ListingSearchSuggestion(
        purpose: sale,
        propertyType: 'villa',
        city: 'Amman',
        minBedrooms: 5,
        minBathrooms: 3,
      ),
    ),
    (
      'rent a duplex with two bathrooms between 400 and 520',
      ListingSearchSuggestion(
        purpose: rent,
        propertyType: 'duplex',
        minBathrooms: 2,
        min: '400',
        max: '520',
      ),
    ),
    (
      'إيجار بخلدا غرفتين وحمامين ومصعد',
      ListingSearchSuggestion(
        purpose: rent,
        neighborhood: 'Khalda',
        minBedrooms: 2,
        minBathrooms: 2,
        amenities: {'elevator'},
      ),
    ),
    (
      'rent in Amman or Irbid under 350 USD',
      ListingSearchSuggestion(
        purpose: rent,
        issues: {ListingSearchIssue.city, ListingSearchIssue.budget},
      ),
    ),
    (
      'شقة بالجبيهة بدون فرش مع كراج',
      ListingSearchSuggestion(
        propertyType: 'apartment',
        neighborhood: 'Jubeiha',
        amenities: {'parking'},
      ),
    ),
    (
      'rent a flat near Khalda with one balcony',
      ListingSearchSuggestion(
        purpose: rent,
        propertyType: 'apartment',
        neighborhood: 'Khalda',
        amenities: {'balcony'},
      ),
    ),
    (
      'شقة للإيجار في عمان بسعر بين ٢٥٠ و٤٠٠ دينار',
      ListingSearchSuggestion(
        purpose: rent,
        propertyType: 'apartment',
        city: 'Amman',
        min: '250',
        max: '400',
      ),
    ),
  ];
  for (final cohort in {
    'development': development,
    'transfer': transfer,
  }.entries) {
    for (final (index, item) in cohort.value.indexed) {
      test('${cohort.key} $index', () {
        expect(fields(interpretListingSearch(item.$1)), fields(item.$2));
      });
    }
  }
  test('Arabic attached prefixes preserve room counts and budget', () {
    final result = interpretListingSearch(
      'شقة للإيجار في عمان بغرفتين وبحمامين لحد ٤٥٠ دينار',
    );
    expect(result.minBedrooms, 2);
    expect(result.minBathrooms, 2);
    expect(result.max, '450');
    expect(result.issues, isEmpty);

    final single = interpretListingSearch('شقة بغرفة نوم وبحمام واحد');
    expect(single.minBedrooms, 1);
    expect(single.minBathrooms, 1);
  });
  test('spoken counts leave manual specifications and limits intact', () {
    const manual = PublicListingQuery(
      minBedrooms: 4,
      minBathrooms: 3,
      purpose: rent,
      max: '470',
    );
    final result = interpretListingSearch(
      'two beds and one bathroom under 390',
    ).fillEmpty(manual);
    expect(result.filterParameters, manual.filterParameters);
  });
}
