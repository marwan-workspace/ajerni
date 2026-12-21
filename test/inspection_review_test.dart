import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/rentals/connected_inspection_review.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FixtureAccount extends ConnectedAccountController {
  @override
  ConnectedAccount build() => ConnectedAccount(
    ConnectedProfile.fromJson({
      'id': 'fixture-user',
      'full_name': 'Fixture tenant',
      'role': 'tenant',
      'is_verified': false,
    }),
  );
}

http.Response _json(Map<String, Object?> value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  testWidgets('saves one disagreement and shows the recorded response', (
    tester,
  ) async {
    final writes = <Map<String, dynamic>>[];
    final account = ConnectedAccountRepository(
      ConnectedApi(
        'https://api.ajerni.test/api/v1',
        MockClient((request) async {
          if (request.url.path.endsWith('/profiles/me')) {
            return _json({
              'id': 'fixture-user',
              'full_name': 'Fixture tenant',
              'role': 'tenant',
              'is_verified': false,
            });
          }
          expect(request.headers['authorization'], 'Bearer fixture-access');
          expect(request.url.path, '/api/v1/inspections/fixture-report/review');
          if (request.method == 'PUT') {
            writes.add(jsonDecode(request.body) as Map<String, dynamic>);
          } else {
            expect(request.method, 'GET');
          }
          return _json({
            'mayRespond': writes.isEmpty,
            'response': writes.isEmpty
                ? null
                : {...writes.single, 'recordedAt': '2026-12-08T00:00:00Z'},
          });
        }),
      ),
      ConnectedApi(
        'https://auth.ajerni.test',
        MockClient(
          (_) async => _json({
            'access_token': 'fixture-access',
            'refresh_token': 'fixture-refresh',
            'expires_in': 3600,
          }),
        ),
      ),
      'sb_publishable_fixture',
    );
    await account.signIn('fixture@example.test', 'fixture-password');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedAccountProvider.overrideWith(_FixtureAccount.new),
          connectedAccountRepositoryProvider.overrideWithValue(account),
        ],
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: Scaffold(
            body: ConnectedInspectionReview(
              inspectionId: 'fixture-report',
              actor: 'fixture-user',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review of findings'));
    await tester.pumpAndSettle();
    expect(
      find.text('The other party’s response has not been recorded.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Disagree with findings'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    await tester.enterText(
      find.byType(TextField),
      '  The flooring was marked incorrectly.  ',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(writes, [
      {'decision': 'disagreed', 'note': 'The flooring was marked incorrectly.'},
    ]);
    expect(find.text('Disagreement recorded'), findsOneWidget);
    expect(
      find.textContaining('The flooring was marked incorrectly.'),
      findsOneWidget,
    );
    expect(find.text('Disagree with findings'), findsNothing);
  });
}
