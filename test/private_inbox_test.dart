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
const _noticeId = '1be8d216-2946-4817-ab72-be64b8f19b01';
const _viewingId = 'a9654ba4-32d0-4da7-b275-83bba4975142';
const _listingId = '764a17f8-6b68-487d-8199-f3dc33e0a57e';
const _time = '2026-12-07T10:00:00Z';

http.Response _json(Object data) => http.Response(jsonEncode(data), 200);

void main() {
  testWidgets('viewing notice opens current state and can be marked read', (
    tester,
  ) async {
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
    var acknowledgements = 0;
    var bulkAcknowledgements = 0;
    var viewingRequests = 0;
    var listingRequests = 0;
    final api = ConnectedApi(
      _api,
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/properties') {
          expect(request.headers['authorization'], isNull);
          return _json({'items': [], 'nextCursor': null});
        }
        if (path == '/api/v1/properties/$_listingId') {
          listingRequests++;
          expect(request.headers['authorization'], isNull);
          return http.Response('', 404);
        }
        expect(request.headers['authorization'], 'Bearer fixture-user-token');
        if (path == '/api/v1/profiles/me') {
          return _json({
            'id': 'fixture-user',
            'full_name': 'Synthetic tenant',
            'role': 'tenant',
            'is_verified': false,
          });
        }
        if (path == '/api/v1/viewings/$_viewingId') {
          viewingRequests++;
          return _json({
            'id': _viewingId,
            'ownerId': 'fixture-owner',
            'inquirerId': 'fixture-user',
            'startsAt': _time,
            'durationMinutes': 30,
            'status': 'cancelled',
          });
        }
        if (path == '/api/v1/notifications/$_noticeId/read') {
          expect(request.method, 'POST');
          acknowledgements++;
          return _json({'id': _noticeId, 'readAt': _time});
        }
        if (path == '/api/v1/notifications/read-all') {
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'throughId': _noticeId});
          bulkAcknowledgements++;
          return http.Response('', 204);
        }
        expect(path, '/api/v1/notifications');
        return _json({
          'items': [
            if (bulkAcknowledgements > 0)
              {
                'id': '37640b45-95a3-46ce-9c0f-c42d36348598',
                'kind': 'message_received',
                'resourceId': _viewingId,
                'createdAt': _time,
                'readAt': null,
              },
            if (acknowledgements == 0 ||
                request.url.queryParameters['unread'] != 'true')
              {
                'id': _noticeId,
                'kind': 'viewing_reminder',
                'resourceId': _viewingId,
                'createdAt': _time,
                'readAt': acknowledgements == 0 ? null : _time,
              },
            if (request.url.queryParameters['unread'] != 'true')
              {
                'id': '52f39f45-97aa-4edd-ba1b-dc664f880497',
                'kind': 'saved_search_match',
                'resourceId': _listingId,
                'createdAt': _time,
                'readAt': _time,
              },
          ],
          'nextCursor': null,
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
    await tester.enterText(find.byType(TextField).at(0), 'tenant@example.test');
    await tester.enterText(find.byType(TextField).at(1), 'fixture-password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upcoming viewing'));
    await tester.pumpAndSettle();
    expect(viewingRequests, 1);
    expect(find.text('Viewing cancelled'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('New listing matches a saved search'));
    await tester.pumpAndSettle();
    expect(listingRequests, 1);
    expect(find.text('This listing is unavailable'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unread only'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mark as read'));
    await tester.pumpAndSettle();
    expect(acknowledgements, 1);
    expect(find.text('Upcoming viewing'), findsNothing);
    await tester.tap(find.text('Unread only'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(bulkAcknowledgements, 1);
    expect(find.text('New listing message'), findsOneWidget);
  });
}
