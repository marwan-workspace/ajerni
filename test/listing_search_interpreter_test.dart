import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _filters(ListingSearchSuggestion value) => {
  'purpose': value.purpose?.name,
  'city': value.city,
  'neighborhood': value.neighborhood,
  'min': value.min,
  'max': value.max,
  'amenities': value.amenities,
  'issues': value.issues,
};

void main() {
  final cases = <(String, ListingSearchSuggestion)>[
    (
      'furnished apartment in Amman under 350 JOD',
      const ListingSearchSuggestion(
        city: 'Amman',
        max: '350',
        amenities: {'furnished'},
      ),
    ),
    (
      'إيجار في عمّان أقل من ٣٥٠ دينار ومفروشة',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
        max: '350',
        amenities: {'furnished'},
      ),
    ),
    (
      'للبيع في إربد تحت ١٢٠٬٠٠٠٫٥٠ دينار',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.sale,
        city: 'Irbid',
        max: '120000.50',
      ),
    ),
    (
      'Rent near Abdoun with parking and an elevator between 300 and 450 JD',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        neighborhood: 'Abdoun',
        min: '300',
        max: '450',
        amenities: {'parking', 'elevator'},
      ),
    ),
    (
      'إيجار في عبدون مع موقف و مصعد بين ٣٠٠ و٤٥٠',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        neighborhood: 'Abdoun',
        min: '300',
        max: '450',
        amenities: {'parking', 'elevator'},
      ),
    ),
    (
      'rent in Aqaba without parking or balcony but with air conditioning',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Aqaba',
        amenities: {'air_conditioning'},
      ),
    ),
    (
      'ايجار في مادبا بدون شرفة مع تكييف فوق ۳۰۰',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Madaba',
        min: '300',
        amenities: {'air_conditioning'},
      ),
    ),
    (
      'rent in Amman or Irbid with balcony',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        amenities: {'balcony'},
        issues: {ListingSearchIssue.city},
      ),
    ),
    (
      'under 500 USD in Amman for rent',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
        issues: {ListingSearchIssue.budget},
      ),
    ),
    (
      'للبيع في الزرقاء تحت ٤٠ ألف ريال',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.sale,
        city: 'Zarqa',
        issues: {ListingSearchIssue.budget},
      ),
    ),
    (
      'rent under 300 or under 450',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        issues: {ListingSearchIssue.budget},
      ),
    ),
    (
      'rent between 500 and 300',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        issues: {ListingSearchIssue.budget},
      ),
    ),
    (
      'rent not under 400',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        issues: {ListingSearchIssue.budget},
      ),
    ),
    (
      '350 JOD in Amman',
      const ListingSearchSuggestion(
        city: 'Amman',
        issues: {ListingSearchIssue.budget},
      ),
    ),
    ('two bedrooms near the university', const ListingSearchSuggestion()),
    (
      'rent with a balcony over 999999999999.99',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        min: '999999999999.99',
        amenities: {'balcony'},
      ),
    ),
    (
      'بدي استأجر بعمّان بسعر ما يزيد عن ٣٢٠ دينار مع كراج',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
        max: '320',
        amenities: {'parking'},
      ),
    ),
    (
      'شقة للايجار بإربد بين ٢٥٠ و٣٥٠ دينار مع مصعد',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Irbid',
        min: '250',
        max: '350',
        amenities: {'elevator'},
      ),
    ),
    (
      'للبيع لا يزيد عن ٩٠٠٠٠ دينار بعبدون',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.sale,
        neighborhood: 'Abdoun',
        max: '90000',
      ),
    ),
    ('ما بدي استأجر بعمان', const ListingSearchSuggestion()),
    (
      'ايجار بعمان بسعر ما يزيد عن ٣٢٠ دولار',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
        issues: {ListingSearchIssue.budget},
      ),
    ),
    (
      'إيجار بعبدون بحد أقصى ٤٥٠ دينار',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        neighborhood: 'Abdoun',
        max: '450',
      ),
    ),
    (
      'إيجار ما بين ٣٠٠ و٤٥٠ دينار بعمان',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
        min: '300',
        max: '450',
      ),
    ),
    (
      'بدي استأجر بالزرقاء بسعر ما يتجاوز ٢٥٠ دينار مع شرفة',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Zarqa',
        max: '250',
        amenities: {'balcony'},
      ),
    ),
    (
      'Apartment for sale in the 7th Circle over 75,000 JOD',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.sale,
        neighborhood: '7th Circle',
        min: '75000',
      ),
    ),
    (
      'إيجار بالدوار السابع',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        neighborhood: '7th Circle',
      ),
    ),
    (
      'بدنا نستأجر بجرش ميّة وخمسين دينار',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Jerash',
        issues: {ListingSearchIssue.budget},
      ),
    ),
    (
      'ما بدي مفروش، إيجار بعجلون تحت ٢٢٠ دينار',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Ajloun',
        max: '220',
      ),
    ),
    (
      'إيجار بعمان بدون شرفة، وموقف',
      const ListingSearchSuggestion(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
      ),
    ),
  ];

  for (final (phrase, expected) in cases) {
    test(
      phrase,
      () =>
          expect(_filters(interpretListingSearch(phrase)), _filters(expected)),
    );
  }








}
