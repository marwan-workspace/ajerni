import '../../data/repositories/public_listings_repository.dart';

enum ListingSearchIssue { purpose, city, neighborhood, budget }

class ListingSearchSuggestion {
  const ListingSearchSuggestion({
    this.purpose,
    this.city,
    this.neighborhood,
    this.min = '',
    this.max = '',
    this.amenities = const {},
    this.issues = const {},
  });

  final DiscoveryPurpose? purpose;
  final String? city;
  final String? neighborhood;
  final String min;
  final String max;
  final Set<String> amenities;
  final Set<ListingSearchIssue> issues;

  bool get hasBudget => min.isNotEmpty || max.isNotEmpty;
  bool get hasFilters =>
      purpose != null ||
      city != null ||
      neighborhood != null ||
      amenities.isNotEmpty;

  PublicListingQuery fillEmpty(PublicListingQuery manual) {
    final effectivePurpose = manual.purpose == DiscoveryPurpose.all
        ? purpose ?? DiscoveryPurpose.all
        : manual.purpose;
    final applyBudget =
        effectivePurpose != DiscoveryPurpose.all &&
        !issues.contains(ListingSearchIssue.purpose) &&
        (purpose == null || purpose == effectivePurpose) &&
        manual.min.isEmpty &&
        manual.max.isEmpty;
    final neighborhoodMatchesCity =
        manual.city.isEmpty ||
        city == null ||
        manual.city.toLowerCase() == city!.toLowerCase();
    return PublicListingQuery(
      purpose: effectivePurpose,
      city: manual.city.isEmpty ? city ?? '' : manual.city,
      neighborhood: manual.neighborhood.isEmpty && neighborhoodMatchesCity
          ? neighborhood ?? ''
          : manual.neighborhood,
      min: applyBudget ? min : manual.min,
      max: applyBudget ? max : manual.max,
      amenities: manual.amenities.isEmpty ? amenities : manual.amenities,
      radius: manual.radius,
    );
  }
}

const _cities = {
  'Amman': r'amman|عمان',
  'Irbid': r'irbid|اربد',
  'Zarqa': r'zarqa|الزرقاء|زرقاء',
  'Aqaba': r'aqaba|العقبه|العقبة',
  'Madaba': r'madaba|مادبا',
  'Salt': r'as salt|salt|السلط',
  'Jerash': r'jerash|جرش',
  'Mafraq': r'mafraq|المفرق',
  'Karak': r'karak|الكرك',
  'Ajloun': r'ajloun|عجلون',
  'Tafilah': r'tafilah|الطفيله|الطفيلة',
  'Ma’an': r'maan|ma.an|معان',
};

const _neighborhoods = {
  '7th Circle':
      r'7th circle|seventh circle|circle 7|الدوار السابع|دوار السابع|الدوار 7|دوار 7',
  'Jabal Amman': r'jabal amman|جبل عمان',
  'Abdoun': r'abdoun|عبدون',
  'Sweifieh': r'sweifieh|swefieh|الصويفيه|الصويفية',
  'Khalda': r'khalda|خلدا',
  'Dabouq': r'dabouq|دابوق',
  'Shmeisani': r'shmeisani|الشميساني',
  'Jubeiha': r'jub(?:ei|ai|ay)ha|الجبيهه|الجبيهة',
};

const _amenities = {
  'furnished': r'furnished|مفروش[هة]?|مؤثث[هة]?',
  'parking':
      r'parking|garage|ب?موقف(?: سيارات)?|ب?مواقف(?: سيارات)?|كراج|جراج|باركنج',
  'elevator': r'elevator|lift|ب?مصعد|ب?اصنصير',
  'balcony': r'balcony|شرف[هة]|بلكون(?:[هة])?',
  'air_conditioning': r'air[ -]condition(?:ing|ed)|a/c|ac|تكييف|مكيف[هة]?',
};

const _letters = r'a-z0-9\u0621-\u064a';
// Keys come exclusively from the fixed dictionaries and patterns below.
final _wordPatterns = <String, RegExp>{};
RegExp _words(String alternatives) => _wordPatterns.putIfAbsent(
  alternatives,
  () => RegExp('(?:^|[^$_letters])(?:$alternatives)(?=\$|[^$_letters])'),
);

final _clauseBoundary = RegExp(
  r'،\s*(?=(?:ايجار|للايجار|بيع|للبيع|شراء)(?:\s|$))'
  r'|[,،]\s*(?=(?:under|below|up to|at most|over|above|between|budget|بحد اقصي|حتي|اقل من|تحت)(?:\s|[:=]))',
);

bool _isNegated(String text, int start) {
  final boundary = _clauseBoundary
      .allMatches(text)
      .takeWhile((match) => match.start <= start)
      .lastOrNull;
  final clause = text.substring(boundary?.end ?? 0, start + 1);
  return _scope.allMatches(clause).lastOrNull?.namedGroup('negative') != null;
}

bool _positiveMention(String text, String words) => _words(
  words,
).allMatches(text).any((match) => !_isNegated(text, match.start));

const _arabicMaximum =
    r'(?:(?:بسعر\s+ما|لا)\s+(?:(?:يزيد|تزيد)\s+عن|(?:يتجاوز|تتجاوز)(?:\s+عن)?)|ما\s+ب[يت]زيد\s+عن)';

final _scope = RegExp(
  r'(?:^|[\s,،;.!?])(?:' +
      _arabicMaximum +
      r'|no more than|ما\s+بين|(?<negative>no|not|without|و?(?:غير|بدون|بلا|مش|لا|ما))|but|with|(?<!not )in|(?<!مش )(?<!لا )في|و?(?:لكن|مع))(?=$|[\s,،;.!?])|[;.!?]',
);

// A negated amenity ends before an explicit new price clause, as in
// "مش مفروشة بحد أقصى ٣٧٥". A directly negated price stays uncertain.
final _amenityBeforePrice = RegExp(
  r'(?:^|\s)(?:' + _amenities.values.join('|') + r'|فرش)\s+(?:بسعر\s+)?$',
);
const _amount = r'[0-9]{1,12}(?:,[0-9]{3})*(?:\.[0-9]{1,3})?';
const _unit = r'(?:jod|jd|دينار(?: اردني)?|د[.]ا)';
final _range = RegExp(
  r'(?:between|from|(?:ما\s+)?بين|من)\s+(' +
      _amount +
      r')\s*(?:' +
      _unit +
      r')?\s*(?:and|to|الى|الي|و)\s*(' +
      _amount +
      r')(?![0-9.,])',
);
final _upper = RegExp(
  r'(?:under|below|up to|at most|no more than|maximum|max|budget|اقل من|تحت|لحد|حتي|ب?حد اقصي|ميزانيتي|(?:^|[^' +
      _letters +
      r'])' +
      _arabicMaximum +
      r')\s*[:=]?\s*(' +
      _amount +
      r')(?![0-9.,])',
);
final _lower = RegExp(
  r'(?:over|above|at least|minimum|min|اكثر من|فوق|حد ادني|ابتداء من)\s*[:=]?\s*(' +
      _amount +
      r')(?![0-9.,])',
);
final _quoted = RegExp('($_amount)\\s*$_unit');
final _measurement = RegExp(
  '$_amount'
  r'\s*[- ]?(?:bedrooms?|beds?|rooms?|bathrooms?|baths?|square (?:meters?|metres?|feet)|sq\.?\s*(?:m|ft)|m²|m2|غرف(?:ة|تين)?|حمام(?:ات|ين)?|متر(?:ا)?|م²|م2)'
  '(?![$_letters])',
);
final _spelledJod = RegExp(
  r'(?:^|\s)(?:مية|مئة|مائه|الف|مليون|عشرين|ثلاثين|اربعين|خمسين|ستين|سبعين|ثمانين|تسعين)(?:\s+و?(?:عشرين|ثلاثين|اربعين|خمسين|ستين|سبعين|ثمانين|تسعين))?\s+دينار(?:\s|$)',
);
final _foreign = RegExp(r'[$€£]').hasMatch;

String _normalize(String source) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  return source
      .toLowerCase()
      .replaceAllMapped(RegExp('[$eastern$persian]'), (match) {
        final digit = match[0]!;
        final index = eastern.indexOf(digit);
        return (index >= 0 ? index : persian.indexOf(digit)).toString();
      })
      .replaceAll(RegExp(r'[\u064b-\u065f\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('٫', '.')
      .replaceAll('٬', ',')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

ListingSearchSuggestion interpretListingSearch(String source) {
  final text = _normalize(source);
  if (text.isEmpty) return const ListingSearchSuggestion();
  final rent = _positiveMention(
    text,
    r'rent|rental|monthly|للايجار|است[يئ]جار|ايجار|شهري(?:ا)?|(?:بدي|بدنا|اريد(?: ان)?|نريد(?: ان)?)\s+(?:استاجر|نستاجر)',
  );
  final sale = _positiveMention(
    text,
    r'buy|sale|selling|للبيع|بيع|شراء|اشتري|نشتري',
  );
  // "Jabal Amman" denotes one neighborhood, not an explicit city filter.
  final cityText = text.replaceAll(
    RegExp(r'\b(?:jabal amman)\b|جبل عمان'),
    ' ',
  );
  final city = _cities.entries
      .where((entry) => _positiveMention(cityText, 'و?ب?(?:${entry.value})'))
      .map((entry) => entry.key)
      .toList();
  final neighborhood = _neighborhoods.entries
      .where((entry) => _positiveMention(text, 'و?ب?(?:${entry.value})'))
      .map((entry) => entry.key)
      .toList();
  final amenities = _amenities.entries
      .where((entry) => _positiveMention(text, 'و?(?:${entry.value})'))
      .map((entry) => entry.key)
      .toSet();
  final budget = _budget(text);
  return ListingSearchSuggestion(
    purpose: rent == sale
        ? null
        : (rent ? DiscoveryPurpose.rent : DiscoveryPurpose.sale),
    city: city.length == 1 ? city.single : null,
    neighborhood: neighborhood.length == 1 ? neighborhood.single : null,
    amenities: Set.unmodifiable(amenities),
    min: budget.min,
    max: budget.max,
    issues: Set.unmodifiable({
      if (rent && sale) ListingSearchIssue.purpose,
      if (city.length > 1) ListingSearchIssue.city,
      if (neighborhood.length > 1) ListingSearchIssue.neighborhood,
      if (budget.uncertain) ListingSearchIssue.budget,
    }),
  );
}

({String min, String max, bool uncertain}) _budget(String text) {
  const empty = (min: '', max: '', uncertain: false);
  const unclear = (min: '', max: '', uncertain: true);
  if (_spelledJod.hasMatch(text)) return unclear;
  // Avoid reading a floor area or a bedroom count as a JOD amount.
  text = text.replaceAll(_measurement, ' ');
  if (!RegExp(r'[0-9]').hasMatch(text)) return empty;
  if (_foreign(text) ||
      _words(
        r'usd|eur|sar|aed|gbp|dollars?|euros?|riyals?|دولار|يورو|ريال|درهم',
      ).hasMatch(text)) {
    return unclear;
  }
  if (_words(r'thousand|million|الف|الاف|مليون').hasMatch(text) ||
      RegExp(r'[0-9]\s*k\b').hasMatch(text)) {
    return unclear;
  }
  if ([_range, _upper, _lower].any(
    (pattern) => pattern
        .allMatches(text)
        .any(
          (match) =>
              _isNegated(text, match.start) &&
              !_amenityBeforePrice.hasMatch(text.substring(0, match.start)),
        ),
  )) {
    return unclear;
  }
  final ranges = _range.allMatches(text).toList();
  final lows = _lower
      .allMatches(text)
      .map((match) => match[1]!.replaceAll(',', ''))
      .toSet();
  final highs = _upper
      .allMatches(text)
      .map((match) => match[1]!.replaceAll(',', ''))
      .toSet();
  if (ranges.length > 1 ||
      lows.length > 1 ||
      highs.length > 1 ||
      (ranges.isNotEmpty && (lows.isNotEmpty || highs.isNotEmpty))) {
    return unclear;
  }
  final range = ranges.singleOrNull;
  final min = range?[1]?.replaceAll(',', '') ?? lows.singleOrNull ?? '';
  final max = range?[2]?.replaceAll(',', '') ?? highs.singleOrNull ?? '';
  if (min.isEmpty && max.isEmpty) {
    return _quoted.hasMatch(text) ? unclear : empty;
  }
  if (!PublicListingQuery(
    purpose: DiscoveryPurpose.rent,
    min: min,
    max: max,
  ).isValid) {
    return unclear;
  }
  return (min: min, max: max, uncertain: false);
}
