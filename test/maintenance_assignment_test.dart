import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/rentals/connected_maintenance_assignment.dart';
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

class _Account extends ConnectedAccountController {
  @override
  ConnectedAccount build() =>
      ConnectedAccount(ConnectedProfile.fromJson(_profile));
}

http.Response _json(Map<String, Object?> json) => http.Response(
  jsonEncode(json),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  testWidgets('changes the coordinator using the existing private request', (
    tester,
  ) async {
    final writes = <String>[];
    final account = ConnectedAccountRepository(
      ConnectedApi(
        'https://api.ajerni.test/api/v1',
        MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer fixture-token');
          if (request.url.path.endsWith('/profiles/me')) return _json(_profile);
          expect(request.url.path, '/api/v1/maintenance/ticket/assignment');
          final isWrite = request.method == 'PUT';
          if (isWrite) {
            expect(request.headers['idempotency-key'], isNotEmpty);
            expect(jsonDecode(request.body), {
              'coordinator': 'tenant',
              'expectedEventId': null,
            });
            writes.add(request.method);
          }
          return _json({
            'maintenanceId': 'ticket',
            'mayAssign': true,
            'coordinator': isWrite ? 'tenant' : null,
            'latestEventId': isWrite ? 'assigned' : null,
            'nextBefore': null,
            'events': isWrite
                ? [
                    {
                      'coordinator': 'tenant',
                      'createdAt': '2026-12-08T11:00:00Z',
                    },
                  ]
                : [],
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
          connectedAccountProvider.overrideWith(_Account.new),
          connectedAccountRepositoryProvider.overrideWithValue(account),
        ],
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: Scaffold(
            body: ConnectedMaintenanceAssignment(
              requestId: 'ticket',
              actor: 'lessor',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maintenance coordinator'));
    await tester.pumpAndSettle();
    expect(find.text('No coordinator'), findsOneWidget);
    await tester.tap(find.text('Tenant coordinates'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(writes, ['PUT']);
    expect(find.text('Tenant coordinates'), findsNWidgets(2));
  });
}
