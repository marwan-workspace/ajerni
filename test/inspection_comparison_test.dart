import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/tenancy_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/rentals/connected_inspection_comparison.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _profile = {
  'id': 'tenant',
  'full_name': 'Fixture tenant',
  'role': 'tenant',
  'is_verified': false,
};

class _FixtureAccount extends ConnectedAccountController {
  @override
  ConnectedAccount build() =>
      ConnectedAccount(ConnectedProfile.fromJson(_profile));
}

http.Response _response(Map<String, Object?> value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json'},
);

Map<String, Object?> _report(String id, String type, String date) => {
  'id': id,
  'type': type,
  'contractId': 'agreement',
  'submittedAt': date,
};

void main() {
  test(
    'matches case and whitespace while preserving duplicates and unmatched findings',
    () {
      final compared = compareInspectionFindings(
        const [
          InspectionFinding('Entry Hall', 'Floor', 'good', 'Clean'),
          InspectionFinding('Kitchen', 'Sink', 'good', null),
          InspectionFinding('Kitchen', 'Sink', 'wear', 'Lower basin'),
          InspectionFinding('Bedroom', 'Blinds', 'not_checked', null),
        ],
        const [
          InspectionFinding(' entry   hall ', 'FLOOR', 'damage', 'Broken tile'),
          InspectionFinding('Kitchen', 'Sink', 'good', 'A single observation'),
          InspectionFinding('Balcony', 'Rail', 'wear', null),
        ],
      );
      expect(compared.map((row) => row.change), [
        FindingChange.changed,
        FindingChange.ambiguous,
        FindingChange.checkInOnly,
        FindingChange.checkOutOnly,
      ]);
      expect(compared.first.before.single.note, 'Clean');
      expect(compared.first.after.single.note, 'Broken tile');
      expect(compared[1].before.length, 2);
      expect(compared[1].after.length, 1);
    },
  );

  testWidgets(
    'selects two private reports and displays their saved conditions',
    (tester) async {
      final requests = <String>[];
      final start = _report('check-in', 'check_in', '2026-12-01T11:00:00Z');
      final end = _report('check-out', 'check_out', '2026-12-08T10:00:00Z');
      final account = ConnectedAccountRepository(
        ConnectedApi(
          'https://api.ajerni.test/api/v1',
          MockClient((request) async {
            expect(request.headers['authorization'], 'Bearer fixture-token');
            if (request.url.path.endsWith('/profiles/me')) {
              return _response(_profile);
            }
            final id = request.url.pathSegments.last;
            requests.add(id);
            return _response({
              ...(id == 'check-in' ? start : end),
              'findings': [
                {
                  'room': 'Hall',
                  'item': 'Tile',
                  'condition': id == 'check-in' ? 'good' : 'damage',
                  'note': id == 'check-in' ? 'Clean tile' : 'Broken tile',
                },
              ],
            });
          }),
        ),
        ConnectedApi(
          'https://auth.ajerni.test',
          MockClient(
            (_) async => _response({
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
          child: MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            home: Scaffold(
              body: ListView(
                children: [
                  ConnectedInspectionComparison(
                    contractId: 'agreement',
                    actor: 'tenant',
                    reports: [
                      TenancyItem.fromJson(start),
                      TenancyItem.fromJson(end),
                      TenancyItem.fromJson({
                        ...start,
                        'id': 'foreign',
                        'contractId': 'other-agreement',
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compare check-in and check-out'));
      await tester.pumpAndSettle();
      final selectors = find.byType(DropdownButton<String>);
      for (var index = 0; index < 2; index++) {
        await tester.tap(selectors.at(index));
        await tester.pumpAndSettle();
        final id = index == 0 ? 'check-in' : 'check-out';
        final option = find.byWidgetPredicate(
          (widget) => widget is DropdownMenuItem<String> && widget.value == id,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is DropdownMenuItem<String> && widget.value == 'foreign',
          ),
          findsNothing,
        );
        await tester.tap(option.last);
        await tester.pumpAndSettle();
      }
      expect(requests, isEmpty);
      await tester.tap(find.text('Compare findings'));
      await tester.pumpAndSettle();
      expect(requests, unorderedEquals(['check-in', 'check-out']));
      expect(find.text('Recorded condition changed'), findsOneWidget);
      expect(find.textContaining('Clean tile'), findsOneWidget);
      expect(find.textContaining('Broken tile'), findsOneWidget);
    },
  );
}
