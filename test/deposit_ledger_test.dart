import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/rentals/connected_deposit_ledger.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _profile = {
  'id': 'lessor',
  'full_name': 'Fixture lessor',
  'role': 'lessor',
  'is_verified': true,
};

class _FixtureAccount extends ConnectedAccountController {
  @override
  ConnectedAccount build() =>
      ConnectedAccount(ConnectedProfile.fromJson(_profile));
}

http.Response _json(Map<String, Object?> value, [int status = 200]) =>
    http.Response(
      jsonEncode(value),
      status,
      headers: {'content-type': 'application/json'},
    );

void main() {
  testWidgets(
    'uses exact normalized JOD and reuses the key after a failed deposit write',
    (tester) async {
      const ledger = {
        'contractId': 'contract',
        'mode': 'simulated',
        'currency': 'JOD',
        'state': 'empty',
        'amountJod': null,
        'returnJod': null,
        'latestEventId': null,
        'actions': ['propose_hold'],
        'events': [],
        'nextBefore': null,
      };
      final commands = <String>[];
      var reads = 0;
      final account = ConnectedAccountRepository(
        ConnectedApi(
          'https://api.ajerni.test/api/v1',
          MockClient((request) async {
            expect(request.headers['authorization'], 'Bearer fixture-token');
            if (request.url.path.endsWith('/profiles/me')) {
              return _json(_profile);
            }
            if (request.method == 'GET') {
              expect(request.url.path, '/api/v1/deposit-ledger/contract');
              reads++;
              return _json(ledger);
            }
            expect(request.url.path, '/api/v1/deposit-ledger/contract/events');
            final key = request.headers['idempotency-key'];
            expect(key, isNotEmpty);
            commands.add(key!);
            expect(jsonDecode(request.body), {
              'action': 'propose_hold',
              'expectedEventId': null,
              'amountJod': '345.125',
            });
            if (commands.length == 1) return _json({}, 503);
            return _json({
              ...ledger,
              'state': 'hold_pending',
              'amountJod': '345.125',
              'latestEventId': 'proposal',
              'actions': [],
            });
          }),
        ),
        ConnectedApi(
          'https://auth.ajerni.test',
          MockClient(
            (_) async => _json({
              'access_token': 'fixture-token',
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
              body: SingleChildScrollView(
                child: ConnectedDepositLedger(
                  contractId: 'contract',
                  actor: 'lessor',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(reads, 0);
      await tester.tap(find.text('Simulated deposit'));
      await tester.pumpAndSettle();
      expect(reads, 1);
      await tester.tap(find.text('Propose a deposit hold'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '٣٤٥٫١٢٥');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(commands, hasLength(1));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(commands, hasLength(2));
      expect(commands.first, commands.last);
      expect(
        find.text('Hold proposed · awaiting tenant review'),
        findsOneWidget,
      );
      expect(find.textContaining('345.125 JOD'), findsOneWidget);
    },
  );
}
