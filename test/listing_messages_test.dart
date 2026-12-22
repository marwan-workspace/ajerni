import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/listing_messages_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/communication/connected_messages_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:ajerni_app/src/core/l10n/connected_time.dart';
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
const _thread = 'a9654ba4-32d0-4da7-b275-83bba4975142';
const _property = '316fc7e5-2948-4951-9134-06556bb750a8';
const _content = 'Synthetic message for the owner';
http.Response _json(Object value, [int status = 200]) =>
    http.Response(jsonEncode(value), status);

class _Participant extends ConnectedAccountController {
  @override
  ConnectedAccount? build() => const ConnectedAccount(
    ConnectedProfile('tenant', 'Test', 'tenant', false),
  );
}

class _EmptyThread extends Fake implements ListingMessagesRepository {
  int reads = 0;
  @override
  Future<ConversationPage<ListingMessage>> messages(
    String id, {
    String? cursor,
  }) async {
    reads++;
    return const ConversationPage([], null);
  }
}

void main() {
  for (final ar in [false, true]) {
    for (final (width, scale) in [(412.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
      testWidgets(
        'thread toolbar fits one row at $width, type $scale, Arabic $ar',
        (tester) async {
          tester.view.physicalSize = Size(width, 760);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final locale = Locale(ar ? 'ar' : 'en');
          final repo = _EmptyThread();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                connectedAccountProvider.overrideWith(_Participant.new),
                listingMessagesRepositoryProvider.overrideWithValue(repo),
              ],
              child: MaterialApp(
                locale: locale,
                theme: AppTheme.build(locale),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                home: const ConnectedMessagesScreen(id: _thread),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final viewings = find.byIcon(Icons.event_outlined);
          final report = find.byIcon(Icons.flag_outlined);
          final refresh = find.byIcon(Icons.refresh);
          final y = tester.getCenter(viewings).dy;
          for (final action in [viewings, report, refresh]) {
            expect(action.hitTestable(), findsOneWidget);
            expect(tester.getCenter(action).dy, closeTo(y, 2));
            final bounds = tester.getRect(action);
            expect(bounds.left, greaterThanOrEqualTo(0));
            expect(bounds.right, lessThanOrEqualTo(width));
          }
          final context = tester.element(refresh);
          for (final key in [
            'viewingsTitle',
            'conversationReportAccount',
            'chatRefresh',
          ]) {
            final label = context.t(key);
            if (find.text(label).evaluate().isEmpty) {
              expect(find.byTooltip(label), findsOneWidget);
            } else {
              final bounds = tester.getRect(find.text(label));
              expect(bounds.left, greaterThanOrEqualTo(0));
              expect(bounds.right, lessThanOrEqualTo(width));
            }
          }
          await tester.tap(refresh);
          await tester.pumpAndSettle();
          expect(repo.reads, 2);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('message retry preserves the original body and idempotency key', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    final auth = ConnectedApi(
      _auth,
      MockClient(
        (_) async => _json({
          'access_token': 'fixture-tenant-token',
          'refresh_token': 'fixture-refresh',
          'expires_in': 3600,
        }),
      ),
    );
    var revoked = false;
    final keys = <String?>[];
    final reports = <Map<String, dynamic>>[];
    final api = ConnectedApi(
      _api,
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/properties') {
          return _json({'items': [], 'nextCursor': null});
        }
        expect(request.headers['authorization'], 'Bearer fixture-tenant-token');
        if (path == '/api/v1/profiles/me') {
          return _json({
            'id': 'fixture-tenant',
            'full_name': 'Synthetic tenant',
            'role': 'tenant',
            'is_verified': false,
          });
        }
        if (path == '/api/v1/conversations') {
          return _json({
            'items': [
              {
                'id': _thread,
                'createdAt': '2026-12-07T09:00:00Z',
                'propertyId': _property,
                'ownerId': 'fixture-owner',
                'inquirerId': 'fixture-tenant',
              },
              {
                'id': 'other-chat',
                'createdAt': '2026-12-07T09:00:00Z',
                'propertyId': 'other-property',
                'ownerId': 'other-owner',
                'inquirerId': 'fixture-tenant',
              },
            ],
            'nextCursor': null,
          });
        }
        if (path == '/api/v1/conversation-reports') {
          expect(request.method, 'POST');
          expect(
            request.headers['idempotency-key'],
            matches(RegExp(r'^[0-9a-f-]{36}$')),
          );
          reports.add(jsonDecode(request.body) as Map<String, dynamic>);
          return _json({'id': 'synthetic-report'}, 201);
        }
        expect(path, '/api/v1/conversations/$_thread/messages');
        if (revoked) return _json({}, 403);
        if (request.method == 'GET') {
          return _json({
            'items': [
              {
                'id': 'fixture-received-message',
                'senderId': 'fixture-owner',
                'body': 'A synthetic reply',
                'createdAt': '2026-12-07T10:00:00Z',
              },
            ],
            'nextCursor': null,
          });
        }
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'body': _content});
        keys.add(request.headers['idempotency-key']);
        if (keys.length == 1) {
          return _json({
            'error': {'code': 'RATE_LIMITED'},
          }, 429);
        }
        // The server accepted the write but the client lost part of the reply.
        if (keys.length == 2) return http.Response('{"id":', 201);
        return _json({
          'id': 'fixture-message',
          'senderId': 'fixture-tenant',
          'body': _content,
          'createdAt': '2026-12-07T10:30:00Z',
        }, 201);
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
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    final entries = find.text('Conversation with the owner');
    expect(entries, findsNWidgets(2));
    final started = formatConnectedLocalTime(
      tester.element(entries.first),
      DateTime.parse('2026-12-07T09:00:00Z'),
    );
    expect(find.text('Conversation 1 · Started $started'), findsOneWidget);
    expect(find.text('Conversation 2 · Started $started'), findsOneWidget);
    expect(find.textContaining(_thread.split('-').first), findsNothing);
    expect(find.textContaining(_property.split('-').first), findsNothing);
    await tester.tap(entries.first);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    void resetScreen() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    }

    addTearDown(resetScreen);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    final activeInput = tester
        .widget<EditableText>(
          find.descendant(
            of: find.byType(TextField),
            matching: find.byType(EditableText),
          ),
        )
        .focusNode;
    expect(activeInput.hasFocus, isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(activeInput.hasFocus, isTrue);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byType(TextField),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode,
      same(activeInput),
    );
    await tester.enterText(find.byType(TextField), _content);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Send message').hitTestable(), findsOneWidget);
    resetScreen();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Too many attempts. Try again later.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    await tester.tap(find.text('Retry same message'));
    await tester.pumpAndSettle();
    expect(keys.length, 2);
    expect(keys.first, matches(RegExp(r'^[0-9a-f-]{36}$')));
    expect(keys.last, keys.first);
    expect(
      find.textContaining('The message could not be confirmed'),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    await tester.tap(find.text('Retry same message'));
    await tester.pumpAndSettle();
    expect(keys, hasLength(3));
    expect(keys.last, keys.first);
    final context = tester.element(find.byType(TextField));
    expect(
      find.text(
        formatConnectedLocalTime(
          context,
          DateTime.parse('2026-12-07T10:30:00Z'),
        ),
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(SelectableText, _content), findsOneWidget);
    expect(find.text('Report message'), findsOneWidget);
    await tester.tap(find.text('Report message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();
    expect(find.text('Report submitted.'), findsOneWidget);
    await tester.tap(find.text('Report account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();
    expect(reports, [
      {
        'conversationId': _thread,
        'kind': 'message',
        'messageId': 'fixture-received-message',
        'reason': 'suspected_fraud',
        'details': '',
      },
      {
        'conversationId': _thread,
        'kind': 'account',
        'reason': 'suspected_fraud',
        'details': '',
      },
    ]);
    revoked = true;
    await tester.tap(find.text('Refresh messages'));
    await tester.pumpAndSettle();
    expect(
      find.text('This listing conversation is unavailable.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.widgetWithText(SelectableText, _content), findsNothing);
    expect(find.text('A synthetic reply'), findsNothing);
  });
}
