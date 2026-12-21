import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _api = 'https://api.ajerni.test/api/v1';
const _auth = 'https://auth.ajerni.test';
const _key = 'sb_publishable_fixture';
const _id = 'a9654ba4-32d0-4da7-b275-83bba4975142';
http.Response _json(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

void main() {
  testWidgets(
    'an ambiguous withdrawal retries the same confirmed revision and key',
    (tester) async {
      SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
      final auth = ConnectedApi(
        _auth,
        MockClient(
          (_) async => _json({
            'access_token': 'fixture-user-token',
            'refresh_token': 'fixture-refresh',
            'expires_in': 3600,
          }),
        ),
      );
      var status = 'pending';
      final keys = <String?>[];
      final api = ConnectedApi(
        _api,
        MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/properties') {
            return _json({'items': [], 'nextCursor': null});
          }
          expect(request.headers['authorization'], 'Bearer fixture-user-token');
          if (path == '/api/v1/profiles/me') {
            return _json({
              'id': 'fixture-bidder',
              'full_name': 'Synthetic bidder',
              'role': 'tenant',
              'is_verified': false,
            });
          }
          final summary = {
            'id': _id,
            'bidderId': 'fixture-bidder',
            'lessorId': 'fixture-lessor',
            'status': status,
            'revision': 1,
            'acceptedRevision': null,
          };
          if (path == '/api/v1/offers') {
            return _json({
              'items': [summary],
              'nextCursor': null,
            });
          }
          if (path == '/api/v1/offers/$_id') {
            return _json({
              ...summary,
              'revisions': [
                {
                  'revision': 1,
                  'proposerId': 'fixture-bidder',
                  'monthlyRentJod': '350.250',
                  'startsOn': '2027-01-01',
                  'endsOn': null,
                  'notes': null,
                },
              ],
            });
          }
          expect(path, '/api/v1/offers/$_id/withdraw');
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'expectedRevision': 1});
          keys.add(request.headers['idempotency-key']);
          if (keys.length == 1) {
            return _json({
              'error': {'code': 'SERVICE_UNAVAILABLE'},
            }, 503);
          }
          status = 'cancelled';
          return _json({
            'id': _id,
            'status': status,
            'revision': 1,
            'acceptedRevision': null,
          });
        }),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedApiUrlProvider.overrideWithValue(_api),
            connectedAuthConfigProvider.overrideWithValue(
              const ConnectedAuthConfig(_auth, _key),
            ),
            publicListingsRepositoryProvider.overrideWithValue(
              PublicListingsRepository(api),
            ),
            connectedAccountRepositoryProvider.overrideWithValue(
              ConnectedAccountRepository(api, auth, _key),
            ),
          ],
          child: const AjerniApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('browse-as-guest')));
      await tester.tap(find.byKey(const ValueKey('browse-as-guest')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).at(0),
        'bidder@example.test',
      );
      await tester.enterText(find.byType(TextField).at(1), 'fixture-password');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sent offer'));
      await tester.pumpAndSettle();
      expect(find.text('Accept offer'), findsNothing);
      await tester.tap(find.text('Withdraw offer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Withdraw offer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry same action'));
      await tester.pumpAndSettle();
      expect(keys.length, 2);
      expect(keys.first, matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(keys.last, keys.first);
      expect(find.text('Withdrawn'), findsOneWidget);
    },
  );
}
