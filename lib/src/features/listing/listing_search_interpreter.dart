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
    this.minBedrooms,
    this.minBathrooms,
    this.minAreaSqm,
    this.maxAreaSqm,
    this.propertyType,
    this.issues = const {},
  });

  final DiscoveryPurpose? purpose;
  final String? city;
  final String? neighborhood;
  final String min;
  final String max;
  final Set<String> amenities;
  final int? minBedrooms;
  final int? minBathrooms;
  final int? minAreaSqm;
  final int? maxAreaSqm;
  final String? propertyType;
  final Set<ListingSearchIssue> issues;

  bool get hasBudget => min.isNotEmpty || max.isNotEmpty;
  bool get hasFilters =>
      purpose != null ||
      city != null ||
      neighborhood != null ||
      amenities.isNotEmpty ||
      minBedrooms != null ||
      minBathrooms != null ||
      minAreaSqm != null ||
      maxAreaSqm != null ||
      propertyType != null;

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
    final applyArea = manual.minAreaSqm == null && manual.maxAreaSqm == null;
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
      minBedrooms: manual.minBedrooms ?? minBedrooms,
      minBathrooms: manual.minBathrooms ?? minBathrooms,
      minAreaSqm: applyArea ? minAreaSqm : manual.minAreaSqm,
      maxAreaSqm: applyArea ? maxAreaSqm : manual.maxAreaSqm,
      propertyType: manual.propertyType ?? propertyType,
    );
  }
}

const _cities = {
  'Amman': r'amman|عمان',
  'Irbid': r'irbid|اربد',
  'Zarqa': r'zarqa|الزرقاء?|زرقاء',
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
  'elevator': r'elevator|lift|ب?مصعد|ب?اصنصير|ب?اسانسير',
  'balcony': r'balcony|شرف[هة]|بلكون(?:[هة])?',
  'air_conditioning': r'air[ -]condition(?:ing|ed)|a/c|ac|تكييف|مكيف[هة]?',
};

const _propertyTypes = {
  'apartment': r'apartments?|flats?|شقق|شق[هة]',
  'studio': r'studios?|استوديو|ستوديو',
  'villa': r'villas?|فيل[اآ]|فلل',
  'house': r'houses?|homes?|بيت|بيوت|منزل|منازل|دار',
  'duplex': r'duplex(?:es)?|دوبلكس|دوبليكس',
  'penthouse': r'penthouses?|بنتهاوس|روف',
  'office': r'offices?|مكتب|مكاتب',
  'commercial': r'commercial|shops?|stores?|تجاري[هة]?|محل(?:ات)?',
};

final _bedroomNumeric = RegExp(
  r'(?:^|[^' +
      _letters +
      r'])و?([0-9]{1,2})\s*[- ]?(?:bedrooms?|beds?|br|rooms?|غرف(?:ة|ه)?(?:\s+نوم)?|نوم)(?![a-z0-9\u0621-\u064a])',
);
final _bedroomDualAr = RegExp(
  r'(?:^|[^' + _letters + r'])و?ب?غرفتين(?:\s+نوم)?(?![a-z0-9\u0621-\u064a])',
);
final _bedroomSingleAr = RegExp(
  r'(?:^|[^' +
      _letters +
      r'])و?ب?غرف[هة]\s+(?:نوم|واحد[هة])(?![a-z0-9\u0621-\u064a])',
);

final _bathroomNumeric = RegExp(
  r'(?:^|[^' +
      _letters +
      r'])و?([0-9]{1,2})\s*[- ]?(?:bathrooms?|baths?|حمام(?:ات)?)(?![a-z0-9\u0621-\u064a])',
);
final _bathroomDualAr = RegExp(
  r'(?:^|[^' + _letters + r'])و?ب?حمامين(?![a-z0-9\u0621-\u064a])',
);
final _bathroomSingleAr = RegExp(
  r'(?:^|[^' + _letters + r'])و?ب?حمام\s+واحد(?![a-z0-9\u0621-\u064a])',
);

const _areaUnit =
    r'(?:square\s*(?:meters?|metres?)|sq\.?\s*m|sqm|m²|m2|متر(?:ا)?(?:\s+مربع)?|م²|م2)';
final _areaRange = RegExp(
  r'(?:between|from|(?:ما\s+)?بين|من)\s+([0-9]{2,5})\s*(?:' +
      _areaUnit +
      r')?\s*(?:and|to|الى|الي|ل|و)\s*([0-9]{2,5})\s*' +
      _areaUnit +
      r'(?![a-z0-9\u0621-\u064a])',
);
final _areaMin = RegExp(
  r'(?:over|above|at least|minimum|min|اكثر من|فوق|حد ادني|علي الاقل)\s+([0-9]{2,5})\s*' +
      _areaUnit +
      r'(?![a-z0-9\u0621-\u064a])',
);
final _areaMax = RegExp(
  r'(?:under|below|up to|at most|maximum|max|اقل من|تحت|ب?حد اقصي)\s+([0-9]{2,5})\s*' +
      _areaUnit +
      r'(?![a-z0-9\u0621-\u064a])',
);
final _areaStandalone = RegExp(
  r'(?:^|[^' +
      _letters +
      r'])([0-9]{2,5})\s*' +
      _areaUnit +
      r'(?![a-z0-9\u0621-\u064a])',
);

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

bool _isNegated(String text, int start, {bool amenityEndsNegation = false}) {
  final boundary = _clauseBoundary
      .allMatches(text)
      .takeWhile((match) => match.start <= start)
      .lastOrNull;
  final clause = text.substring(boundary?.end ?? 0, start + 1);
  final scope = _scope.allMatches(clause).lastOrNull;
  if (scope?.namedGroup('negative') == null) return false;
  return !amenityEndsNegation ||
      !_negatedAmenity.hasMatch(clause.substring(scope!.end));
}

bool _positiveMention(
  String text,
  String words, {
  bool amenityEndsNegation = false,
}) => _words(words)
    .allMatches(text)
    .any(
      (match) => !_isNegated(
        text,
        match.start,
        amenityEndsNegation: amenityEndsNegation,
      ),
    );

// In "مش مفروشة للايجار", the negation belongs to the amenity alone. A
// conjunction may extend it, so those phrases remain negated. A room count
// joined to و, as in "بدون مصعد و٣ غرف", is a separate request.
final _negatedAmenity = RegExp(
  // The lookahead and backreference keep the longest amenity, so a following
  // conjunction cannot be missed by matching a shorter form.
  r'^\s*(?=((?:' +
      _amenities.values.join('|') +
      r'|فرش)(?=[^' +
      _letters +
      r'])))\1(?!\s*[,،]?\s*(?:(?:or|and|nor|او)(?:\s|$)|و))',
);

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
const _unit = r'(?:jod|jd|دينار(?: اردني)?|لير(?:ة|ه|ات)|د[.]ا)';
final _range = RegExp(
  r'(?:between|from|(?:ما\s+)?بين|من)\s+(' +
      _amount +
      r')\s*(?:' +
      _unit +
      r')?\s*(?:and|to|الى|الي|ل|و)\s*(' +
      _amount +
      r')(?![0-9]|[.,][0-9])',
);
// A dash can join many kinds of numbers. Require a stated currency and no
// spaces, because a spaced dash often separates a floor or street number. A
// lower bound under 100 is more likely one of those numbers than a rent.
final _dashRange = RegExp(
  '((?=[0-9]{3}|[0-9]+,)$_amount)[-–]($_amount)\\s*$_unit(?![$_letters])',
);
// Lease lengths such as "6 to 12 months" are not budgets. The boundary comes
// first so that a match cannot start inside a price, as in "450 و 6 شهور".
final _duration = RegExp(
  r'(?<![0-9.,])(?:[0-9]{1,2}\s*(?:-|–|and|to|الى|الي|ل|و)\s*)?(?<![0-9.,])[0-9]{1,2}\s*-?\s*(?:months?|years?|weeks?|days?|شهر(?:ين)?|شهور|اشهر|سن[ةه]|سنوات|سنين|اسبوع|اسابيع|يوم|ايام)(?![' +
      _letters +
      r'])',
);
final _upper = RegExp(
  r'(?:under|below|up to|at most|no more than|maximum|max|budget|اقل من|تحت|لحد|حتي|ب?حد اقصي|ميزانيتي|(?:^|[^' +
      _letters +
      r'])' +
      _arabicMaximum +
      r')\s*[:=]?\s*(' +
      _amount +
      r')(?![0-9]|[.,][0-9])',
);
final _lower = RegExp(
  r'(?:over|above|at least|minimum|min|اكثر من|فوق|حد ادني|ابتداء من)\s*[:=]?\s*(' +
      _amount +
      r')(?![0-9]|[.,][0-9])',
);
final _quoted = RegExp('($_amount)\\s*$_unit');
// "ابتداء من 300" can be a minimum price, so it does not start an area range
// here. _budget asks for a review when it does belong to an area or room range.
final _minimumBeforeMeasurement = RegExp(
  r'ابتداء من\s+[0-9.,]+\s*(?:to|الى|الي|ل)\s+$',
);
final _measurement = RegExp(
  r'(?:(?:between|from|(?:ما\s+)?بين|(?<!ابتداء )من)\s+' +
      _amount +
      r'\s*(?:' +
      _areaUnit +
      r')?\s*(?:and|to|الى|الي|ل|و)\s+)?' +
      r'(?:(?:over|above|at least|minimum|min|under|below|up to|at most|maximum|max|اكثر من|فوق|حد ادني|علي الاقل|اقل من|تحت|ب?حد اقصي)\s+)?' +
      _amount +
      r'\s*[- ]?(?:bedrooms?|beds?|br|rooms?|bathrooms?|baths?|square (?:meters?|metres?|feet)|sq\.?\s*(?:m|ft)|sqm|m²|m2|غرف(?:ة|ه|تين)?|نوم|حمام(?:ات|ين)?|متر(?:ا)?(?:\s+مربع)?|م²|م2)' +
      r'(?![' +
      _letters +
      r'])',
);
final _spelledJod = RegExp(
  r'(?:^|\s)(?:مية|مئة|مائه|الف|مليون|عشرين|ثلاثين|اربعين|خمسين|ستين|سبعين|ثمانين|تسعين)(?:\s+و?(?:عشرين|ثلاثين|اربعين|خمسين|ستين|سبعين|ثمانين|تسعين))?\s+(?:دينار|لير[ةه])(?:\s|$)',
);
final _foreign = RegExp(r'[$€£]').hasMatch;

// Convert count words only immediately before room units. Other numbers,
// including written prices, must retain their existing interpretation.
const _roomCounts = {
  'one': '1',
  'two': '2',
  'three': '3',
  'four': '4',
  'five': '5',
  'six': '6',
  'ثلاث': '3',
  'ثلاثة': '3',
  'ثلاثه': '3',
  'اربع': '4',
  'اربعة': '4',
  'اربعه': '4',
  'خمس': '5',
  'خمسة': '5',
  'خمسه': '5',
  'ست': '6',
  'ستة': '6',
  'سته': '6',
};
final _spokenRoomCount = RegExp(
  '(^|[^$_letters])(?:و)?(${_roomCounts.keys.join('|')})'
  r'(?=[ -](?:bedrooms?|beds?|br|rooms?|bathrooms?|baths?|غرف|حمامات)'
  '(?![$_letters]))',
);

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
      .replaceAllMapped(
        _spokenRoomCount,
        (match) => '${match[1]}${_roomCounts[match[2]]!}',
      )
      .trim();
}

ListingSearchSuggestion interpretListingSearch(String source) {
  final text = _normalize(source);
  if (text.isEmpty) return const ListingSearchSuggestion();
  final rent = _positiveMention(
    text,
    r'rent|rental|monthly|للايجار|است[يئ]جار|ايجار|شهري(?:ا)?|(?:بدي|بدنا|اريد(?: ان)?|نريد(?: ان)?)\s+(?:استاجر|نستاجر)',
    amenityEndsNegation: true,
  );
  final sale = _positiveMention(
    text,
    r'buy|sale|selling|للبيع|بيع|شراء|اشتري|نشتري',
    amenityEndsNegation: true,
  );
  // "Jabal Amman" denotes one neighborhood, not an explicit city filter.
  final cityText = text.replaceAll(
    RegExp(r'\b(?:jabal amman)\b|جبل عمان'),
    ' ',
  );
  final city = _cities.entries
      .where(
        (entry) => _positiveMention(
          cityText,
          'و?ب?(?:${entry.value})',
          amenityEndsNegation: true,
        ),
      )
      .map((entry) => entry.key)
      .toList();
  final neighborhood = _neighborhoods.entries
      .where(
        (entry) => _positiveMention(
          text,
          'و?ب?(?:${entry.value})',
          amenityEndsNegation: true,
        ),
      )
      .map((entry) => entry.key)
      .toList();
  final amenities = _amenities.entries
      .where((entry) => _positiveMention(text, 'و?(?:${entry.value})'))
      .map((entry) => entry.key)
      .toSet();
  final propertyTypes = _propertyTypes.entries
      .where((entry) => _positiveMention(text, 'و?(?:${entry.value})'))
      .map((entry) => entry.key)
      .toList();
  final minBedrooms = _extractCount(
    text,
    _bedroomNumeric,
    _bedroomDualAr,
    _bedroomSingleAr,
  );
  final minBathrooms = _extractCount(
    text,
    _bathroomNumeric,
    _bathroomDualAr,
    _bathroomSingleAr,
  );
  final area = _extractArea(text);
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
    minBedrooms: minBedrooms,
    minBathrooms: minBathrooms,
    minAreaSqm: area.min,
    maxAreaSqm: area.max,
    propertyType: propertyTypes.length == 1 ? propertyTypes.single : null,
    issues: Set.unmodifiable({
      if (rent && sale) ListingSearchIssue.purpose,
      if (city.length > 1) ListingSearchIssue.city,
      if (neighborhood.length > 1) ListingSearchIssue.neighborhood,
      if (budget.uncertain) ListingSearchIssue.budget,
    }),
  );
}

final _propertyTypeWord = RegExp(
  r'(?:^|[^' +
      _letters +
      r'])(?:' +
      _propertyTypes.values.join('|') +
      r')(?=$|[^' +
      _letters +
      r'])',
);

bool _isSpecNegated(String text, int start) {
  final boundary = _clauseBoundary
      .allMatches(text)
      .takeWhile((match) => match.start <= start)
      .lastOrNull;
  final clause = text.substring(boundary?.end ?? 0, start + 1);
  final lastScope = _scope.allMatches(clause).lastOrNull;
  if (lastScope?.namedGroup('negative') == null) return false;
  final afterNeg = clause.substring(lastScope!.end);
  return !_propertyTypeWord.hasMatch(afterNeg) &&
      !_negatedAmenity.hasMatch(afterNeg);
}

int? _extractCount(
  String text,
  RegExp numeric,
  RegExp dualAr,
  RegExp singleAr,
) {
  for (final match in numeric.allMatches(text)) {
    if (_isSpecNegated(text, match.start)) continue;
    final value = int.tryParse(match[1]!);
    if (value != null && value >= 0 && value <= 20) return value;
  }
  for (final match in dualAr.allMatches(text)) {
    if (!_isSpecNegated(text, match.start)) return 2;
  }
  for (final match in singleAr.allMatches(text)) {
    if (!_isSpecNegated(text, match.start)) return 1;
  }
  return null;
}

({int? min, int? max}) _extractArea(String text) {
  int? clamp(String? raw) {
    final value = raw == null ? null : int.tryParse(raw);
    if (value == null || value < 10 || value > 10000) return null;
    return value;
  }

  for (final match in _areaRange.allMatches(text)) {
    if (_isSpecNegated(text, match.start)) continue;
    final lo = clamp(match[1]);
    final hi = clamp(match[2]);
    if (lo != null && hi != null && lo <= hi) return (min: lo, max: hi);
  }
  int? minArea;
  int? maxArea;
  for (final match in _areaMin.allMatches(text)) {
    if (_isSpecNegated(text, match.start)) continue;
    minArea ??= clamp(match[1]);
  }
  for (final match in _areaMax.allMatches(text)) {
    if (_isSpecNegated(text, match.start)) continue;
    maxArea ??= clamp(match[1]);
  }
  if (minArea != null || maxArea != null) {
    if (minArea != null && maxArea != null && minArea > maxArea) {
      return (min: null, max: null);
    }
    return (min: minArea, max: maxArea);
  }
  for (final match in _areaStandalone.allMatches(text)) {
    if (_isSpecNegated(text, match.start)) continue;
    final value = clamp(match[1]);
    if (value != null) return (min: value, max: null);
  }
  return (min: null, max: null);
}

({String min, String max, bool uncertain}) _budget(String text) {
  const empty = (min: '', max: '', uncertain: false);
  const unclear = (min: '', max: '', uncertain: true);
  if (_spelledJod.hasMatch(text)) return unclear;
  // Avoid reading a floor area or a bedroom count as a JOD amount.
  // The bar stops a leftover number from joining the next price as a range.
  if (_measurement
      .allMatches(text)
      .any(
        (match) =>
            _minimumBeforeMeasurement.hasMatch(text.substring(0, match.start)),
      )) {
    return unclear;
  }
  text = text.replaceAll(_measurement, ' | ').replaceAll(_duration, ' | ');
  if (!RegExp(r'[0-9]').hasMatch(text)) return empty;
  if (_foreign(text) ||
      _words(
        r'usd|eur|sar|aed|gbp|dollars?|euros?|riyals?|دولار|يورو|ريال|درهم|لير(?:ة|ه|ات)\s+(?:سوري|لبناني|تركي)[ةه]?',
      ).hasMatch(text)) {
    return unclear;
  }
  if (_words(r'thousand|million|الف|الاف|مليون').hasMatch(text) ||
      RegExp(r'[0-9]\s*k\b').hasMatch(text)) {
    return unclear;
  }
  if ([_range, _dashRange, _upper, _lower].any(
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
  final ranges = [..._range.allMatches(text), ..._dashRange.allMatches(text)];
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
  // A limit below 100 usually counts people, rooms, minutes or floors.
  final limits = range == null ? [min, max] : [max];
  if (limits.any((value) => value.isNotEmpty && double.parse(value) < 100)) {
    return unclear;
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
