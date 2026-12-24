// The price screen against a fake backend: the rent reference shows the
// area comparables, and the sale estimate shows the dataset credit in Arabic.
import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/valuation/price_estimate_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json'},
);

Future<void> _open(
  WidgetTester tester,
  Locale locale,
  Map<String, Object> area,
  Map<String, Object> estimate,
) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final client = MockClient((request) async {
    final path = request.url.path;
    if (path == '/auth/v1/token') {
      return _json({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600});
    }
    if (path.endsWith('/profiles/me')) {
      return _json({'id': 'u1', 'full_name': 'Fixture Person', 'role': 'tenant', 'is_verified': false});
    }
    if (path.endsWith('/valuation/areas')) return _json([area]);
    if (path.endsWith('/valuation/estimate')) return _json(estimate);
    return http.Response('', 204);
  });
  final container = ProviderContainer(
    overrides: [
      connectedAccountsEnabledProvider.overrideWithValue(true),
      connectedAccountRepositoryProvider.overrideWithValue(
        ConnectedAccountRepository(
          ConnectedApi('https://api.ajerni.test/api/v1', client),
          ConnectedApi('https://auth.ajerni.test', client),
          'sb_publishable_fixture',
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  await container
      .read(authControllerProvider.notifier)
      .signIn('tenant@example.test', 'pw', role: UserRole.tenant);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.build(locale),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: const ValuationScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pick<T>(WidgetTester tester, Finder dropdown, String option) async {
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('rent reference shows the area comparables', (tester) async {
    await _open(
      tester,
      const Locale('en'),
      {'name': 'Khalda', 'mode': 'reference', 'bedrooms': [2], 'conditions': <String>[]},
      {
        'status': 'benchmark',
        'mode': 'reference',
        'jod': 375,
        'count': 12,
        'asOf': '2026-10-10',
        'comparables': [
          {'billing': 'yearly', 'asOf': '2026-12-24', 'count': 20, 'lowerJod': 420.833, 'medianJod': 541.667, 'upperJod': 650},
        ],
      },
    );
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(1), 'Khalda');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '2');
    await tester.tap(find.text('Show asking price'));
    await tester.pumpAndSettle();

    expect(find.text('OpenSooq asking rents'), findsOneWidget);
    expect(find.textContaining('541.667'), findsOneWidget);
    expect(find.textContaining('Dawarna'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic sale estimate translates the dataset credit', (tester) async {
    await _open(
      tester,
      const Locale('ar'),
      {'name': 'Khalda', 'mode': 'sale', 'bedrooms': [3], 'conditions': ['10-19'], 'minArea': 80, 'maxArea': 300},
      {
        'status': 'estimate',
        'mode': 'sale',
        'jod': 92593,
        'lowerJod': 70000,
        'upperJod': 115000,
        'count': 40,
        'asOf': '2026-10-10',
        'tested': 392,
        'totalTestRows': 467,
        'maeJod': 20559,
        'coveragePercent': 82.9,
      },
    );
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(1), 'Khalda');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(2), '١٠–١٩ سنة');
    await tester.enterText(find.byType(TextField), '١٧٠');
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرض السعر المطلوب'));
    await tester.pumpAndSettle();

    expect(find.textContaining('92593'), findsOneWidget);
    expect(find.textContaining('بيانات البيع'), findsOneWidget);
    expect(find.text('https://doi.org/10.17632/jc37zs34f5.2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
