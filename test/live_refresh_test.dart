// Open pages follow the other person, and rest when nobody is looking.
import 'dart:convert';

import 'package:ajerni_app/src/core/geo/listing_geo.dart';
import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/connected_listing_repository.dart';
import 'package:ajerni_app/src/features/listing/connected_listing_editor_screen.dart';
import 'package:ajerni_app/src/features/messages/conversation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester, Widget screen, http.Response? Function(http.Request request, String path) answer) async {
    final client = MockClient((request) async {
      final path = request.url.path.replaceFirst('/api/v1', '');
      final reply = answer(request, path);
      if (reply != null) return reply;
      if (path == '/auth/v1/token') return _json({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600});
      if (path == '/profiles/me') {
        return _json({'id': 'me', 'full_name': 'Sami Odeh', 'role': 'owner', 'is_verified': false, 'avatar_url': null});
      }
      return _json({'message': 'none'}, 404);
    });
    final container = ProviderContainer(
      overrides: [
        connectedAccountsEnabledProvider.overrideWithValue(true),
        connectedAccountRepositoryProvider.overrideWithValue(
          ConnectedAccountRepository(
            ConnectedApi('https://api.ajerni.test/api/v1', client),
            ConnectedApi('https://auth.ajerni.test', client),
            'sb_publishable_fixture',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.notifier).signIn('me@example.test', 'pw', role: UserRole.owner);
    final router = GoRouter(
      initialLocation: '/page',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SizedBox(), routes: [GoRoute(path: 'page', builder: (_, _) => screen)]),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.build(const Locale('en')),
          localizationsDelegates: const [AppLocalizations.delegate],
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a reply appears in an open chat, and a covered or failing chat stays calm', (tester) async {
    var reads = 0;
    var count = 1;
    var broken = false;
    await open(tester, const ConversationScreen(conversationId: 'c1'), (request, path) {
      if (path == '/conversations/c1') {
        return _json({'id': 'c1', 'propertyId': 'p1', 'inquirerId': 'rana', 'ownerId': 'me', 'createdAt': '2026-12-25T10:00:00Z'});
      }
      if (path != '/conversations/c1/messages') return null;
      reads++;
      if (broken) return _json({'message': 'down'}, 503);
      return _json({
        'items': [
          for (var i = count; i > 0; i--)
            {'id': 'm$i', 'senderId': 'rana', 'body': 'Message $i', 'createdAt': '2026-12-25T10:00:00Z'},
        ],
        'nextCursor': null,
      });
    });
    expect(find.text('Message 2'), findsNothing);
    count = 2;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Message 2'), findsOneWidget);
    expect(find.text('Message 1'), findsOneWidget);

    broken = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Message 2'), findsOneWidget);
    broken = false;

    // Another page on top: no more requests until it closes.
    final navigator = Navigator.of(tester.element(find.byType(ConversationScreen)));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Above'))));
    await tester.pumpAndSettle();
    final before = reads;
    count = 3;
    await tester.pump(const Duration(seconds: 20));
    expect(reads, before);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('Message 3'), findsOneWidget);

    // The same for the background.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    final paused = reads;
    await tester.pump(const Duration(seconds: 20));
    expect(reads, paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(reads, greaterThan(paused));
  });

  testWidgets('a new home in Amman needs an area, which is saved with its pin', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    addTearDown(tester.view.reset);
    Map<String, dynamic>? place;
    var created = 0;
    await open(tester, const ConnectedListingEditorScreen(), (request, path) {
      if (request.method == 'POST' && path == '/properties') {
        created++;
        return _json({'id': 'h1'}, 201);
      }
      if (path == '/properties/mine/h1/discovery') place = jsonDecode(request.body) as Map<String, dynamic>;
      return path.startsWith('/properties/mine/h1/') ? http.Response('', 204) : null;
    });
    for (final (label, text) in [('Listing title', 'Flat'), ('City', 'amman'), ('Full address', '1 Street'), ('Monthly rent (JOD)', '400')]) {
      await tester.enterText(find.widgetWithText(TextField, label), text);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(created, 0);
    expect(find.text("Choose the home's area."), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-area')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Khalda').last);
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(tester.element(find.byType(ConnectedListingEditorScreen))).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(created, 1);
    expect(place?['neighborhood'], 'Khalda');
    expect((place?['latitudeE2'], place?['longitudeE2']), (3200, 3584));
  });

  test('every area gives a pin the backend accepts, and an unknown place gives none', () {
    for (final area in ammanAreas) {
      final pin = approximatePin(area: area, city: 'Amman')!;
      expect(pin.latitudeE2.isEven && pin.longitudeE2.isEven, isTrue, reason: area);
      expect(pin.latitudeE2, inInclusiveRange(3186, 3210), reason: area);
      expect(pin.longitudeE2, inInclusiveRange(3578, 3600), reason: area);
    }
    expect(approximatePin(city: 'إربد'), (latitudeE2: 3256, longitudeE2: 3586));
    expect(approximatePin(city: 'Amman'), isNull);
    final home = listingFromBackend({
      'id': 'x', 'title': 'Flat', 'city': 'Amman', 'monthlyRent': {'amount': '400', 'currency': 'JOD'}, //
    })!;
    expect(listingCoordinates(home), isNull);
  });

  test('no homes reads naturally in both languages', () {
    expect(AppLocalizations(const Locale('ar')).count('homes', 0), 'لا توجد عقارات');
    expect(AppLocalizations(const Locale('en')).count('homes', 0), 'No homes');
    expect(AppLocalizations(const Locale('ar')).count('months', 0), '0 شهراً');
  });
}
