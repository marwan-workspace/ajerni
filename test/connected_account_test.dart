import 'dart:async';
import 'dart:convert';

import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _api = 'https://api.ajerni.test/api/v1';
const _auth = 'https://auth.ajerni.test';
const _key = 'sb_publishable_fixture';
const _profile = {
  'id': 'fixture-user',
  'full_name': 'Synthetic tenant',
  'role': 'tenant',
  'is_verified': false,
};
const _listingId = '5ce1280e-7038-48fa-81bc-49988147cb40';

http.Response _session(String name) => http.Response(
  jsonEncode({
    'access_token': 'access-$name',
    'refresh_token': 'refresh-$name',
    'expires_in': 120,
  }),
  200,
);

http.Response _verifiedProfile() => http.Response(jsonEncode(_profile), 200);

void main() {
  test('accepts Supabase publishable and legacy anon keys only', () {
    String legacy(String role) {
      final claims = base64Url.encode(utf8.encode(jsonEncode({'role': role})));
      return 'fixture.${claims.replaceAll('=', '')}.fixture';
    }

    expect(isSupabasePublicKey(_key), isTrue);
    expect(isSupabasePublicKey(legacy('anon')), isTrue);
    expect(isSupabasePublicKey(legacy('service_role')), isFalse);
    expect(isSupabasePublicKey('sb_secret_fixture'), isFalse);
    expect(isSupabasePublicKey('fixture.!.fixture'), isFalse);
  });

  test('concurrent authenticated requests share a rotating refresh', () async {
    var now = DateTime.utc(2026, 12, 7);
    final refreshStarted = Completer<void>();
    final releaseRefresh = Completer<http.Response>();
    final grants = <String?>[];
    final favoriteWrites = <String>[];
    final auth = ConnectedApi(
      _auth,
      MockClient((request) async {
        expect(request.headers['apikey'], _key);
        expect(request.url.path, '/auth/v1/token');
        expect(request.headers['authorization'], isNull);
        final grant = request.url.queryParameters['grant_type'];
        grants.add(grant);
        if (grant == 'password') return _session('first');
        expect(jsonDecode(request.body), {'refresh_token': 'refresh-first'});
        refreshStarted.complete();
        return releaseRefresh.future;
      }),
    );
    final api = ConnectedApi(
      _api,
      MockClient((request) async {
        expect(request.headers['apikey'], isNull);
        if (request.url.path.endsWith('/profiles/me')) {
          expect(request.headers['authorization'], 'Bearer access-first');
          return _verifiedProfile();
        }
        expect(request.headers['authorization'], 'Bearer access-rotated');
        expect(request.url.path, '/api/v1/favorites/$_listingId');
        favoriteWrites.add(request.method);
        return http.Response('', 204);
      }),
    );
    final repository = ConnectedAccountRepository(
      api,
      auth,
      _key,
      now: () => now,
    );
    expect(
      (await repository.signIn('fixture@example.test', 'fixture'))?.id,
      _profile['id'],
    );
    now = now.add(const Duration(seconds: 100));
    final save = repository.sendAuthenticated('PUT', ['favorites', _listingId]);
    final remove = repository.sendAuthenticated('DELETE', [
      'favorites',
      _listingId,
    ]);
    await refreshStarted.future;
    releaseRefresh.complete(_session('rotated'));
    await Future.wait([save, remove]);
    expect(grants, ['password', 'refresh_token']);
    expect(favoriteWrites, ['PUT', 'DELETE']);
  });

  test(
    'logout clears state before an outstanding refresh can restore access',
    () async {
      var now = DateTime.utc(2026, 12, 7);
      final revoked = <String?>[];
      final refreshStarted = Completer<void>();
      final releaseRefresh = Completer<http.Response>();
      final auth = ConnectedApi(
        _auth,
        MockClient((request) async {
          if (request.url.path.endsWith('logout')) {
            expect(request.url.queryParameters, {'scope': 'local'});
            revoked.add(request.headers['authorization']);
            return http.Response('', 204);
          }
          if (request.url.queryParameters['grant_type'] == 'password') {
            return _session('first');
          }
          refreshStarted.complete();
          return releaseRefresh.future;
        }),
      );
      final api = ConnectedApi(
        _api,
        MockClient((request) async {
          expect(request.url.path, '/api/v1/profiles/me');
          return _verifiedProfile();
        }),
      );
      final repository = ConnectedAccountRepository(
        api,
        auth,
        _key,
        now: () => now,
      );
      await repository.signIn('fixture@example.test', 'fixture');
      now = now.add(const Duration(seconds: 100));
      final check = expectLater(
        repository.sendAuthenticated('GET', ['favorites']),
        throwsA(isA<ConnectedApiException>()),
      );
      await refreshStarted.future;
      await repository.signOut();
      releaseRefresh.complete(_session('late'));
      await check;
      expect(revoked, ['Bearer access-first', 'Bearer access-late']);
      await expectLater(
        repository.sendAuthenticated('GET', ['favorites']),
        throwsA(isA<ConnectedApiException>()),
      );
    },
  );
}
