import 'package:ajerni_app/src/data/repositories/agreement_verifier.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const id = 'd69308c8-b999-42c0-a78c-1e9434def844';
const base = 'https://api.ajerni.test/api/v1';
const path = 'agreement-verification/$id';
const digest =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
const form = '<form data-digest="$digest">';
const html = {'content-type': 'text/html; charset=utf-8'};

void main() {
  test(
    'code and QR compare only local bytes against the public verifier',
    () async {
      final calls = <Uri>[];
      final client = MockClient((request) async {
        calls.add(request.url);
        expect(request.method, 'GET');
        expect(request.bodyBytes, isEmpty);
        expect(request.headers['authorization'], isNull);
        expect(request.headers['apikey'], isNull);
        expect(request.headers['accept'], 'text/html');
        return http.Response('<body>$form</form></body>', 200, headers: html);
      });
      final verifier = AgreementVerifier(ConnectedApi(base, client));
      expect(verifier.documentId('$base/demo-agreement-verification/$id'), id);
      expect(
        await verifier.verify(id, 'abc'.codeUnits),
        AgreementVerification.matches,
      );
      expect(
        await verifier.verify('$base/$path', 'abd'.codeUnits),
        AgreementVerification.modified,
      );
      expect(calls, [Uri.parse('$base/$path'), Uri.parse('$base/$path')]);
    },
  );

  test(
    'invalid origins, paths, references and file sizes make no requests',
    () async {
      final client = MockClient((_) async => fail('unexpected request'));
      final verifier = AgreementVerifier(ConnectedApi(base, client));
      for (final input in [
        '',
        'fixture-code',
        'a$id',
        'https://other.test/api/v1/$path',
        'https://user@api.ajerni.test/api/v1/$path',
        '$base/../api/v1/$path',
        '$base/$path?token=secret',
        '$base/$path#fragment',
        '$base/%2e/$path',
        'http://127.0.0.1:3000/api/v1/$path',
        '$base/$path/',
      ]) {
        await expectLater(verifier.verify(input, [1]), throwsFormatException);
      }
      await expectLater(verifier.verify(id, []), throwsFormatException);
      await expectLater(
        verifier.verify(id, List.filled(1048577, 0)),
        throwsFormatException,
      );
    },
  );

  test(
    'emulator accepts the printed loopback QR only on the configured port',
    () async {
      final client = MockClient((request) async {
        expect(request.url.host, '10.0.2.2');
        return http.Response('', 404);
      });
      final verifier = AgreementVerifier(
        ConnectedApi('http://10.0.2.2:3000/api/v1', client),
      );
      expect(verifier.documentId('http://127.0.0.1:3001/api/v1/$path'), isNull);
      expect(
        await verifier.verify('http://127.0.0.1:3000/api/v1/$path', [1]),
        AgreementVerification.notFound,
      );
    },
  );

  test(
    'malformed, ambiguous and failed responses never count as a mismatch',
    () async {
      for (final response in [
        http.Response(form, 200),
        http.Response('bad', 200, headers: html),
        http.Response('$form$form', 200, headers: html),
        http.Response(form, 302, headers: html),
        http.Response('', 503),
      ]) {
        final verifier = AgreementVerifier(
          ConnectedApi(base, MockClient((_) async => response)),
        );
        await expectLater(
          verifier.verify(id, [1]),
          throwsA(isA<ConnectedApiException>()),
        );
      }
    },
  );
}
