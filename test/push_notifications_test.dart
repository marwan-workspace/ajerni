import 'dart:async';
import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/notifications/push_notification_models.dart';
import 'package:ajerni_app/src/core/notifications/push_notification_service.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/push_device_repository.dart';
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
      expect(parsed!.route, '/browse/account/messages/conv-456');
      expect(parsed.channel, PushChannel.messages);

      final en = parsed.localizedAlert('en');
      expect(en.title, 'Ajerni');
      expect(en.body, 'New listing message');
      expect(en.body, isNot(contains('9991234567')));
      expect(en.body, isNot(contains('Private St')));

      final ar = parsed.localizedAlert('ar');
      expect(ar.title, 'أجرني');
      expect(ar.body, isNotEmpty);
      expect(ar.body, isNot(contains('9991234567')));
    });

    test('rejects unsafe resource identifiers and path traversal', () {
      expect(notificationRouteFor('message_received', '../admin'), isNull);
      expect(notificationRouteFor('offer_received', 'a/b?c=1'), isNull);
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
        notificationRouteFor('viewing_confirmed', 'v1'),
        '/browse/account/notifications/viewings/v1',
      );
      expect(
        notificationRouteFor('offer_countered', 'o1'),
        '/browse/account/offers/o1',
      );
      expect(
        notificationRouteFor('renewal_proposed', 'c1'),
        '/browse/account/contracts/c1',
      );
      expect(notificationRouteFor('saved_search_match', 'l1'), '/browse/l1');
      expect(
        notificationRouteFor('payment_due_reminder', 'p1'),
        '/browse/account/tenancy/rent/p1',
      );
      expect(
        notificationRouteFor('maintenance_scheduled', 'm1'),
        '/browse/account/tenancy/maintenance/m1',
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
          '/browse/account/offers/offer-99',
        );
        expect(
          controller.consumePendingRoute(),
          '/browse/account/offers/offer-99',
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
        expect(parsed!.route, '/browse/account/notifications');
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
          '/browse/account/messages/conv-private-a',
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
          '/browse/account/offers/offer-private-a',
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
      'renders unconfigured and permission-needed states cleanly in Arabic RTL at 320px/200%',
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
              theme: AppTheme.dark(const Locale('ar')),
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

        final enableBtn = find.byKey(const ValueKey('push-enable-button'));
        expect(enableBtn, findsOneWidget);
        await tester.ensureVisible(enableBtn);
        await tester.pumpAndSettle();
        await tester.tap(enableBtn);
        await tester.pumpAndSettle();
        expect(controller.state.availability, PushAvailability.ready);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
