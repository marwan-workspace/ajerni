import 'dart:convert';

import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/connected_session_vault.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Vault implements ConnectedSessionVault {
  String? refresh;
  @override
  Future<String?> read() async => refresh;
  @override
  Future<void> store(String? refreshToken) async {
    refresh = refreshToken;
  }
}

void main() {
  test(
    'device restart rotates the stored refresh token and sign-out removes it',
    () async {
      final vault = _Vault();
      final calls = <String>[];
      final auth = ConnectedApi(
        'https://auth.ajerni.test',
        MockClient((request) async {
          if (request.url.path.endsWith('/logout')) {
            expect(request.headers['authorization'], 'Bearer second-access');
            return http.Response('', 204);
          }
          final grant = request.url.queryParameters['grant_type']!;
          calls.add(grant);
          final name = grant == 'password' ? 'first' : 'second';
          if (grant == 'refresh_token') {
            expect(jsonDecode(request.body), {
              'refresh_token': 'first-refresh',
            });
          }
          return http.Response(
            jsonEncode({
              'access_token': '$name-access',
              'refresh_token': '$name-refresh',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );
      final api = ConnectedApi(
        'https://api.ajerni.test/api/v1',
        MockClient((request) async {
          expect(request.url.path, '/api/v1/profiles/me');
          expect(
            request.headers['authorization'],
            'Bearer ${calls.length == 1 ? 'first' : 'second'}-access',
          );
          return http.Response(
            '{"id":"fixture","full_name":"Synthetic tenant","role":"tenant","is_verified":false}',
            200,
          );
        }),
      );
      ConnectedAccountRepository launch() => ConnectedAccountRepository(
        api,
        auth,
        'sb_publishable_fixture',
        vault: vault,
      );

      await launch().signIn('fixture@example.test', 'fixture-password');
      expect(vault.refresh, 'first-refresh');
      final restarted = launch();
      final restored = await restarted.restore();
      expect(restored?.profile?.id, 'fixture');
      expect(vault.refresh, 'second-refresh');
      await restarted.signOut();
      expect(vault.refresh, isNull);
      expect(await launch().restore(), isNull);
      expect(calls, ['password', 'refresh_token']);
    },
  );

  test(
    'expired refresh credentials are cleared without loading private data',
    () async {
      final vault = _Vault()..refresh = 'expired-refresh';
      final auth = ConnectedApi(
        'https://auth.ajerni.test',
        MockClient((_) async => http.Response('{}', 400)),
      );
      final api = ConnectedApi(
        'https://api.ajerni.test/api/v1',
        MockClient((_) async {
          fail('A rejected stored session must not request private data');
        }),
      );
      final repo = ConnectedAccountRepository(
        api,
        auth,
        'sb_publishable_fixture',
        vault: vault,
      );
      expect(await repo.restore(), isNull);
      expect(vault.refresh, isNull);
    },
  );
}
