/// Arabic names of the places the search understands. Listings may store
/// either spelling, so a search for one also finds the other.
const placeNamesAr = {
  'Amman': 'عمّان',
  'Irbid': 'إربد',
  'Zarqa': 'الزرقاء',
  'Aqaba': 'العقبة',
  'Madaba': 'مادبا',
  'Salt': 'السلط',
  'Jerash': 'جرش',
  'Mafraq': 'المفرق',
  'Karak': 'الكرك',
  'Ajloun': 'عجلون',
  'Tafilah': 'الطفيلة',
  'Ma’an': 'معان',
  '7th Circle': 'الدوار السابع',
  'Jabal Amman': 'جبل عمّان',
  'Abdoun': 'عبدون',
  'Sweifieh': 'الصويفية',
  'Khalda': 'خلدا',
  'Dabouq': 'دابوق',
  'Shmeisani': 'الشميساني',
  'Jubeiha': 'الجبيهة',
  'Abdali': 'العبدلي',
  'Jabal Al-Weibdeh': 'جبل اللويبدة',
  'Deir Ghbar': 'دير غبار',
  'Marj El Hamam': 'مرج الحمام',
  'Um Uthaina': 'أم أذينة',
  'Al Rabieh': 'الرابية',
  "Tla' Ali": 'تلاع العلي',
  'Tabarboor': 'طبربور',
  'Shafa Badran': 'شفا بدران',
  'Mecca Street': 'شارع مكة',
};

String _plain(String text) => text
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'[\u064b-\u065f\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه');

/// A stored place name in the reader's language; unknown names stay as stored.
String placeName(String stored, {required bool arabic}) {
  final plain = _plain(stored);
  for (final MapEntry(key: en, value: ar) in placeNamesAr.entries) {
    if (_plain(en) == plain || _plain(ar) == plain) return arabic ? ar : en;
  }
  return stored;
}

/// [query] itself plus the other-language spelling when it is a known place.
List<String> placeSpellings(String query) {
  final plain = _plain(query);
  return [
    query.trim().toLowerCase(),
    for (final MapEntry(key: en, value: ar) in placeNamesAr.entries)
      if (_plain(en) == plain || _plain(ar) == plain) ...[en.toLowerCase(), ar.toLowerCase()],
  ];
}
