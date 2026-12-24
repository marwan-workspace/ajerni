import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/push_device_repository.dart';
import 'push_notification_models.dart';

enum PushAvailability {
  unconfigured,
  initializing,
  permissionNeeded,
  permissionDenied,
  ready,
  unavailable,
}

enum PushRegistrationStatus { idle, registered, backendPending, failed }

enum PushPermissionResult { granted, provisional, denied }

class PushNotificationState {
  const PushNotificationState({
    this.availability = PushAvailability.unconfigured,
    this.registration = PushRegistrationStatus.idle,
    this.enabledByUser = true,
    this.pendingRoute,
    this.activeActorId,
    this.lastForegroundEvent,
  });

  final PushAvailability availability;
  final PushRegistrationStatus registration;
  final bool enabledByUser;
  final String? pendingRoute;
  final String? activeActorId;
  final MinimalPushPayload? lastForegroundEvent;

  PushNotificationState copyWith({
    PushAvailability? availability,
    PushRegistrationStatus? registration,
    bool? enabledByUser,
    String? Function()? pendingRoute,
    String? Function()? activeActorId,
    MinimalPushPayload? Function()? lastForegroundEvent,
  }) => PushNotificationState(
    availability: availability ?? this.availability,
    registration: registration ?? this.registration,
    enabledByUser: enabledByUser ?? this.enabledByUser,
    pendingRoute: pendingRoute != null ? pendingRoute() : this.pendingRoute,
    activeActorId: activeActorId != null ? activeActorId() : this.activeActorId,
    lastForegroundEvent: lastForegroundEvent != null
        ? lastForegroundEvent()
        : this.lastForegroundEvent,
  );
}

/// Top-level background message handler for FCM.
///
/// Only parses minimal non-sensitive fields and displays a privacy-safe
/// localized local notification when the payload carries no system alert.
@pragma('vm:entry-point')
Future<void> ajerniFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    final payload = MinimalPushPayload.tryParse(message.data);
    if (payload == null) return;
    if (message.notification != null) {
      // System tray already rendered the notification; avoid duplicates.
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final language = prefs.getString('ajerni_locale') == 'ar' ? 'ar' : 'en';
    final plugin = FlutterLocalNotificationsPlugin();
    const init = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await plugin.initialize(settings: init);
    final alert = payload.localizedAlert(language);
    final channel = payload.channel;
    await plugin.show(
      id: payload.dedupKey.hashCode & 0x7fffffff,
      title: alert.title,
      body: alert.body,
      payload: payload.encodeTapPayload(),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.localizedName(language),
          channelDescription: channel.localizedDescription(language),
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  } catch (_) {
    // Background isolate errors must never crash the host process.
  }
}

/// Platform abstraction over Firebase Messaging + Flutter Local Notifications.
/// Keeps push initialization, permission requests, channels, token streams,
/// and tap callbacks cleanly unit-testable without live Firebase credentials.
abstract class PushPlatformBridge {
  String? get platformName;
  Stream<String> get onTokenRefresh;
  Stream<MinimalPushPayload> get onForegroundMessage;
  Stream<MinimalPushPayload> get onNotificationTap;

  Future<bool> initialize({
    required PushConfig config,
    required String languageCode,
  });

  Future<PushPermissionResult> requestPermission();
  Future<PushPermissionResult> currentPermission();
  Future<String?> getToken();
  Future<void> revokeToken();
  Future<MinimalPushPayload?> getInitialTap();
  Future<void> showLocalAlert(
    MinimalPushPayload payload, {
    required String languageCode,
  });
  Future<void> cancelAllLocalAlerts();
  void dispose();
}

class FirebasePushPlatformBridge implements PushPlatformBridge {
  FirebasePushPlatformBridge({FlutterLocalNotificationsPlugin? localPlugin})
    : _local = localPlugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _local;
  final _tokenRefresh = StreamController<String>.broadcast();
  final _foreground = StreamController<MinimalPushPayload>.broadcast();
  final _taps = StreamController<MinimalPushPayload>.broadcast();
  final List<StreamSubscription<dynamic>> _subs = [];
  String? _latestToken;
  bool _initialized = false;
  bool _disposed = false;

  @override
  String? get platformName => currentPushPlatformName();

  @override
  Stream<String> get onTokenRefresh => _tokenRefresh.stream;

  @override
  Stream<MinimalPushPayload> get onForegroundMessage => _foreground.stream;

  @override
  Stream<MinimalPushPayload> get onNotificationTap => _taps.stream;

  @override
  Future<bool> initialize({
    required PushConfig config,
    required String languageCode,
  }) async {
    if (_initialized) return true;
    if (!config.isConfigured || platformName == null) return false;
    try {
      if (Firebase.apps.isEmpty) {
        final options = config.toFirebaseOptions();
        if (options != null) {
          await Firebase.initializeApp(options: options);
        } else {
          await Firebase.initializeApp();
        }
      }
      FirebaseMessaging.onBackgroundMessage(ajerniFirebaseBackgroundHandler);

      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _local.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          final parsed = MinimalPushPayload.decodeTapPayload(response.payload);
          if (parsed != null && !_disposed) _taps.add(parsed);
        },
      );

      await _createAndroidChannels(languageCode);

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
              alert: false,
              badge: true,
              sound: false,
            );
      }

      _subs.add(
        FirebaseMessaging.instance.onRegistered.listen((token) {
          final clean = token.trim();
          if (!_disposed && clean.isNotEmpty) {
            _latestToken = clean;
            _tokenRefresh.add(clean);
          }
        }),
      );
      _subs.add(
        FirebaseMessaging.onMessage.listen((message) {
          final parsed = MinimalPushPayload.tryParse(message.data);
          if (parsed != null && !_disposed) _foreground.add(parsed);
        }),
      );
      _subs.add(
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
          final parsed = MinimalPushPayload.tryParse(message.data);
          if (parsed != null && !_disposed) _taps.add(parsed);
        }),
      );
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _createAndroidChannels(String languageCode) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    for (final channel in PushChannel.values) {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          channel.id,
          channel.localizedName(languageCode),
          description: channel.localizedDescription(languageCode),
          importance: Importance.high,
        ),
      );
    }
  }

  PushPermissionResult _mapAuth(AuthorizationStatus status) => switch (status) {
    AuthorizationStatus.authorized => PushPermissionResult.granted,
    AuthorizationStatus.provisional => PushPermissionResult.provisional,
    _ => PushPermissionResult.denied,
  };

  @override
  Future<PushPermissionResult> currentPermission() async {
    if (!_initialized) return PushPermissionResult.denied;
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      return _mapAuth(settings.authorizationStatus);
    } catch (_) {
      return PushPermissionResult.denied;
    }
  }

  @override
  Future<PushPermissionResult> requestPermission() async {
    if (!_initialized) return PushPermissionResult.denied;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _local
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await android?.requestNotificationsPermission();
        if (granted == false) return PushPermissionResult.denied;
      }
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      return _mapAuth(settings.authorizationStatus);
    } catch (_) {
      return PushPermissionResult.denied;
    }
  }

  @override
  Future<String?> getToken() async {
    if (!_initialized) return null;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // Best-effort APNs check; on iOS simulators APNs token may be null.
        await FirebaseMessaging.instance.getAPNSToken();
      }
      if (_latestToken != null && _latestToken!.isNotEmpty) {
        return _latestToken;
      }
      final next = FirebaseMessaging.instance.onRegistered.first.timeout(
        const Duration(seconds: 5),
      );
      await FirebaseMessaging.instance.register();
      final token = (await next).trim();
      if (token.isEmpty) return null;
      _latestToken = token;
      return token;
    } catch (_) {
      return _latestToken;
    }
  }

  @override
  Future<void> revokeToken() async {
    _latestToken = null;
    if (!_initialized) return;
    try {
      await FirebaseMessaging.instance.unregister();
    } catch (_) {
      // Best-effort local token revocation on 409 conflict recovery.
    }
  }

  @override
  Future<MinimalPushPayload?> getInitialTap() async {
    if (!_initialized) return null;
    try {
      final fcm = await FirebaseMessaging.instance.getInitialMessage();
      if (fcm != null) {
        final parsed = MinimalPushPayload.tryParse(fcm.data);
        if (parsed != null) return parsed;
      }
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        return MinimalPushPayload.decodeTapPayload(
          launch?.notificationResponse?.payload,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> showLocalAlert(
    MinimalPushPayload payload, {
    required String languageCode,
  }) async {
    if (!_initialized) return;
    final alert = payload.localizedAlert(languageCode);
    final channel = payload.channel;
    await _local.show(
      id: payload.dedupKey.hashCode & 0x7fffffff,
      title: alert.title,
      body: alert.body,
      payload: payload.encodeTapPayload(),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.localizedName(languageCode),
          channelDescription: channel.localizedDescription(languageCode),
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  @override
  Future<void> cancelAllLocalAlerts() async {
    if (!_initialized) return;
    try {
      await _local.cancelAll();
    } catch (_) {
      // Best-effort cleanup on sign-out.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    unawaited(_tokenRefresh.close());
    unawaited(_foreground.close());
    unawaited(_taps.close());
  }
}

/// Manages optional push initialization, session-aware device registration,
/// logout token removal, account-switch isolation, foreground presentation,
/// duplicate suppression, and cold-start / tap routing.
class PushNotificationController extends StateNotifier<PushNotificationState> {
  PushNotificationController({
    required PushConfig config,
    required PushPlatformBridge bridge,
    required PushDeviceRepository? repository,
    required String Function() readLanguageCode,
  }) : _config = config,
       _bridge = bridge,
       _repository = repository,
       _readLanguageCode = readLanguageCode,
       super(const PushNotificationState());

  static const _optInKey = 'ajerni_push_enabled_by_user';

  final PushConfig _config;
  final PushPlatformBridge _bridge;
  final PushDeviceRepository? _repository;
  final String Function() _readLanguageCode;
  final _deliveryDedup = PushDeduplicator();
  final _tapDedup = PushDeduplicator();
  final List<StreamSubscription<dynamic>> _subs = [];
  int _sessionGeneration = 0;
  bool _initialized = false;
  bool _disposed = false;

  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;

    final prefs = await SharedPreferences.getInstance();
    final optedIn = prefs.getBool(_optInKey) ?? true;
    if (_disposed) return;
    state = state.copyWith(enabledByUser: optedIn);

    if (!_config.isConfigured) {
      state = state.copyWith(availability: PushAvailability.unconfigured);
      return;
    }
    if (_bridge.platformName == null) {
      state = state.copyWith(availability: PushAvailability.unavailable);
      return;
    }

    state = state.copyWith(availability: PushAvailability.initializing);
    final ok = await _bridge.initialize(
      config: _config,
      languageCode: _readLanguageCode(),
    );
    if (_disposed) return;
    if (!ok) {
      state = state.copyWith(availability: PushAvailability.unavailable);
      return;
    }

    _subs.add(_bridge.onTokenRefresh.listen(_onTokenRefresh));
    _subs.add(_bridge.onForegroundMessage.listen(_onForegroundMessage));
    _subs.add(_bridge.onNotificationTap.listen(_onNotificationTap));

    final initial = await _bridge.getInitialTap();
    if (_disposed) return;
    if (initial != null) {
      _queueTap(initial);
    }

    final permission = await _bridge.currentPermission();
    if (_disposed) return;
    final availability = switch (permission) {
      PushPermissionResult.granted ||
      PushPermissionResult.provisional => PushAvailability.ready,
      PushPermissionResult.denied => PushAvailability.permissionNeeded,
    };
    state = state.copyWith(availability: availability);

    if (availability == PushAvailability.ready &&
        state.enabledByUser &&
        state.activeActorId != null) {
      await _registerCurrentToken(_sessionGeneration, state.activeActorId!);
    }
  }

  /// Called when the signed-in profile changes (sign-in, restore, or switch).
  Future<void> syncActor(String? actorId) async {
    if (_disposed) return;
    if (actorId == state.activeActorId) return;

    final previous = state.activeActorId;
    final generation = ++_sessionGeneration;

    final switchedAccount = previous != null && actorId != previous;
    if (switchedAccount) {
      // Account switch or sign-out: isolate notifications and pending routes.
      _deliveryDedup.clear();
      _tapDedup.clear();
    }

    // Publish the new actor before yielding so a rapid switch back cannot
    // mistake the old actor for the current one and skip the transition.
    state = state.copyWith(
      activeActorId: () => actorId,
      registration: actorId == null || switchedAccount
          ? PushRegistrationStatus.idle
          : state.registration,
      pendingRoute: actorId == null || switchedAccount ? () => null : null,
      lastForegroundEvent: () => null,
    );

    if (switchedAccount) {
      await _bridge.cancelAllLocalAlerts();
      if (_disposed || generation != _sessionGeneration) return;
    }
    if (actorId == null) return;
    if (!_initialized) await initialize();
    if (_disposed || generation != _sessionGeneration) return;

    if (state.availability == PushAvailability.ready && state.enabledByUser) {
      await _registerCurrentToken(generation, actorId);
    }
  }

  /// Called BEFORE revoking the active Supabase session on logout so the
  /// backend accepts `DELETE /api/v1/notifications/devices/{installationId}`.
  Future<void> prepareSignOut() async {
    if (_disposed) return;
    final hadActor = state.activeActorId != null;
    _sessionGeneration++;
    _deliveryDedup.clear();
    _tapDedup.clear();
    await _bridge.cancelAllLocalAlerts();
    if (hadActor && _config.isConfigured && _repository != null) {
      await _repository.unregisterDevice();
    }
    if (_disposed) return;
    state = state.copyWith(
      activeActorId: () => null,
      registration: PushRegistrationStatus.idle,
      pendingRoute: () => null,
      lastForegroundEvent: () => null,
    );
  }

  /// Requests OS notification permissions and registers the device token.
  Future<bool> requestPermissionAndRegister() async {
    if (_disposed) return false;
    if (!_initialized) await initialize();
    if (_disposed) return false;
    if (state.availability == PushAvailability.unconfigured ||
        state.availability == PushAvailability.unavailable) {
      return false;
    }
    final result = await _bridge.requestPermission();
    if (_disposed) return false;
    if (result == PushPermissionResult.denied) {
      state = state.copyWith(
        availability: PushAvailability.permissionDenied,
        registration: PushRegistrationStatus.idle,
      );
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_optInKey, true);
    if (_disposed) return false;
    state = state.copyWith(
      availability: PushAvailability.ready,
      enabledByUser: true,
    );
    final actor = state.activeActorId;
    if (actor != null) {
      await _registerCurrentToken(_sessionGeneration, actor);
    }
    return true;
  }

  /// Enables or disables push registration for this device while preserving
  /// server-side notification category preferences.
  Future<void> setEnabledByUser(bool enabled) async {
    if (_disposed) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_optInKey, enabled);
    if (_disposed) return;
    state = state.copyWith(enabledByUser: enabled);
    if (!enabled) {
      await _bridge.cancelAllLocalAlerts();
      if (state.activeActorId != null &&
          _config.isConfigured &&
          _repository != null) {
        await _repository.unregisterDevice();
      }
      if (!_disposed) {
        state = state.copyWith(registration: PushRegistrationStatus.idle);
      }
      return;
    }
    if (state.availability == PushAvailability.permissionNeeded ||
        state.availability == PushAvailability.permissionDenied) {
      await requestPermissionAndRegister();
      return;
    }
    final actor = state.activeActorId;
    if (actor != null && state.availability == PushAvailability.ready) {
      await _registerCurrentToken(_sessionGeneration, actor);
    }
  }

  String? consumePendingRoute() {
    final route = state.pendingRoute;
    if (route == null) return null;
    state = state.copyWith(pendingRoute: () => null);
    return route;
  }

  Future<void> _registerCurrentToken(int generation, String actorId) async {
    final platform = _bridge.platformName;
    if (platform == null) return;
    final token = await _bridge.getToken();
    if (_disposed ||
        generation != _sessionGeneration ||
        state.activeActorId != actorId ||
        !state.enabledByUser) {
      return;
    }
    if (token == null || token.isEmpty) {
      state = state.copyWith(registration: PushRegistrationStatus.failed);
      return;
    }
    await _syncToken(generation, actorId, token, platform);
  }

  Future<void> _onTokenRefresh(String token) async {
    final actor = state.activeActorId;
    final platform = _bridge.platformName;
    if (_disposed ||
        actor == null ||
        platform == null ||
        !state.enabledByUser ||
        state.availability != PushAvailability.ready) {
      return;
    }
    await _syncToken(_sessionGeneration, actor, token, platform);
  }

  Future<void> _syncToken(
    int generation,
    String actorId,
    String token,
    String platform, {
    bool allowConflictRetry = true,
  }) async {
    final repo = _repository;
    if (repo == null) return;
    try {
      final result = await repo.registerDevice(
        token: token,
        platform: platform,
      );
      if (_disposed ||
          generation != _sessionGeneration ||
          state.activeActorId != actorId) {
        return;
      }
      if (result == PushDeviceSyncResult.conflict && allowConflictRetry) {
        if (!state.enabledByUser) return;
        await repo.rotateInstallationId();
        if (_disposed ||
            generation != _sessionGeneration ||
            state.activeActorId != actorId ||
            !state.enabledByUser) {
          return;
        }
        await _bridge.revokeToken();
        if (_disposed ||
            generation != _sessionGeneration ||
            state.activeActorId != actorId ||
            !state.enabledByUser) {
          return;
        }
        final freshToken = await _bridge.getToken();
        if (_disposed ||
            generation != _sessionGeneration ||
            state.activeActorId != actorId ||
            !state.enabledByUser) {
          return;
        }
        if (freshToken == null || freshToken.isEmpty) {
          state = state.copyWith(registration: PushRegistrationStatus.failed);
          return;
        }
        await _syncToken(
          generation,
          actorId,
          freshToken,
          platform,
          allowConflictRetry: false,
        );
        return;
      }
      state = state.copyWith(
        registration: switch (result) {
          PushDeviceSyncResult.synced => PushRegistrationStatus.registered,
          PushDeviceSyncResult.endpointUnavailable =>
            PushRegistrationStatus.backendPending,
          PushDeviceSyncResult.conflict ||
          PushDeviceSyncResult.failed => PushRegistrationStatus.failed,
        },
      );
    } catch (_) {
      if (!_disposed &&
          generation == _sessionGeneration &&
          state.activeActorId == actorId) {
        state = state.copyWith(registration: PushRegistrationStatus.failed);
      }
    }
  }

  void _onForegroundMessage(MinimalPushPayload payload) {
    if (_disposed || state.activeActorId == null || !state.enabledByUser) {
      return;
    }
    if (!_deliveryDedup.recordIfNew(payload.dedupKey)) return;
    state = state.copyWith(lastForegroundEvent: () => payload);
    unawaited(
      _bridge.showLocalAlert(payload, languageCode: _readLanguageCode()),
    );
  }

  void _onNotificationTap(MinimalPushPayload payload) {
    if (_disposed) return;
    _queueTap(payload);
  }

  void _queueTap(MinimalPushPayload payload) {
    final route = payload.route;
    if (route == null) return;
    if (!_tapDedup.recordIfNew('tap:${payload.dedupKey}')) return;
    state = state.copyWith(pendingRoute: () => route);
  }

  @override
  void dispose() {
    _disposed = true;
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    _bridge.dispose();
    super.dispose();
  }
}

final pushConfigProvider = Provider<PushConfig>(
  (ref) => PushConfig.fromEnvironment(),
);

final pushPlatformBridgeProvider = Provider<PushPlatformBridge>(
  (ref) => FirebasePushPlatformBridge(),
);

final pushNotificationControllerProvider =
    StateNotifierProvider<PushNotificationController, PushNotificationState>((
      ref,
    ) {
      final config = ref.watch(pushConfigProvider);
      final bridge = ref.watch(pushPlatformBridgeProvider);
      final repository = ref.watch(pushDeviceRepositoryProvider);
      final controller = PushNotificationController(
        config: config,
        bridge: bridge,
        repository: repository,
        readLanguageCode: () {
          // Read persisted locale without coupling controller lifecycle to locale rebuilds.
          return _currentAppLanguageCode;
        },
      );
      return controller;
    });

String _currentAppLanguageCode = 'en';

void updatePushLocaleLanguage(String languageCode) {
  _currentAppLanguageCode = languageCode == 'ar' ? 'ar' : 'en';
}
