import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

enum PushDeviceSyncResult { synced, conflict, endpointUnavailable, failed }

/// Generates and persists a stable random UUID v4 installation identifier.
/// Contains no physical hardware identifiers or personal information.
class PushInstallationIdStore {
  PushInstallationIdStore({Random? random})
    : _random = random ?? Random.secure();

  static const _storageKey = 'ajerni_push_installation_id';
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  final Random _random;
  String? _cached;

  Future<String> readOrCreate() async {
    if (_cached != null) return _cached!;
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_storageKey);
    if (existing != null && _uuid.hasMatch(existing)) {
      _cached = existing;
      return existing;
    }
    final fresh = _generateUuidV4();
    await prefs.setString(_storageKey, fresh);
    _cached = fresh;
    return fresh;
  }

  /// Generates and persists a fresh random UUID v4 installation identifier.
  /// Used after a 409 registration conflict on account switch when prior
  /// deregistration did not complete, without forcing reassignment.
  Future<String> rotate() async {
    final prefs = await SharedPreferences.getInstance();
    final fresh = _generateUuidV4();
    await prefs.setString(_storageKey, fresh);
    _cached = fresh;
    return fresh;
  }

  String _generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int byte) => byte.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}

/// Registers and removes push device tokens with the Ajerni backend contract:
/// - `PUT /api/v1/notifications/devices/{installationId}` `{token, platform}`
/// - `DELETE /api/v1/notifications/devices/{installationId}`
class PushDeviceRepository {
  const PushDeviceRepository(this._account, this._installations);

  final ConnectedAccountRepository _account;
  final PushInstallationIdStore _installations;

  Future<String> installationId() => _installations.readOrCreate();

  Future<String> rotateInstallationId() => _installations.rotate();

  Future<PushDeviceSyncResult> registerDevice({
    required String token,
    required String platform,
  }) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty ||
        (platform != 'android' && platform != 'ios')) {
      return PushDeviceSyncResult.failed;
    }
    final id = await installationId();
    try {
      final response = await _account.sendAuthenticated(
        'PUT',
        ['notifications', 'devices', id],
        body: {'token': cleanToken, 'platform': platform},
      );
      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        return PushDeviceSyncResult.synced;
      }
      if (response.statusCode == 409) {
        return PushDeviceSyncResult.conflict;
      }
      if (response.statusCode == 404 || response.statusCode == 501) {
        return PushDeviceSyncResult.endpointUnavailable;
      }
      if (response.statusCode == 401) {
        throw const ConnectedApiException(401);
      }
      return PushDeviceSyncResult.failed;
    } on ConnectedApiException catch (error) {
      if (error.status == 401) rethrow;
      if (error.status == 409) {
        return PushDeviceSyncResult.conflict;
      }
      if (error.status == 404 || error.status == 501) {
        return PushDeviceSyncResult.endpointUnavailable;
      }
      return PushDeviceSyncResult.failed;
    } catch (_) {
      return PushDeviceSyncResult.failed;
    }
  }

  Future<PushDeviceSyncResult> unregisterDevice() async {
    final id = await installationId();
    try {
      final response = await _account.sendAuthenticated(
        'DELETE',
        ['notifications', 'devices', id],
      );
      if (response.statusCode == 200 || response.statusCode == 204) {
        return PushDeviceSyncResult.synced;
      }
      if (response.statusCode == 404 || response.statusCode == 501) {
        return PushDeviceSyncResult.endpointUnavailable;
      }
      return PushDeviceSyncResult.failed;
    } catch (_) {
      return PushDeviceSyncResult.failed;
    }
  }
}

final pushInstallationIdStoreProvider = Provider<PushInstallationIdStore>(
  (ref) => PushInstallationIdStore(),
);

final pushDeviceRepositoryProvider = Provider<PushDeviceRepository?>((ref) {
  if (!ref.watch(connectedAuthConfigProvider).isEnabled) return null;
  return PushDeviceRepository(
    ref.watch(connectedAccountRepositoryProvider),
    ref.watch(pushInstallationIdStoreProvider),
  );
});
