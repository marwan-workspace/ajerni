import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Case = ({
  String query,
  DiscoveryPurpose? purpose,
  String? city,
  String? area,
  String min,
  String max,
  int? beds,
  int? baths,
  String? type,
  Set<String> amenities,
  bool reviewBudget,
});

_Case _c(
  String query, {
  DiscoveryPurpose? purpose,
  String? city,
  String? area,
  String min = '',
  String max = '',
  int? beds,
  int? baths,
  String? type,
  Set<String> amenities = const {},
  bool reviewBudget = false,
}) => (
  query: query,
  purpose: purpose,
  city: city,
  area: area,
  min: min,
  max: max,
  beds: beds,
  baths: baths,
  type: type,
  amenities: amenities,
  reviewBudget: reviewBudget,
);

const _rent = DiscoveryPurpose.rent;
const _sale = DiscoveryPurpose.sale;

// Everyday phrasing written by the developer before running the interpreter.
// This is a regression set, not an independent relevance evaluation. Four
// expectations changed after the first run: a price without a stated bound and
// amounts in thousands keep the existing prompt to review the budget.
final _cases = [
  _c(
    'بدي استأجر شقة ٣ نوم بخلدا',
    purpose: _rent,
    area: 'Khalda',
    beds: 3,
    type: 'apartment',
  ),
  _c(
    'شقة ٢ نوم و٢ حمام بعبدون',
    area: 'Abdoun',
    beds: 2,
    baths: 2,
    type: 'apartment',
  ),
  _c(
    'شقة للايجار بالجبيهة لحد ٤٠٠ ليرة',
    purpose: _rent,
    area: 'Jubeiha',
    max: '400',
    type: 'apartment',
  ),
  _c(
    'استوديو مفروش للايجار بعمان ٢٥٠ ليرة',
    purpose: _rent,
    city: 'Amman',
    reviewBudget: true,
    type: 'studio',
    amenities: {'furnished'},
  ),
  _c(
    'شقة للايجار من ٣٠٠ ل ٤٥٠ دينار',
    purpose: _rent,
    min: '300',
    max: '450',
    type: 'apartment',
  ),
  _c(
    'flat to rent in Abdoun 300-450 jod',
    purpose: _rent,
    area: 'Abdoun',
    min: '300',
    max: '450',
    type: 'apartment',
  ),
  _c(
    'شقة للبيع بدابوق تحت ٩٠ الف',
    purpose: _sale,
    area: 'Dabouq',
    reviewBudget: true,
    type: 'apartment',
  ),
  _c(
    'apartment for sale in Khalda under 90k',
    purpose: _sale,
    area: 'Khalda',
    reviewBudget: true,
    type: 'apartment',
  ),
  _c(
    'فيلا للبيع فوق ٣٠٠ ألف دينار',
    purpose: _sale,
    reviewBudget: true,
    type: 'villa',
  ),
  _c(
    'بيت للإيجار بإربد ثلاث غرف وحمامين',
    purpose: _rent,
    city: 'Irbid',
    beds: 3,
    baths: 2,
    type: 'house',
  ),
  _c(
    'شقة غرفتين وصالة بالشميساني مع اسانسير',
    area: 'Shmeisani',
    beds: 2,
    type: 'apartment',
    amenities: {'elevator'},
  ),
  _c(
    'شقة مع كراج وبلكونة بالصويفية',
    area: 'Sweifieh',
    type: 'apartment',
    amenities: {'parking', 'balcony'},
  ),
  _c(
    'one bedroom flat in Shmeisani with a lift',
    area: 'Shmeisani',
    beds: 1,
    type: 'apartment',
    amenities: {'elevator'},
  ),
  _c(
    'looking to rent a 2br in Jabal Amman, max 600 jd',
    purpose: _rent,
    area: 'Jabal Amman',
    max: '600',
    beds: 2,
  ),
  _c(
    'unfurnished flat for rent in Zarqa',
    purpose: _rent,
    city: 'Zarqa',
    type: 'apartment',
  ),
  _c(
    'شقة فاضية مش مفروشة للايجار بالزرقا',
    purpose: _rent,
    city: 'Zarqa',
    type: 'apartment',
  ),
];

// Added with the change to hold its limits.
final _boundaries = [
  _c('شقة بدون مصعد ٣ غرف بعبدون', area: 'Abdoun', beds: 3, type: 'apartment'),
  _c('شقة بدون مصعد او موقف بعمان', type: 'apartment'),
  _c('مش للايجار، للبيع بخلدا', purpose: _sale, area: 'Khalda'),
  _c(
    'شقة للايجار لحد ٤٠٠ ليرة سورية',
    purpose: _rent,
    reviewBudget: true,
    type: 'apartment',
  ),
  _c('flat for rent 2-3 bedrooms', purpose: _rent, beds: 3, type: 'apartment'),
  _c('rent flat, call 079-555', purpose: _rent, type: 'apartment'),
  _c(
    'rent flat 450-300 jod',
    purpose: _rent,
    reviewBudget: true,
    type: 'apartment',
  ),
];

// Found by a separate review. A number that belongs to rooms, area, a street,
// a floor or a lease length must never become a budget without a prompt.
final _reviewed = [
  _c(
    'flat for rent 2-3 bedrooms 400 jod',
    purpose: _rent,
    beds: 3,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار ٢-٣ غرف ٤٠٠ دينار',
    purpose: _rent,
    beds: 3,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'flat for rent circle 7 - 400 jod',
    purpose: _rent,
    area: '7th Circle',
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار الدوار 7 - 400 دينار',
    purpose: _rent,
    area: '7th Circle',
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار طابق 3 - 400 دينار',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار من ٢ ل٣ غرف ٤٠٠ دينار',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c('شقة للايجار من ٦ ل ١٢ شهر', purpose: _rent, type: 'apartment'),
  _c('شقة للايجار من ٦ الى ١٢ شهر', purpose: _rent, type: 'apartment'),
  _c(
    'flat for rent from 6 to 12 months under 400 jod',
    purpose: _rent,
    max: '400',
    type: 'apartment',
  ),
  _c(
    'شقة للايجار ٣٠٠-٤٥٠ ليرة سوري',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار من ٣٠٠ ل ٤٥٠ ليرة سوري',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c('شقة بدون مصعد، او موقف بعمان', type: 'apartment'),
  _c('شقة بدون موقف سيارات و٣ غرف', beds: 3, type: 'apartment'),
  _c(
    'flat for rent floor 3-400 jod',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار لحد ٤٠٠ ل ١٢ شهر',
    purpose: _rent,
    type: 'apartment',
    max: '400',
  ),
  _c(
    'شقة للايجار لحد ٤٥٠ و٣ شهور تامين',
    purpose: _rent,
    type: 'apartment',
    max: '450',
  ),
  _c(
    'flat for rent under 450 - 12 months',
    purpose: _rent,
    type: 'apartment',
    max: '450',
  ),
  _c(
    'شقة للايجار ابتداء من ٣٠٠ ل ١٢ شهر',
    purpose: _rent,
    type: 'apartment',
    min: '300',
  ),
  _c('للبيع لحد 90000 و 2 سنة', purpose: DiscoveryPurpose.sale, max: '90000'),
  _c(
    'شقة للايجار من ٢ ل ٣ اشخاص',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار من ٥ ل ١٠ دقايق من الجامعة',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار طابق من ١ ل ٣ بسعر ٤٠٠ دينار',
    purpose: _rent,
    type: 'apartment',
    reviewBudget: true,
  ),
  _c(
    'شقة للايجار ابتداء من ٣٠٠ و٣ غرف',
    purpose: _rent,
    type: 'apartment',
    min: '300',
    beds: 3,
  ),
  _c(
    'شقة للايجار ابتداء من ٣٠٠ و٢ حمام',
    purpose: _rent,
    type: 'apartment',
    min: '300',
    baths: 2,
  ),
];

// Joins a price to another numbered fact in many ways. The budget must be the
// stated price, or be empty with a prompt.
void _checkCombinations() {
  const facts = [
    '3 غرف', '٣ غرف', '2 حمام', '120 متر', 'طابق 3', '6 شهور', '12 شهر', //
    '2 سنة', '3 bedrooms', '120 sqm', 'floor 3', '12 months', '2 years',
  ];
  const joins = [' ', ' و ', ' و', ' ل ', ' ل', ' - ', ', ', '، ', ' and '];
  const prices = {
    'لحد 450': ('', '450'),
    'under 450': ('', '450'),
    'ابتداء من 300': ('300', ''),
    'at least 300': ('300', ''),
    'من 300 الى 450': ('300', '450'),
    'between 300 and 450': ('300', '450'),
    '300-450 jod': ('300', '450'),
    '450 دينار': ('', ''),
  };
  final wrong = <String>[];
  for (final MapEntry(key: price, value: expected) in prices.entries) {
    for (final fact in facts) {
      for (final join in joins) {
        for (final q in ['$price$join$fact', '$fact$join$price']) {
          final r = interpretListingSearch('apartment for rent $q');
          final prompted = r.issues.contains(ListingSearchIssue.budget);
          final empty = r.min.isEmpty && r.max.isEmpty;
          if ((r.min, r.max) != expected && !(empty && prompted)) {
            wrong.add('$q => ${r.min}..${r.max}');
          }
        }
      }
    }
  }
  expect(wrong, isEmpty);
}

void main() {
  test('a price stays intact beside another number', _checkCombinations);

  for (final c in [..._cases, ..._boundaries, ..._reviewed]) {
    test(c.query, () {
      final r = interpretListingSearch(c.query);
      expect(
        {
          'purpose': r.purpose,
          'city': r.city,
          'area': r.neighborhood,
          'min': r.min,
          'max': r.max,
          'beds': r.minBedrooms,
          'baths': r.minBathrooms,
          'type': r.propertyType,
          'amenities': r.amenities,
          'reviewBudget': r.issues.contains(ListingSearchIssue.budget),
        },
        {
          'purpose': c.purpose,
          'city': c.city,
          'area': c.area,
          'min': c.min,
          'max': c.max,
          'beds': c.beds,
          'baths': c.baths,
          'type': c.type,
          'amenities': c.amenities,
          'reviewBudget': c.reviewBudget,
        },
      );
    });
  }
  for (final query in [
    'apartment for rent 100-120 sqm 500 jd',
    'شقة للايجار من ١٠٠ ل١٥٠ متر ٤٠٠ دينار',
    'شقة للايجار ابتداء من 100 الى 150 متر',
    'شقة للايجار ابتداء من ١٠٠ ل١٥٠ متر',
    'شقة للايجار ابتداء من ٢ الى ٣ غرف',
    'شقة للايجار ابتداءً من ١٠٠ الى ١٥٠ متر لحد ٤٠٠ دينار',
    'flat for rent min 2, max 3 bedrooms under 400 jod',
    'flat for rent at least 2, preferably 3 bedrooms, 400 jod',
    'flat for rent floors above 3, 400 jod',
    'house for sale under 90, 000 jod',
  ]) {
    test('asks for a budget review: $query', () {
      final r = interpretListingSearch(query);
      expect((r.min, r.max), ('', ''));
      expect(r.issues, contains(ListingSearchIssue.budget));
    });
  }
}
