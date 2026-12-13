import 'package:ajerni_app/src/features/valuation/valuation_screen.dart';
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
      });
    });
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
    expect(find.textContaining('total sale'), findsNothing);
  });
}
