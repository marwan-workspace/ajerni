/// Parses JOD decimal text directly into integer fils. Sale prices and
/// discovery bounds allow twelve integral digits, monthly rent allows ten.
int? parseJodFils(String text, {bool allowSalePrice = false}) {
  final parts = _jod.firstMatch(text);
  if (parts == null || (!allowSalePrice && parts[1]!.length > 10)) return null;
  return int.parse(parts[1]!) * 1000 +
      int.parse((parts[2] ?? '').padRight(3, '0'));
}

final _jod = RegExp(r'^(0|[1-9]\d{0,11})(?:\.(\d{1,3}))?$');
