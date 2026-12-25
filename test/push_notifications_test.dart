import 'dart:async';
import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/notifications/push_notification_models.dart';
import 'package:ajerni_app/src/core/notifications/push_notification_service.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/push_device_repository.dart';
import 'package:ajerni_app/src/features/auth/welcome_screen.dart';
import 'package:ajerni_app/src/features/notifications/inbox_screen.dart';
import 'package:ajerni_app/src/features/notifications/push_settings_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePushBridge implements PushPlatformBridge {
  _FakePushBridge({
    this.permission = PushPermissionResult.granted,
    this.requestResult = PushPermissionResult.granted,
    this.initialTap,
  });

  @override
  String? get platformName => 'android';
  PushPermissionResult permission;
  PushPermissionResult requestResult;
  final MinimalPushPayload? initialTap;

  final _refresh = StreamController<String>.broadcast();
  final _foreground = StreamController<MinimalPushPayload>.broadcast();
  final _taps = StreamController<MinimalPushPayload>.broadcast();
  final shownAlerts = <(MinimalPushPayload, String)>[];
  int initCalls = 0;
  int cancelAllCalls = 0;
  int revokeTokenCalls = 0;
  int _tokenCounter = 0;
  String? nextTokenOverride;

  @override
  Stream<String> get onTokenRefresh => _refresh.stream;

  @override
  Stream<MinimalPushPayload> get onForegroundMessage => _foreground.stream;

  @override
  Stream<MinimalPushPayload> get onNotificationTap => _taps.stream;

  void emitTokenRefresh(String next) => _refresh.add(next);
  void emitForeground(MinimalPushPayload payload) => _foreground.add(payload);
  void emitTap(MinimalPushPayload payload) => _taps.add(payload);

  @override
  Future<bool> initialize({
    required PushConfig config,
    required String languageCode,
  }) async {
    initCalls++;
    return true;
  }

  @override
  Future<PushPermissionResult> currentPermission() async => permission;

  @override
  Future<PushPermissionResult> requestPermission() async {
    permission = requestResult;
    return requestResult;
  }

  @override
  Future<String?> getToken() async {
    if (nextTokenOverride != null) return nextTokenOverride;
    return 'fcm-token-${_tokenCounter == 0 ? 1 : _tokenCounter}';
  }

  @override
  Future<void> revokeToken() async {
    revokeTokenCalls++;
    _tokenCounter = (_tokenCounter == 0 ? 1 : _tokenCounter) + 1;
  }

  @override
  Future<MinimalPushPayload?> getInitialTap() async => initialTap;

  @override
  Future<void> showLocalAlert(
    MinimalPushPayload payload, {
    required String languageCode,
  }) async {
    shownAlerts.add((payload, languageCode));
  }

  @override
  Future<void> cancelAllLocalAlerts() async {
    cancelAllCalls++;
  }

  @override
  void dispose() {
    _refresh.close();
    _foreground.close();
    _taps.close();
  }
}

Future<ConnectedAccountRepository> _signedInAccount(
  Future<http.Response> Function(http.Request) onApi,
) async {
  final authClient = MockClient(
    (_) async => http.Response(
      jsonEncode({
        'access_token': 'tok-1',
        'refresh_token': 'ref-1',
        'expires_in': 3600,
      }),
      200,
    ),
  );
  final apiClient = MockClient((request) async {
    if (request.url.path.endsWith('/profiles/me')) {
      return http.Response(
        jsonEncode({
          'id': 'actor-1',
          'full_name': 'Synthetic User',
          'role': 'tenant',
          'is_verified': false,
        }),
        200,
      );
    }
    return onApi(request);
  });
  final repo = ConnectedAccountRepository(
    ConnectedApi('https://api.ajerni.test/api/v1', apiClient),
    ConnectedApi('https://auth.ajerni.test', authClient),
    'sb_publishable_test',
  );
  await repo.signIn('user@example.test', 'password');
  return repo;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MinimalPushPayload & privacy-safe routing', () {
    test('extracts only minimal fields and strips private content', () {
      final parsed = MinimalPushPayload.tryParse({
        'notificationId': 'notice-123',
        'kind': 'message_received',
        'resourceId': 'conv-456',
        // Sensitive fields must never leak into lock-screen alerts.
        'body': 'National ID 9991234567 and secret rent terms',
        'address': '12 Private St, Amman',
        'amount': '450.000 JOD',
      });
      expect(parsed, isNotNull);
      expect(parsed!.route, '/conversation/conv-456');
      expect(parsed.channel, PushChannel.messages);

      final en = parsed.localizedAlert('en');
      expect(en.title, 'Ajerni');
      expect(en.body, 'New listing message');
      expect(en.body, isNot(contains('9991234567')));
      expect(en.body, isNot(contains('Private St')));

      final ar = parsed.localizedAlert('ar');
      expect(ar.title, 'Ajerni');
      expect(ar.body, isNotEmpty);
      expect(ar.body, isNot(contains('9991234567')));
    });

    test('rejects unsafe resource identifiers and path traversal', () {
      expect(noticeRoute('message_received', '../admin'), isNull);
      expect(noticeRoute('offer_received', 'a/b?c=1'), isNull);
      expect(
        MinimalPushPayload.tryParse({
          'kind': 'offer_received',
          'resourceId': 'https://evil.example/x',
        }),
        isNull,
      );
    });

    test('routes every supported notification event kind cleanly', () {
      expect(
        noticeRoute('viewing_confirmed', 'v1'),
        '/viewings/v1',
      );
      expect(
        noticeRoute('offer_countered', 'o1'),
        '/offers/o1',
      );
      expect(
        noticeRoute('renewal_proposed', 'c1'),
        '/contracts/c1',
      );
      expect(noticeRoute('saved_search_match', 'l1'), '/details/l1');
      expect(
        noticeRoute('payment_due_reminder', 'p1'),
        '/tenancy/rent/p1',
      );
      expect(
        noticeRoute('maintenance_scheduled', 'm1'),
        '/tenancy/maintenance/m1',
      );
    });

    test('installation ID is a stable random UUID v4', () async {
      final store = PushInstallationIdStore();
      final first = await store.readOrCreate();
      final second = await store.readOrCreate();
      expect(first, second);
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(first),
        isTrue,
      );
    });
  });

  group('PushNotificationController lifecycle & backend contract', () {
    test('operates gracefully when push is unconfigured (zero calls)', () async {
      final bridge = _FakePushBridge();
      var requests = 0;
      final account = await _signedInAccount((_) async {
        requests++;
        return http.Response('', 204);
      });
      final controller = PushNotificationController(
        config: const PushConfig(enabled: false),
        bridge: bridge,
        repository: PushDeviceRepository(account, PushInstallationIdStore()),
        readLanguageCode: () => 'en',
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      await controller.syncActor('actor-1');
      expect(controller.state.availability, PushAvailability.unconfigured);
      expect(bridge.initCalls, 0);
      expect(requests, 0);
    });

    test(
      'registers token on sign-in, updates on refresh, deduplicates foreground alerts, handles cold-start tap, and unregisters on logout',
      () async {
        final calls = <(String method, String path, Map<String, dynamic>? body)>[];
        final account = await _signedInAccount((request) async {
          final body = request.body.isEmpty
              ? null
              : jsonDecode(request.body) as Map<String, dynamic>;
          calls.add((request.method, request.url.path, body));
          return http.Response('', 204);
        });
        final bridge = _FakePushBridge(
          initialTap: const MinimalPushPayload(
            notificationId: 'cold-1',
            kind: 'offer_received',
            resourceId: 'offer-99',
          ),
        );
        final store = PushInstallationIdStore();
        final installId = await store.readOrCreate();

        final controller = PushNotificationController(
          config: const PushConfig(enabled: true, useNativeConfig: true),
          bridge: bridge,
          repository: PushDeviceRepository(account, store),
          readLanguageCode: () => 'ar',
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        expect(controller.state.availability, PushAvailability.ready);
        expect(
          controller.state.pendingRoute,
          '/offers/offer-99',
        );
        expect(
          controller.consumePendingRoute(),
          '/offers/offer-99',
        );
        expect(controller.consumePendingRoute(), isNull);

        await controller.syncActor('actor-1');
        expect(controller.state.registration, PushRegistrationStatus.registered);
        expect(calls, hasLength(1));
        expect(calls.single.$1, 'PUT');
        expect(calls.single.$2, '/api/v1/notifications/devices/$installId');
        expect(calls.single.$3, {'token': 'fcm-token-1', 'platform': 'android'});

        // Token refresh re-registers cleanly.
        bridge.emitTokenRefresh('fcm-token-2');
        await Future<void>.delayed(Duration.zero);
        expect(calls.last.$1, 'PUT');
        expect(calls.last.$2, '/api/v1/notifications/devices/$installId');
        expect(calls.last.$3, {'token': 'fcm-token-2', 'platform': 'android'});

        // Duplicate foreground alerts suppressed; Arabic language preserved.
        const msg = MinimalPushPayload(
          notificationId: 'fg-1',
          kind: 'message_received',
          resourceId: 'conv-7',
        );
        bridge.emitForeground(msg);
        bridge.emitForeground(msg);
        await Future<void>.delayed(Duration.zero);
        expect(bridge.shownAlerts, hasLength(1));
        expect(bridge.shownAlerts.single.$2, 'ar');

        // Account switch cancels previous user's local alerts & resets dedup.
        await controller.syncActor('actor-2');
        expect(bridge.cancelAllCalls, greaterThanOrEqualTo(1));

        // Logout unregisters installation token cleanly.
        await controller.prepareSignOut();
        expect(calls.last.$1, 'DELETE');
        expect(calls.last.$2, '/api/v1/notifications/devices/$installId');
        expect(controller.state.activeActorId, isNull);
        expect(controller.state.registration, PushRegistrationStatus.idle);
      },
    );

    test(
      'handles 404 backend pending status gracefully without failing app',
      () async {
        final account = await _signedInAccount(
          (_) async => http.Response('', 404),
        );
        final bridge = _FakePushBridge();
        final controller = PushNotificationController(
          config: const PushConfig(enabled: true, useNativeConfig: true),
          bridge: bridge,
          repository: PushDeviceRepository(account, PushInstallationIdStore()),
          readLanguageCode: () => 'en',
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        await controller.syncActor('actor-1');
        expect(
          controller.state.registration,
          PushRegistrationStatus.backendPending,
        );
      },
    );

    test(
      'routes PR #131 generic inbox payload safely without leaking resource details',
      () {
        final parsed = MinimalPushPayload.tryParse({
          'notificationId': 'generic-uuid-1',
          'kind': 'inbox',
          'resourceId': 'inbox',
        });
        expect(parsed, isNotNull);
        expect(parsed!.route, '/inbox');
        expect(parsed.channel, PushChannel.updates);
        expect(parsed.localizedAlert('en').body, isNotEmpty);
        expect(parsed.localizedAlert('ar').body, isNotEmpty);
      },
    );

    test(
      'direct account switch clears pending route and resets registration state before syncing next actor',
      () async {
        final completer = Completer<void>();
        final account = await _signedInAccount((request) async {
          if (request.url.path.contains('/notifications/devices/')) {
            await completer.future;
          }
          return http.Response('', 204);
        });
        final bridge = _FakePushBridge(
          initialTap: const MinimalPushPayload(
            notificationId: 'user-a-tap',
            kind: 'message_received',
            resourceId: 'conv-private-a',
          ),
        );
        final controller = PushNotificationController(
          config: const PushConfig(enabled: true, useNativeConfig: true),
          bridge: bridge,
          repository: PushDeviceRepository(account, PushInstallationIdStore()),
          readLanguageCode: () => 'en',
        );
        addTearDown(() {
          if (!completer.isCompleted) completer.complete();
          controller.dispose();
        });

        await controller.initialize();
        expect(
          controller.state.pendingRoute,
          '/conversation/conv-private-a',
        );

        // Complete actor-1 registration first.
        completer.complete();
        await controller.syncActor('actor-1');
        expect(controller.state.registration, PushRegistrationStatus.registered);

        // Re-queue a tap for actor-1, then switch directly to actor-2 without sign-out.
        bridge.emitTap(
          const MinimalPushPayload(
            notificationId: 'user-a-tap-2',
            kind: 'offer_received',
            resourceId: 'offer-private-a',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          controller.state.pendingRoute,
          '/offers/offer-private-a',
        );

        final switchFuture = controller.syncActor('actor-2');
        expect(controller.state.pendingRoute, isNull);
        expect(controller.state.activeActorId, 'actor-2');
        // The old route must also stay cleared after asynchronous cleanup.
        await Future<void>.delayed(Duration.zero);
        expect(controller.state.pendingRoute, isNull);
        await switchFuture;
        expect(controller.state.activeActorId, 'actor-2');
        expect(controller.state.pendingRoute, isNull);

        final first = controller.syncActor('actor-1');
        final latest = controller.syncActor('actor-2');
        await Future.wait([first, latest]);
        expect(controller.state.activeActorId, 'actor-2');
        expect(controller.state.pendingRoute, isNull);
      },
    );

    test(
      'recovers from HTTP 409 by rotating installation UUID, revoking local token, and retrying once without reassignment',
      () async {
        final attempts = <(String path, Map<String, dynamic> body)>[];
        final account = await _signedInAccount((request) async {
          if (request.method == 'PUT' &&
              request.url.path.contains('/notifications/devices/')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            attempts.add((request.url.path, body));
            if (attempts.length == 1) {
              return http.Response(
                jsonEncode({'message': 'Registration unavailable'}),
                409,
              );
            }
            return http.Response('', 204);
          }
          return http.Response('', 204);
        });
        final bridge = _FakePushBridge();
        final store = PushInstallationIdStore();
        final originalId = await store.readOrCreate();
        final controller = PushNotificationController(
          config: const PushConfig(enabled: true, useNativeConfig: true),
          bridge: bridge,
          repository: PushDeviceRepository(account, store),
          readLanguageCode: () => 'en',
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        await controller.syncActor('actor-2');

        expect(attempts, hasLength(2));
        expect(
          attempts.first.$1,
          '/api/v1/notifications/devices/$originalId',
        );
        expect(attempts.first.$2['token'], 'fcm-token-1');
        expect(attempts.last.$1, isNot(attempts.first.$1));
        expect(attempts.last.$2['token'], 'fcm-token-2');
        expect(bridge.revokeTokenCalls, 1);
        expect(await store.readOrCreate(), isNot(originalId));
        expect(controller.state.registration, PushRegistrationStatus.registered);
      },
    );
  });

  group('PushSettingsCard widget', () {
    testWidgets(
      'one switch asks for permission and fits a small Arabic phone with large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final account = await _signedInAccount(
          (_) async => http.Response('', 204),
        );
        final bridge = _FakePushBridge(
          permission: PushPermissionResult.denied,
          requestResult: PushPermissionResult.granted,
        );
        final controller = PushNotificationController(
          config: const PushConfig(enabled: true, useNativeConfig: true),
          bridge: bridge,
          repository: PushDeviceRepository(account, PushInstallationIdStore()),
          readLanguageCode: () => 'ar',
        );
        await controller.initialize();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              pushNotificationControllerProvider.overrideWith(
                (_) => controller,
              ),
            ],
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: AppTheme.build(const Locale('ar')),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: PushSettingsCard(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final toggle = find.byType(Switch);
        expect(tester.widget<Switch>(toggle).value, isFalse);
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(toggle).value, isTrue);
        expect(controller.state.availability, PushAvailability.ready);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('In the app', () {
    Future<(ProviderContainer, _FakePushBridge, List<String>)> open(WidgetTester tester) async {
      final calls = <String>[];
      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.url.path == '/auth/v1/token') {
          return http.Response(jsonEncode({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600}), 200);
        }
        if (request.url.path.endsWith('/profiles/me')) {
          return http.Response(
            jsonEncode({'id': 'me', 'full_name': 'Test Person', 'role': 'tenant', 'is_verified': false}),
            200,
          );
        }
        if (request.url.path.contains('/devices/')) return http.Response('', 204);
        return http.Response(jsonEncode({'items': <Object>[], 'nextCursor': null}), 200);
      });
      final bridge = _FakePushBridge(
        initialTap: const MinimalPushPayload(notificationId: 'n1', kind: 'inbox', resourceId: 'inbox'),
      );
      final container = ProviderContainer(
        overrides: [
          connectedAccountsEnabledProvider.overrideWithValue(true),
          connectedAuthConfigProvider.overrideWithValue(
            const ConnectedAuthConfig('https://auth.ajerni.test', 'sb_publishable_fixture'),
          ),
          connectedApiProvider.overrideWithValue(ConnectedApi('https://api.ajerni.test/api/v1', client)),
          pushConfigProvider.overrideWithValue(const PushConfig(enabled: true, useNativeConfig: true)),
          pushPlatformBridgeProvider.overrideWithValue(bridge),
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
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AjerniApp()));
      await tester.pumpAndSettle();
      return (container, bridge, calls);
    }

    testWidgets('a tapped notification waits for sign-in, and signing out stops this phone first', (tester) async {
      final (container, _, calls) = await open(tester);
      expect(find.byType(InboxScreen), findsNothing);

      final auth = container.read(authControllerProvider.notifier);
      await auth.signIn('me@example.test', 'pw', role: UserRole.tenant);
      await tester.pumpAndSettle();
      expect(find.byType(InboxScreen), findsOneWidget);
      expect(calls.where((call) => call.startsWith('PUT') && call.contains('/devices/')), hasLength(1));

      auth.logOut();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);
      final stopped = calls.indexWhere((call) => call.startsWith('DELETE') && call.contains('/devices/'));
      expect(stopped, isNonNegative);
      expect(calls.indexOf('POST /auth/v1/logout'), greaterThan(stopped));
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('signing in again right after signing out keeps the new session', (tester) async {
      final (container, _, calls) = await open(tester);
      final auth = container.read(authControllerProvider.notifier);
      await auth.signIn('me@example.test', 'pw', role: UserRole.tenant);
      await tester.pumpAndSettle();
      auth.logOut();
      await auth.signIn('me@example.test', 'pw', role: UserRole.tenant);
      await tester.pumpAndSettle();
      expect(container.read(authControllerProvider).id, 'me');
      expect(calls.lastIndexOf('POST /auth/v1/token'), greaterThan(calls.indexOf('POST /auth/v1/logout')));
      await auth.authenticated((account) => account.sendAuthenticated('GET', ['favorites']));
      expect(container.read(authControllerProvider).id, 'me');
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
