import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'connected_account_repository.dart';
import 'connected_api.dart';

final connectedEmailCodesProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('AJERNI_EMAIL_CODES_ENABLED'),
);

/// The OTP has been exchanged. It cannot be submitted a second time, even
/// when the subsequent password update failed or its response was lost.
class RecoveryCodeConsumed implements Exception {
  const RecoveryCodeConsumed({required this.passwordRejected});

  final bool passwordRejected;
}

class EmailCodesRepository {
  EmailCodesRepository(this._auth, this._key) {
    if (!isSupabasePublicKey(_key)) {
      throw const FormatException('Invalid Supabase public key');
    }
  }

  final ConnectedApi _auth;
  final String _key;

  Future<void> register(String email, String password) async {
    final reply = readApiObject(
      await _post('signup', {'email': email, 'password': password}),
    );
    if (reply['access_token'] case final String token) {
      await _logout(token, 'local');
    }
  }

  Future<void> sendConfirmation(String email) async =>
      _check(await _post('resend', {'type': 'signup', 'email': email}));

  Future<void> confirmRegistration(String email, String code) async =>
      _logout(await _verify('signup', email, code), 'local');

  Future<void> sendRecovery(String email) async =>
      _check(await _post('recover', {'email': email}));

  Future<void> resetPassword(String email, String code, String password) async {
    final token = await _verify('recovery', email, code);
    var changed = false;
    try {
      _check(
        await _auth.send(
          'PUT',
          ['auth', 'v1', 'user'],
          publicKey: _key,
          token: token,
          body: {'password': password},
        ),
      );
      changed = true;
    } on ConnectedApiException catch (error) {
      throw RecoveryCodeConsumed(passwordRejected: error.status == 422);
    } on Exception {
      throw const RecoveryCodeConsumed(passwordRejected: false);
    } finally {
      await _logout(token, changed ? 'global' : 'local');
    }
  }

  Future<http.Response> _post(String path, Map<String, Object?> body) =>
      _auth.send('POST', ['auth', 'v1', path], publicKey: _key, body: body);

  Future<String> _verify(String kind, String email, String code) async {
    final reply = readApiObject(
      await _post('verify', {'type': kind, 'email': email, 'token': code}),
    );
    final token = reply['access_token'];
    if (token is! String || !RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(token)) {
      throw const FormatException('Invalid email verification response');
    }
    return token;
  }

  Future<void> _logout(String token, String scope) async {
    if (!RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(token)) return;
    try {
      await _auth.send(
        'POST',
        ['auth', 'v1', 'logout'],
        token: token,
        publicKey: _key,
        query: {'scope': scope},
      );
    } on Exception {
      // Recovery tokens belong to the request and are never persisted.
    }
  }

  void _check(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final emailCodesRepositoryProvider = Provider<EmailCodesRepository>((ref) {
  final config = ref.watch(connectedAuthConfigProvider);
  final client = http.Client();
  ref.onDispose(client.close);
  return EmailCodesRepository(
    ConnectedApi(config.origin, client),
    config.publicKey,
  );
});
