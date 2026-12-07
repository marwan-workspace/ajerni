import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class ConnectedSessionVault {
  Future<String?> read();
  Future<void> store(String? refreshToken);
}

class DeviceSessionVault implements ConnectedSessionVault {
  DeviceSessionVault(String authOrigin, String apiUrl)
    : _key =
          'ajerni-refresh-${sha256.convert(utf8.encode('$authOrigin\n$apiUrl'))}';

  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  final String _key;

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> store(String? refreshToken) => refreshToken == null
      ? _storage.delete(key: _key)
      : _storage.write(key: _key, value: refreshToken);
}
