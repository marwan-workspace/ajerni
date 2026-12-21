import 'dart:convert';
import 'dart:typed_data';

import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/inspection_photos_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'resumes an ambiguous inspection upload and processes one reservation',
    () async {
      const file = '/api/v1/inspections/fixture/evidence-uploads';
      const photos = '/api/v1/inspections/fixture/photos';
      final calls = <String>[];
      final account = ConnectedAccountRepository(
        ConnectedApi(
          'https://api.ajerni.test/api/v1',
          MockClient((request) async {
            final path = request.url.path;
            expect(request.headers['authorization'], 'Bearer access');
            if (path.endsWith('/profiles/me')) {
              return http.Response(
                '{"id":"fixture","full_name":"Tenant","role":"tenant","is_verified":false}',
                200,
              );
            }
            calls.add('${request.method} $path');
            if (path == file) {
              expect(request.headers['idempotency-key'], 'command');
              expect(jsonDecode(request.body), {'contentType': 'image/png'});
              return http.Response('{"id":"photo","status":"reserved"}', 201);
            }
            if (path == '$file/photo') {
              return http.Response(
                '{"id":"photo","status":"quarantined"}',
                200,
              );
            }
            if (path == '$photos/photo/finalize') {
              return http.Response('{"id":"photo","status":"processed"}', 200);
            }
            expect(path, '$photos/photo/content');
            return http.Response.bytes(
              [1, 2, 3],
              200,
              headers: {'content-type': 'image/webp'},
            );
          }),
        ),
        ConnectedApi(
          'https://auth.ajerni.test',
          MockClient((request) async {
            if (request.url.path == '/auth/v1/token') {
              return http.Response(
                '{"access_token":"access","refresh_token":"refresh","expires_in":120}',
                200,
              );
            }
            expect(
              request.url.path,
              '/storage/v1/object/inspection-evidence-quarantine/fixture/photo.png',
            );
            expect(request.headers['authorization'], 'Bearer access');
            expect(request.headers['content-type'], 'image/png');
            return http.Response('{}', 409);
          }),
        ),
        'sb_publishable_fixture',
      );
      await account.signIn('fixture@example.test', 'password');
      final repository = InspectionPhotosRepository(account);
      await repository.add(
        'fixture',
        Uint8List.fromList([1, 2, 3]),
        'image/png',
        'command',
      );
      expect(await repository.read('fixture', 'photo'), [1, 2, 3]);
      expect(calls, [
        'POST $file',
        'GET $file/photo',
        'PUT $photos/photo/finalize',
        'GET $photos/photo/content',
      ]);
    },
  );
}
