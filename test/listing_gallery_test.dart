import 'dart:convert';
import 'dart:typed_data';

import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/listing_gallery_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response jsonResponse(Object data) => http.Response(jsonEncode(data), 200);

void main() {
  test(
    'authenticated photo upload uses only the expected bucket and repeats finalization without uploading twice',
    () async {
      final bytes = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
      var uploads = 0;
      var finalizations = 0;
      final keys = <String?>[];
      final auth = ConnectedApi(
        'https://auth.ajerni.test',
        MockClient((request) async {
          if (request.url.path == '/auth/v1/token') {
            return jsonResponse({
              'access_token': 'owner-token',
              'refresh_token': 'fixture',
              'expires_in': 3600,
            });
          }
          expect(
            request.url.path,
            '/storage/v1/object/listing-photo-quarantine/listing/photo.png',
          );
          expect(request.headers['authorization'], 'Bearer owner-token');
          expect(request.headers['apikey'], 'sb_publishable_fixture');
          expect(request.headers['content-type'], 'image/png');
          expect(request.headers['x-upsert'], 'false');
          expect(request.bodyBytes, bytes);
          uploads++;
          return jsonResponse({});
        }),
      );
      final api = ConnectedApi(
        'https://api.ajerni.test/api/v1',
        MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer owner-token');
          switch (request.url.path) {
            case '/api/v1/profiles/me':
              return jsonResponse({
                'id': 'owner',
                'full_name': 'Fixture',
                'role': 'lessor',
                'is_verified': true,
              });
            case '/api/v1/properties/mine/listing/photo-uploads':
              keys.add(request.headers['idempotency-key']);
              expect(jsonDecode(request.body), {'contentType': 'image/png'});
              return jsonResponse({
                'id': 'photo',
                'status': uploads == 0 ? 'reserved' : 'closed',
              });
            case '/api/v1/properties/mine/listing/photos/photo/finalize':
              expect(request.method, 'PUT');
              if (++finalizations == 1) return http.Response('', 503);
              return jsonResponse({
                'id': 'photo',
                'caption': '',
                'position': 1,
              });
            default:
              throw StateError('Unexpected API route');
          }
        }),
      );
      final account = ConnectedAccountRepository(
        api,
        auth,
        'sb_publishable_fixture',
      );
      await account.signIn('fixture@example.test', 'fixture password');
      final gallery = ListingGalleryRepository(api, () => account);
      Future<ListingPhoto> add() =>
          gallery.add('listing', bytes, 'image/png', 'same-key');
      await expectLater(add(), throwsA(isA<ConnectedApiException>()));
      expect((await add()).id, 'photo');
      expect(keys, ['same-key', 'same-key']);
      expect(uploads, 1);
    },
  );
}
