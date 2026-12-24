import 'package:ajerni_app/src/features/auth/rental_law_screen.dart';
import 'package:ajerni_app/src/features/valuation/valuation_screen.dart';
import 'package:ajerni_app/src/features/valuation/rent_comparables.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _actor = 'fixture-actor';
const _yearly = {
  'billing': 'yearly',
  'asOf': '2026-12-24',
  'count': 20,
  'lowerJod': 420.833,
  'medianJod': 541.667,
  'upperJod': 650,
};

class _FixtureAccount extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile(_actor, 'Synthetic staff', 'admin', false),
  );
}

http.Response _json(Map<String, Object?> data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json'},
);

Future<void> _mount(
  WidgetTester tester,
  Widget screen,
  http.Response Function(http.Request) respond,
) async {
  final api = MockClient((request) async {
    expect(request.headers['authorization'], 'Bearer fixture-access');
    if (request.url.path.endsWith('/profiles/me')) {
      return _json({
        'id': _actor,
        'full_name': 'Synthetic actor',
        'role': 'admin',
        'is_verified': false,
      });
    }
    return respond(request);
  });
  final auth = MockClient(
    (_) async => _json({
      'access_token': 'fixture-access',
      'refresh_token': 'fixture-refresh',
      'expires_in': 3600,
    }),
  );
  addTearDown(api.close);
  addTearDown(auth.close);

  final account = ConnectedAccountRepository(
    ConnectedApi('https://api.ajerni.test/api/v1', api),
    ConnectedApi('https://auth.ajerni.test', auth),
    'sb_publishable_fixture',
  );
  await account.signIn('fixture@example.test', 'fixture-password');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        connectedAccountProvider.overrideWith(_FixtureAccount.new),
        connectedAccountRepositoryProvider.overrideWithValue(account),
      ],
      child: MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'copilot uses an authenticated question, shows a source and clears it on refusal',
    (tester) async {
      await _mount(tester, const RentalLawScreen(actor: _actor), (request) {
        expect(request.url.path, '/api/v1/legal-copilot/ask');
        final input = jsonDecode(utf8.decode(request.bodyBytes));
        if (input['language'] == 'ar') {
          return _json({
            'status': 'unsupported',
            'sources': [],
            'mode': 'local',
          });
        }
        expect(input, {
          'language': 'en',
          'question': 'Who handles routine rental repairs?',
        });
        return _json({
          'status': 'matched',
          'mode': 'gemini-ranked',
          'notice': 'General information only.',
          'sources': [
            {
              'summary': 'Example about repairs',
              'reference': 'Article 695',
              'url': 'https://www.mol.gov.jo/example.pdf#page=151',
            },
          ],
        });
      });
      await tester.tap(find.text('Who handles routine rental repairs?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find sources'));
      await tester.pumpAndSettle();
      expect(find.text('Sources ranked with AI'), findsOneWidget);
      expect(find.textContaining('Gemini'), findsNothing);
      expect(find.text('Article 695'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ما هي نتيجة المباراة؟');
      await tester.pumpAndSettle();
      expect(find.text('Article 695'), findsNothing);
      await tester.tap(find.text('Find sources'));
      await tester.pumpAndSettle();
      expect(find.textContaining('I can only explain'), findsOneWidget);
      expect(find.text('Example about repairs'), findsNothing);
    },
  );
  testWidgets('reported monthly median is distinct from sale pricing', (
    tester,
  ) async {
    await _mount(tester, const ValuationScreen(actor: _actor), (request) {
      if (request.method == 'GET') {
        expect(request.url.path, '/api/v1/valuation/areas');
        return http.Response(
          jsonEncode([
            {
              'name': 'Sample',
              'mode': 'reference',
              'asOf': '2026-10-10',
              'bedrooms': [2],
              'conditions': [],
            },
          ]),
          200,
        );
      }
      expect(jsonDecode(request.body), {
        'mode': 'reference',
        'neighborhood': 'Sample',
        'bedrooms': 2,
      });
      return _json({
        'status': 'benchmark',
        'mode': 'reference',
        'count': 12,
        'asOf': '2026-10-10',
        'jod': 375,
        'comparables': [_yearly],
      });
    });
    expect(find.textContaining('individual apartment'), findsOneWidget);
    for (final pair in [('Neighborhood', 'Sample'), ('Bedrooms', '2')]) {
      await tester.tap(find.text(pair.$1));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pair.$2).last);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Show asking price'));
    await tester.tap(find.text('Show asking price'));
    await tester.pumpAndSettle();
    expect(find.textContaining('375 JOD / month'), findsOneWidget);
    expect(find.bySemanticsLabel('375 JOD / month'), findsOneWidget);
    expect(find.bySemanticsLabel('Listings 12'), findsOneWidget);
    expect(find.textContaining('Dawarna'), findsOneWidget);
    expect(find.text('OpenSooq asking rents'), findsOneWidget);
    expect(find.textContaining('monthly equivalent'), findsOneWidget);
    expect(find.textContaining('541.667'), findsOneWidget);
    expect(find.textContaining('420.833 – 650'), findsOneWidget);
    expect(find.textContaining('2026-12-24'), findsOneWidget);
    expect(find.text('Monthly listings'), findsNothing);
    expect(find.textContaining('total sale'), findsNothing);
  });

  testWidgets('Arabic rent samples wrap and skip invalid rows', (tester) async {
    await tester.binding.setSurfaceSize(const Size(280, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> showRows(Object? rows) => tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: SingleChildScrollView(child: RentComparables(rows: rows)),
        ),
      ),
    );
    for (final data in [
      null,
      'bad',
      [
        null,
        {..._yearly, 'count': 0},
        {..._yearly, 'count': 7},
        {..._yearly, 'upperJod': 100},
      ],
    ]) {
      await showRows(data);
      await tester.pumpAndSettle();
      expect(find.byType(Text), findsNothing);
    }
    await showRows([
      _yearly,
      {..._yearly, 'billing': 'monthly', 'medianJod': 600},
      {..._yearly, 'asOf': '2026-02-30'},
    ]);
    await tester.pumpAndSettle();
    expect(find.textContaining('السوق المفتوح'), findsOneWidget);
    expect(find.textContaining('ما يعادله شهرياً'), findsOneWidget);
    expect(find.text('إعلانات الإيجار الشهري'), findsOneWidget);
    expect(find.textContaining('وسيط الإيجار'), findsNWidgets(2));
    expect(find.textContaining('600'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
