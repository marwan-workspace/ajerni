import 'dart:convert';
import 'dart:typed_data';

import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/maintenance_photos_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Map<String, Object?> value, [int status = 200]) =>
    http.Response(
      jsonEncode(value),
      status,
      headers: {'content-type': 'application/json'},
    );

void main() {
  test('uses private routes and preserves the picker retry key', () async {
    final payload = Uint8List.fromList([255, 216, 255, 0]);
    final photo = Uint8List.fromList('RIFF0000WEBP'.codeUnits);
    var attempts = 0;
    final account = ConnectedAccountRepository(
      ConnectedApi(
        'https://api.ajerni.test/api/v1',
        MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer fixture-token');
          final path = request.url.path;
          if (path.endsWith('/profiles/me')) {
            return _json({
              'id': 'tenant',
              'role': 'tenant',
              'full_name': 'Fixture tenant',
              'is_verified': false,
            });
          }
          if (path.endsWith('/photos') && request.method == 'POST') {
            expect(path, '/api/v1/maintenance/fixture/photos');
            expect(request.headers['idempotency-key'], 'fixture-key');
            expect(jsonDecode(request.body), {
              'image': base64Encode(payload),
              'contentType': 'image/jpeg',
            });
            attempts++;
            return attempts == 1
                ? _json({}, 503)
                : _json({'id': 'photo-1'}, 201);
          }
          if (path.endsWith('/photos')) {
            return _json({
              'canUpload': true,
              'items': [
                {'id': 'photo-1', 'position': 1},
              ],
            });
          }
          if (path.endsWith('/photo-1/content')) {
            return http.Response.bytes(
              photo,
              200,
              headers: {'content-type': 'image/webp'},
            );
          }
          return _json({}, 404);
        }),
      ),
      ConnectedApi(
        'https://auth.ajerni.test',
        MockClient(
          (_) async => _json({
            'access_token': 'fixture-token',
            'refresh_token': 'fixture-refresh',
            'expires_in': 3600,
          }),
        ),
      ),
      'sb_publishable_fixture',
    );
    await account.signIn('fixture@example.test', 'fixture-password');

    final repository = MaintenancePhotosRepository(account);
    Future<void> upload() =>
        repository.add('fixture', payload, 'image/jpeg', 'fixture-key');
    await expectLater(upload(), throwsA(isA<ConnectedApiException>()));
    await upload();
    final listing = await repository.list('fixture');
    expect(listing.canUpload, isTrue);
    expect(listing.items.single, (id: 'photo-1', position: 1));
    expect(await repository.read('fixture', 'photo-1'), photo);
    await expectLater(
      repository.read('fixture', 'other-photo'),
      throwsA(
        isA<ConnectedApiException>().having(
          (error) => error.status,
          'status',
          404,
        ),
      ),
    );
  });
}
