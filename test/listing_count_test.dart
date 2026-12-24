import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('discovery result counts agree with the language and quantity', () {
    const en = AppLocalizations(Locale('en'));
    const ar = AppLocalizations(Locale('ar'));
    expect(en.homesCount(1), '1 home');
    expect(en.homesCount(20), '20 homes');
    expect(ar.homesCount(0), 'العقارات (0)');
    expect(ar.homesCount(1), 'عقار واحد');
    expect(ar.homesCount(2), 'عقاران');
    expect(ar.homesCount(3), '3 عقارات');
    expect(ar.homesCount(20), '20 عقاراً');
    expect(ar.homesCount(103), '103 عقارات');
  });
}
