// The price screen against a fake backend: the rent reference shows the
// area rent figure, and the sale estimate shows the dataset credit in Arabic.
import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/buttons.dart';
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

http.Response _json(Object data) => http.Response(jsonEncode(data), 200, headers: {'content-type': 'application/json'});

Future<void> _open(
  WidgetTester tester,
  Locale locale,
  List<Map<String, Object>> areas,
  Map<String, Object> estimate, {
  Map<String, Object>? areaRent,
}) async {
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
    if (path.endsWith('/valuation/areas')) return _json(areas);
    if (path.endsWith('/valuation/estimate')) {
      final mode = (jsonDecode(request.body) as Map)['mode'];
      return _json(mode == 'reference' && areaRent != null ? areaRent : estimate);
    }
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
  await container.read(authControllerProvider.notifier).signIn('tenant@example.test', 'pw', role: UserRole.tenant);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.build(locale),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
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
  testWidgets('a narrow screen reveals the result after submitting a long form', (tester) async {
    await _open(tester, const Locale('en'), [
      {
        'name': 'Khalda',
        'mode': 'reference',
        'bedrooms': [3],
        'conditions': ['new'],
        'minArea': 40,
        'maxArea': 500,
      },
    ], {
      'status': 'benchmark',
      'mode': 'reference',
      'jod': 1050,
      'count': 11,
      'asOf': '2026-10-10',
    });
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpAndSettle();
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).first, 'Khalda');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    final submit = find.text('Show asking price');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final price = find.textContaining('1,050');
    expect(price, findsOneWidget);
    expect(tester.getBottomLeft(price).dy, lessThan(540));
    expect(tester.getTopLeft(price).dy, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rent shows the area figure and says it is not an estimate', (tester) async {
    await _open(
      tester,
      const Locale('en'),
      [
        {
          'name': 'Khalda',
          'mode': 'reference',
          'bedrooms': [2],
          'conditions': <String>[],
        },
      ],
      {
        'status': 'benchmark',
        'mode': 'reference',
        'jod': 375,
        'count': 12,
        'asOf': '2026-10-10',
      },
    );
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(0), 'Khalda');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '2');
    await tester.tap(find.text('Show asking price'));
    await tester.pumpAndSettle();

    expect(find.textContaining('not an estimate for your home'), findsOneWidget);
    expect(find.textContaining('Few ads here'), findsOneWidget);
    expect(find.textContaining('Dawarna'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic sale estimate translates the dataset credit', (tester) async {
    await _open(
      tester,
      const Locale('ar'),
      [
        {
          'name': 'Khalda',
          'mode': 'sale',
          'bedrooms': [3],
          'conditions': ['10-19'],
          'minArea': 80,
          'maxArea': 300,
        },
      ],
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
        'typicalLowerJod': 81000,
        'typicalUpperJod': 106000,
        'typicalCoveragePercent': 54.0,
      },
    );
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(0), 'خلدا');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(1), '١٠–١٩ سنة');
    await tester.enterText(find.byType(TextField), '١٧٠');
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرض السعر المطلوب'));
    await tester.pumpAndSettle();

    expect(find.textContaining('92593'), findsNothing, reason: 'the answer is a range, not one exact figure');
    expect(find.textContaining('81,000'), findsOneWidget);
    expect(find.textContaining('106,000'), findsOneWidget);
    expect(find.textContaining('بيانات البيع'), findsOneWidget);
    expect(find.text('https://doi.org/10.17632/jc37zs34f5.2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a sale estimate shows the published area rent, not a rent estimate', (tester) async {
    const sale = {
      'name': 'Khalda',
      'mode': 'sale',
      'bedrooms': [3, 5],
      'conditions': ['10-19'],
      'minArea': 80,
      'maxArea': 300,
    };
    await _open(
      tester,
      const Locale('en'),
      [
        sale,
        {
          'name': 'Khalda',
          'mode': 'reference',
          'bedrooms': [3],
          'conditions': <String>[],
        },
      ],
      {
        'status': 'estimate',
        'mode': 'sale',
        'jod': 92593,
        'lowerJod': 70000,
        'upperJod': 115000,
        'typicalLowerJod': 81000,
        'typicalUpperJod': 106000,
        'typicalCoveragePercent': 50.0,
      },
      areaRent: {'status': 'benchmark', 'mode': 'reference', 'jod': 655, 'count': 41, 'asOf': '2026-10-10'},
    );
    await tester.tap(find.text('Sale price'));
    await tester.pumpAndSettle();
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(0), 'Khalda');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(1), '10–19 years');
    await tester.enterText(find.byType(TextField), '170');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show asking price'));
    await tester.pumpAndSettle();
    expect(find.text('Typical monthly rent in this area'), findsOneWidget);
    expect(find.textContaining('655'), findsOneWidget);
    expect(find.textContaining('Dawarna'), findsOneWidget);

    // No median is published for five bedrooms, so the sale stands alone.
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '5');
    await tester.tap(find.text('Show asking price'));
    await tester.pumpAndSettle();
    expect(find.textContaining('81,000'), findsOneWidget);
    expect(find.textContaining('106,000'), findsOneWidget);
    expect(find.text('Typical monthly rent in this area'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('similar homes show a readable price, lowest and highest', (tester) async {
    await _open(
      tester,
      const Locale('en'),
      [
        {
          'name': 'Khalda',
          'mode': 'sale',
          'bedrooms': [3],
          'conditions': ['10-19'],
          'minArea': 80,
          'maxArea': 300,
        },
      ],
      {
        'status': 'estimate',
        'mode': 'sale',
        'jod': 112400,
        'typicalLowerJod': 99000,
        'typicalUpperJod': 127000,
        'similarCount': 9,
        'similarLowerJod': 85000,
        'similarUpperJod': 150000,
        'similarScope': 'matching',
        'maeJod': 20559,
      },
    );
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(0), 'Khalda');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(1), '10–19 years');
    await tester.enterText(find.byType(TextField), '170');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show asking price'));
    await tester.pumpAndSettle();

    expect(find.textContaining('112,000'), findsOneWidget);
    expect(find.textContaining('85,000'), findsOneWidget);
    expect(find.textContaining('150,000'), findsOneWidget);
    expect(find.textContaining('matching homes in Khalda'), findsOneWidget);
    expect(find.textContaining('About half of similar ads'), findsOneWidget);
    expect(find.textContaining('20559'), findsNothing, reason: 'test statistics stay out of the app');
    expect(tester.takeException(), isNull);
  });

  testWidgets('rent offers the detail boxes and labels the result as rough', (tester) async {
    await _open(
      tester,
      const Locale('en'),
      [
        {
          'name': 'Khalda',
          'mode': 'reference',
          'bedrooms': [3],
          'conditions': ['1-5', '10-19'],
          'minArea': 40,
          'maxArea': 500,
          'extras': {
            'floor': ['1', '2'],
            'furnished': ['yes', 'no'],
          },
        },
      ],
      {'status': 'benchmark', 'mode': 'reference', 'jod': 1390, 'areaJod': 1050, 'count': 11},
    );
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(0), 'Khalda');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    expect(find.text('Floor'), findsOneWidget);
    expect(find.text('Furnishing'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '200');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show asking price'));
    await tester.pumpAndSettle();
    expect(find.text('Rough rent for this home'), findsOneWidget);
    expect(find.textContaining('1,390'), findsOneWidget);
    expect(find.textContaining('Area rent is'), findsOneWidget);
    expect(find.textContaining('Not tested on real rents'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching from rent to sale adds size and more bedrooms', (tester) async {
    await _open(tester, const Locale('en'), [
      {
        'name': 'Khalda',
        'mode': 'sale',
        'bedrooms': [2, 3, 4, 5],
        'conditions': ['new'],
        'minArea': 95,
        'maxArea': 500,
      },
      {
        'name': 'Khalda',
        'mode': 'reference',
        'bedrooms': [1, 2, 3],
        'conditions': <String>[],
      },
    ], {});
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(0), 'Khalda');
    await tester.tap(find.text('Monthly rent by area'));
    await tester.pumpAndSettle();
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Sale price'));
    await tester.pumpAndSettle();
    expect(find.text('Khalda'), findsOneWidget, reason: 'the neighborhood is kept');
    expect(find.text('3'), findsOneWidget, reason: 'the bedrooms are kept');
    expect(find.byType(TextField), findsOneWidget);
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '5');
    expect(find.text('5'), findsOneWidget);

    // Rent has no figure for five bedrooms, so that choice is cleared.
    await tester.tap(find.text('Monthly rent by area'));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsNothing);
    expect(find.text('Khalda'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sale details offered by the model are asked for in Arabic', (tester) async {
    await _open(tester, const Locale('ar'), [
      {
        'name': 'Khalda',
        'mode': 'sale',
        'bedrooms': [3],
        'conditions': ['10-19'],
        'minArea': 80,
        'maxArea': 300,
        'extras': {
          'floor': ['ground'],
          'facing': ['west'],
        },
      },
    ], {});
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(0), 'خلدا');
    await _pick<int>(tester, find.byType(DropdownButtonFormField<int>), '3');
    await _pick<String>(tester, find.byType(DropdownButtonFormField<String>).at(1), '١٠–١٩ سنة');
    await tester.enterText(find.byType(TextField), '170');
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل اختيارية'), findsOneWidget);
    bool ready() => tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed != null;
    expect(ready(), isTrue, reason: 'floor and facing may stay empty');
    expect(tester.takeException(), isNull);
  });
}
