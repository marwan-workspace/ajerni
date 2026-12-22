import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'connected_api.dart';
import 'connected_session_vault.dart';
import 'public_listings_repository.dart';

bool isSupabasePublicKey(String key) {
  if (RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(key)) return true;
  final parts = key.split('.');
  if (parts.length != 3 ||
      !parts.every((part) => RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(part))) {
    return false;
  }
  try {
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    return claims is Map<String, dynamic> && claims['role'] == 'anon';
  } on FormatException {
    return false;
  }
}

class ConnectedAuthConfig {
  const ConnectedAuthConfig(this.origin, this.publicKey);
  final String origin;
  final String publicKey;

  bool get isEnabled {
    if (!isSupabasePublicKey(publicKey)) return false;
    try {
      return firstPartyUri(
        origin,
        allowDebugHttp: kDebugMode,
      ).pathSegments.every((segment) => segment.isEmpty);
    } on FormatException {
      return false;
    }
  }
}

final connectedAuthConfigProvider = Provider<ConnectedAuthConfig>(
  (ref) => const ConnectedAuthConfig(
    String.fromEnvironment('AJERNI_AUTH_URL'),
    String.fromEnvironment('AJERNI_SUPABASE_PUBLIC_KEY'),
  ),
);

typedef PrivateDetails = ({String fullName, String mobile, String city});

class ConnectedProfile {
  const ConnectedProfile(this.id, this.fullName, this.role, this.isVerified);
  factory ConnectedProfile.fromJson(Map<String, dynamic> json) =>
      ConnectedProfile(
        json['id'] as String,
        json['full_name'] as String,
        json['role'] as String,
        json['is_verified'] as bool,
      );

  final String id;
  final String fullName;
  final String role;
  final bool isVerified;
  bool get isLessor => role == 'lessor';
}

class _Session {
  _Session(Map<String, dynamic> json, DateTime now)
    : access = json['access_token'] as String,
      refresh = json['refresh_token'] as String,
      expiry = now.add(Duration(seconds: json['expires_in'] as int)) {
    if (!RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(access) ||
        refresh.isEmpty ||
        !expiry.isAfter(now)) {
      throw const FormatException('Invalid Ajerni session');
    }
  }

  final String access;
  final String refresh;
  final DateTime expiry;
}

class ConnectedAccountRepository {
  ConnectedAccountRepository(
    this._api,
    this._auth,
    this._publicKey, {
    DateTime Function()? now,
    ConnectedSessionVault? vault,
  }) : _now = now ?? DateTime.now,
       _vault = vault {
    if (!isSupabasePublicKey(_publicKey)) {
      throw const FormatException('Invalid Supabase public key');
    }
  }

  final ConnectedApi _api;
  final ConnectedApi _auth;
  final String _publicKey;
  final DateTime Function() _now;
  final ConnectedSessionVault? _vault;
  Future<void> _vaultWrites = Future.value();
  _Session? _session;
  Future<_Session>? _refreshing;
  int _generation = 0;

  Future<ConnectedProfile?> signIn(String email, String password) async {
    final generation = ++_generation;
    _session = null;
    _refreshing = null;
    await _store(generation, null);
    final session = await _requestToken('password', {
      'email': email.trim(),
      'password': password,
    });
    if (_generation != generation) {
      // Logout may have completed before this grant arrived. Revoke just
      // the abandoned session, leaving any newer sign-in untouched.
      await _revoke(session);
      throw const ConnectedApiException(401);
    }
    _session = session;
    try {
      final profile = await _profile();
      _checkGeneration(generation);
      await _store(generation, _session!.refresh);
      _checkGeneration(generation);
      return profile;
    } catch (_) {
      if (_generation == generation) {
        try {
          await signOut();
        } on Exception {
          // The original sign-in error still describes the failure.
        }
      }
      rethrow;
    }
  }

  Future<({ConnectedProfile? profile})?> restore() async {
    if (_vault == null || _session != null) return null;
    final generation = _generation;
    await _vaultWrites;
    final token = await _vault.read();
    if (token == null || token.isEmpty || _generation != generation) {
      return null;
    }
    try {
      await _rotate(token, generation);
      final profile = await _profile();
      _checkGeneration(generation);
      return (profile: profile);
    } catch (error) {
      if (_generation != generation) return null;
      _session = null;
      if (error is ConnectedApiException &&
          const {400, 401, 403}.contains(error.status)) {
        await _store(generation, null);
        return null;
      }
      rethrow;
    }
  }

  Future<ConnectedProfile?> _profile() async {
    final response = await sendAuthenticated('GET', ['profiles', 'me']);
    return response.statusCode == 404
        ? null
        : ConnectedProfile.fromJson(readApiObject(response));
  }

  Future<void> signOut() async {
    final session = _session;
    final generation = ++_generation;
    _session = null;
    _refreshing = null;
    await Future.wait([
      _store(generation, null),
      if (session != null) _revoke(session),
    ]);
  }

  Future<void> _revoke(_Session session) async {
    try {
      await _auth.send(
        'POST',
        ['auth', 'v1', 'logout'],
        query: {'scope': 'local'},
        token: session.access,
        publicKey: _publicKey,
      );
    } on Exception {
      // Local credentials are already discarded. Revocation can fail offline.
    }
  }

  Future<ConnectedProfile> provision(String fullName) async {
    final response = await sendAuthenticated(
      'PUT',
      ['profiles', 'me'],
      body: {'fullName': fullName.trim()},
    );
    return ConnectedProfile.fromJson(readApiObject(response));
  }

  Future<PrivateDetails> details([PrivateDetails? changes]) async {
    final response = await sendAuthenticated(
      changes == null ? 'GET' : 'PUT',
      ['profiles', 'me', 'details'],
      body: changes == null
          ? null
          : {
              'fullName': changes.fullName,
              'mobile': changes.mobile,
              'city': changes.city,
            },
    );
    final data = readApiObject(response);
    return (
      fullName: data['fullName'] as String,
      mobile: data['mobile'] as String,
      city: data['city'] as String,
    );
  }

  Future<ConnectedProfile> rename(String fullName) async {
    final response = await sendAuthenticated(
      'PATCH',
      ['profiles', 'me'],
      body: {'fullName': fullName.trim()},
    );
    return ConnectedProfile.fromJson(readApiObject(response));
  }

  Future<PublicListingPage> favorites({String? cursor}) async {
    final response = await sendAuthenticated(
      'GET',
      ['favorites'],
      query: {'limit': '20', 'cursor': ?cursor},
    );
    return PublicListingPage.fromJson(readApiObject(response));
  }

  Future<void> setFavorite(String listingId, {required bool saved}) async {
    final response = await sendAuthenticated(saved ? 'PUT' : 'DELETE', [
      'favorites',
      listingId,
    ]);
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<http.Response> sendAuthenticated(
    String method,
    List<String> path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? commandKey,
  }) async {
    final generation = _generation;
    final session = await _activeSession();
    if (_generation != generation) throw const ConnectedApiException(401);
    final response = await _api.send(
      method,
      path,
      query: query,
      token: session.access,
      body: body,
      commandKey: commandKey,
    );
    if (_generation != generation) throw const ConnectedApiException(401);
    if (response.statusCode == 401 && identical(session, _session)) {
      final invalidated = ++_generation;
      _session = null;
      _refreshing = null;
      try {
        await _store(invalidated, null);
      } on Exception {
        // The server has already rejected this session.
      }
    }
    return response;
  }

  Future<void> uploadListingPhoto(
    String propertyId,
    String photoId,
    List<int> data,
    String contentType,
  ) => _uploadQuarantinePhoto(
    'listing-photo-quarantine',
    propertyId,
    photoId,
    data,
    contentType,
  );

  Future<void> uploadInspectionPhoto(
    String inspectionId,
    String photoId,
    List<int> data,
    String contentType,
  ) => _uploadQuarantinePhoto(
    'inspection-evidence-quarantine',
    inspectionId,
    photoId,
    data,
    contentType,
  );

  Future<void> _uploadQuarantinePhoto(
    String bucket,
    String subjectId,
    String photoId,
    List<int> data,
    String contentType,
  ) async {
    final extension = switch (contentType) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      _ => throw const FormatException('Unsupported image'),
    };
    final generation = _generation;
    final session = await _activeSession();
    if (_generation != generation) throw const ConnectedApiException(401);
    final response = await _auth.send(
      'POST',
      ['storage', 'v1', 'object', bucket, subjectId, '$photoId.$extension'],
      token: session.access,
      publicKey: _publicKey,
      upload: (data: data, contentType: contentType),
    );
    if (_generation != generation) throw const ConnectedApiException(401);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<_Session> _activeSession() async {
    final session = _session;
    if (session == null) throw const ConnectedApiException(401);
    if (session.expiry.isAfter(_now().add(const Duration(seconds: 30)))) {
      return session;
    }

    final generation = _generation;
    final refresh = _refreshing ??= _rotate(session.refresh, generation);
    try {
      final renewed = await refresh;
      _checkGeneration(generation);
      return renewed;
    } on ConnectedApiException catch (error) {
      if (_generation != generation) throw const ConnectedApiException(401);
      if (const {400, 401, 403}.contains(error.status)) {
        _session = null;
        try {
          await _store(generation, null);
        } on Exception {
          // Still handle the rejected refresh as a signed-out state.
        }
        throw const ConnectedApiException(401);
      }
      rethrow;
    } finally {
      if (identical(_refreshing, refresh)) _refreshing = null;
    }
  }

  void _checkGeneration(int generation) {
    if (_generation != generation) throw const ConnectedApiException(401);
  }

  Future<void> _store(int generation, String? refresh) {
    final vault = _vault;
    if (vault == null) return Future.value();
    final update = _vaultWrites.then((_) async {
      if (_generation == generation) await vault.store(refresh);
    });
    _vaultWrites = update.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return update;
  }

  Future<_Session> _rotate(String refresh, int generation) async {
    final session = await _requestToken('refresh_token', {
      'refresh_token': refresh,
    });
    try {
      _checkGeneration(generation);
      await _store(generation, session.refresh);
      _checkGeneration(generation);
    } catch (_) {
      await _revoke(session);
      if (_generation == generation) _session = null;
      rethrow;
    }
    return _session = session;
  }

  Future<_Session> _requestToken(
    String grant,
    Map<String, Object?> body,
  ) async {
    final response = await _auth.send(
      'POST',
      ['auth', 'v1', 'token'],
      query: {'grant_type': grant},
      publicKey: _publicKey,
      body: body,
    );
    return _Session(readApiObject(response), _now());
  }

  /// Uploads raw bytes to a Supabase Storage object (same project as auth).
  /// The object path is only writable by its reserving owner, enforced by
  /// storage RLS (see listing photo quarantine uploads).
  Future<void> uploadStorageObject({
    required String bucket,
    required String objectPath,
    required List<int> bytes,
    required String contentType,
  }) async {
    final generation = _generation;
    final session = await _activeSession();
    if (_generation != generation) throw const ConnectedApiException(401);
    final response = await _auth.send(
      'POST',
      ['storage', 'v1', 'object', bucket, ...objectPath.split('/')],
      token: session.access,
      publicKey: _publicKey,
      upload: (data: bytes, contentType: contentType),
    );
    if (_generation != generation) throw const ConnectedApiException(401);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final connectedAccountRepositoryProvider = Provider<ConnectedAccountRepository>(
  (ref) {
    final config = ref.watch(connectedAuthConfigProvider);
    final api = ref.watch(connectedApiProvider);
    final apiUrl = ref.watch(connectedApiUrlProvider);
    final client = http.Client();
    ref.onDispose(client.close);
    return ConnectedAccountRepository(
      api,
      ConnectedApi(config.origin, client),
      config.publicKey,
      vault: DeviceSessionVault.isSupported
          ? DeviceSessionVault(config.origin, apiUrl)
          : null,
    );
  },
);
