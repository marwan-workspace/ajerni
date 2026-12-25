import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

const _loopbackHosts = {'localhost', '127.0.0.1', '10.0.2.2'};

Uri firstPartyUri(String value, {required bool allowDebugHttp}) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      uri.hasQuery ||
      (uri.scheme != 'https' &&
          !(allowDebugHttp &&
              uri.scheme == 'http' &&
              _loopbackHosts.contains(uri.host)))) {
    throw const FormatException('Invalid Ajerni service URL');
  }
  return uri;
}

/// Local HTTP and simulated signing work in debug and profile builds, never in
/// a release. Profile is the full-speed build used for demonstrations.
const localDemoBuild = !kReleaseMode;

class ConnectedApi {
  ConnectedApi(String baseUrl, this._client, {bool allowDebugHttp = localDemoBuild})
    : _base = firstPartyUri(baseUrl, allowDebugHttp: allowDebugHttp);

  final Uri _base;
  final http.Client _client;

  Uri resolve(List<String> path, {Map<String, String>? query}) => _base.replace(
    pathSegments: [
      ..._base.pathSegments.where((segment) => segment.isNotEmpty),
      ...path,
    ],
    queryParameters: query,
  );

  Future<http.Response> send(
    String method,
    List<String> path, {
    Map<String, String>? query,
    String accept = 'application/json',
    String? token,
    String? publicKey,
    String? commandKey,
    Map<String, Object?>? body,
    ({List<int> data, String contentType})? upload,
  }) {
    assert(body == null || upload == null);
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      resolve(path, query: query),
      abortTrigger: abort.future,
    )..followRedirects = false;
    request.headers['Accept'] = accept;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (publicKey != null) request.headers['apikey'] = publicKey;
    if (commandKey != null) request.headers['Idempotency-Key'] = commandKey;
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (upload != null) {
      request.headers['Content-Type'] = upload.contentType;
      request.headers['x-upsert'] = 'false';
      request.bodyBytes = upload.data;
    }
    // Keep one deadline through the last response byte. Timing out the future
    // alone leaves the underlying transfer running alongside a manual retry.
    const deadline = Duration(seconds: 10);
    return _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(
          deadline,
          onTimeout: () {
            abort.complete();
            throw TimeoutException('Ajerni request timed out', deadline);
          },
        );
  }
}

class ConnectedApiException implements Exception {
  const ConnectedApiException(this.status);
  final int status;

  @override
  String toString() => 'ConnectedApiException(HTTP $status)';
}

Map<String, dynamic> readApiObject(http.Response response) {
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw ConnectedApiException(response.statusCode);
  }
  final value = jsonDecode(utf8.decode(response.bodyBytes));
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Unexpected Ajerni service response');
  }
  return value;
}

final connectedApiUrlProvider = Provider<String>(
  (ref) => const String.fromEnvironment('AJERNI_API_BASE_URL'),
);

final connectedApiProvider = Provider<ConnectedApi>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return ConnectedApi(ref.watch(connectedApiUrlProvider), client);
});

String newConnectedCommandKey() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
