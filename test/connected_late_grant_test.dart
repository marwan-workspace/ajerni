import 'dart:async';
import 'dart:convert';

import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'a grant arriving after logout is revoked without touching the new account',
    () async {
      final sent = Completer<void>();
      final lateGrant = Completer<http.Response>();
      final revoked = <String?>[];
      http.Response grant(String id) => http.Response(
        jsonEncode({
          'access_token': 'access-$id',
          'refresh_token': 'refresh-$id',
          'expires_in': 3600,
        }),
        200,
      );
      final auth = ConnectedApi(
        'https://auth.ajerni.test',
        MockClient((req) async {
          if (req.url.path.endsWith('/logout')) {
            expect(req.url.queryParameters['scope'], 'local');
            revoked.add(req.headers['authorization']);
            return http.Response('', 204);
          }
          if (!sent.isCompleted) {
            sent.complete();
            return lateGrant.future;
          }
          return grant('new');
        }),
      );
      final api = ConnectedApi(
        'https://api.ajerni.test',
        MockClient((req) async {
          expect(req.headers['authorization'], 'Bearer access-new');
          return http.Response('', 404);
        }),
      );
      final repo = ConnectedAccountRepository(
        api,
        auth,
        'sb_publishable_fixture',
      );
      final old = repo.signIn('old@example.test', 'synthetic');
      await sent.future;
      await repo.signOut();
      await repo.signIn('new@example.test', 'synthetic');
      final rejected = expectLater(old, throwsA(isA<ConnectedApiException>()));
      lateGrant.complete(grant('old'));
      await rejected;
      expect(revoked, ['Bearer access-old']);
      await repo.sendAuthenticated('GET', ['profiles', 'me']);
      await repo.signOut();
      expect(revoked, ['Bearer access-old', 'Bearer access-new']);
    },
  );
}
