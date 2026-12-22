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
const _id = '5ce1280e-7038-48fa-81bc-49988147cb40';
const _address = 'Synthetic private owner address';
const _listing = {
  'id': _id,
  'title': 'Synthetic owner listing',
  'city': 'Amman',
  'listingPurpose': 'rent',
  'status': 'draft',
  'addressLine': _address,
  'monthlyRent': {'amount': '350.250', 'currency': 'JOD'},
};

http.Response _json(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

void main() {
  testWidgets(
    'unverified lessor sees private details and a specific archive conflict',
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
      var archiveCalls = 0;
      final api = ConnectedApi(
        _api,
        MockClient((request) async {
          if (request.url.path == '/api/v1/properties') {
            expect(request.headers['authorization'], isNull);
            return _json({'items': [], 'nextCursor': null});
          }
          expect(request.headers['authorization'], 'Bearer fixture-user-token');
          return switch (request.url.path) {
            '/api/v1/profiles/me' => _json({
              'id': 'fixture-owner',
              'full_name': 'Synthetic lessor',
              'role': 'lessor',
              'is_verified': false,
            }),
            '/api/v1/properties/mine' => _json({
              'items': [_listing],
              'nextCursor': null,
            }),
            '/api/v1/properties/mine/$_id' => _json(_listing),
            '/api/v1/properties/mine/$_id/archive' => (() {
              expect(request.method, 'POST');
              archiveCalls++;
              return _json({
                'error': {'code': 'CONFLICT'},
              }, 409);
            })(),
            _ => throw StateError('Unexpected route'),
          };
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
        'owner@example.test',
      );
      await tester.enterText(find.byType(TextField).at(1), 'fixture-password');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      final myListings = find.text('My listings').hitTestable();
      await tester.scrollUntilVisible(myListings, 150);
      await tester.tap(myListings);
      await tester.pumpAndSettle();
      expect(find.text(_address), findsNothing);
      await tester.tap(find.text('Synthetic owner listing'));
      await tester.pumpAndSettle();
      expect(find.text(_address), findsOneWidget);
      expect(find.text('Publish listing'), findsNothing);
      expect(
        find.text('Verify your lessor profile before publishing.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Archive listing'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Archive listing'));
      await tester.pumpAndSettle();
      expect(archiveCalls, 1);
      expect(
        find.text(
          'This listing has an active commitment or its current status prevents the action.',
        ),
        findsOneWidget,
      );
      expect(find.text('Draft'), findsOneWidget);
    },
  );
}
