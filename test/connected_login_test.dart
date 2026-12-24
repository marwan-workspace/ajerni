import 'dart:convert';

import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _key = 'sb_publishable_fixture';

({ProviderContainer container, List<String> calls}) _setUp({
  required String? role,
  int tokenStatus = 200,
}) {
  final calls = <String>[];
  final client = MockClient((request) async {
    calls.add('${request.method} ${request.url.path}');
    if (request.url.path == '/auth/v1/token') {
      return tokenStatus == 200
          ? http.Response(
              jsonEncode({
                'access_token': 'access',
                'refresh_token': 'refresh',
                'expires_in': 3600,
              }),
              200,
            )
          : http.Response('{}', tokenStatus);
    }
    if (request.url.path == '/api/v1/profiles/me') {
      if (request.method == 'PUT') {
        return http.Response(
          jsonEncode({
            'id': 'new-user',
            'full_name': 'New Tenant',
            'role': 'tenant',
            'is_verified': false,
          }),
          200,
        );
      }
      return role == null
          ? http.Response('{}', 404)
          : http.Response(
              jsonEncode({
                'id': 'user-1',
                'full_name': 'Fixture Person',
                'role': role,
                'is_verified': false,
              }),
              200,
            );
    }
    return http.Response('', 204);
  });
  final container = ProviderContainer(
    overrides: [
      connectedAccountsEnabledProvider.overrideWithValue(true),
      connectedAccountRepositoryProvider.overrideWithValue(
        ConnectedAccountRepository(
          ConnectedApi('https://api.ajerni.test/api/v1', client),
          ConnectedApi('https://auth.ajerni.test', client),
          _key,
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  return (container: container, calls: calls);
}

void main() {
  test('an account signs in on the side chosen at the start', () async {
    final s = _setUp(role: 'lessor');
    final auth = s.container.read(authControllerProvider.notifier);
    final outcome = await auth.signIn(
      'owner@example.test',
      'pw',
      role: UserRole.owner,
    );
    expect(outcome, SignInOutcome.signedIn);
    final user = s.container.read(authControllerProvider);
    expect(user.role, UserRole.owner);
    expect(user.name, 'Fixture Person');
    expect(user.initials, 'FP');
  });

  test('the same account can sign in on either side and switch', () async {
    final s = _setUp(role: 'lessor');
    final auth = s.container.read(authControllerProvider.notifier);
    await auth.signIn('a@example.test', 'pw', role: UserRole.tenant);
    expect(s.container.read(authControllerProvider).role, UserRole.tenant);
    auth.switchRole(UserRole.owner);
    expect(s.container.read(authControllerProvider).role, UserRole.owner);
  });

  test('a normal account is refused by the admin sign-in', () async {
    final s = _setUp(role: 'tenant');
    final auth = s.container.read(authControllerProvider.notifier);
    expect(await auth.signInAdmin('t@example.test', 'pw'), isFalse);
    expect(s.container.read(authControllerProvider).role, UserRole.guest);
    expect(s.calls, contains('POST /auth/v1/logout'));
  });

  test('a staff account opens the staff area from the ordinary sign-in', () async {
    final s = _setUp(role: 'admin');
    final auth = s.container.read(authControllerProvider.notifier);
    await auth.signIn('s@example.test', 'pw', role: UserRole.tenant);
    expect(s.container.read(authControllerProvider).role, UserRole.admin);
  });

  test('an ordinary account is refused on the staff sign-in', () async {
    final s = _setUp(role: 'tenant');
    final auth = s.container.read(authControllerProvider.notifier);
    await expectLater(
      auth.signIn('t@example.test', 'pw', role: UserRole.admin),
      throwsA(isA<WrongAccountType>()),
    );
    expect(s.container.read(authControllerProvider).role, UserRole.guest);
  });

  test('a new account creates its tenant profile after sign-in', () async {
    final s = _setUp(role: null);
    final auth = s.container.read(authControllerProvider.notifier);
    final outcome = await auth.signIn(
      'new@example.test',
      'pw',
      role: UserRole.tenant,
    );
    expect(outcome, SignInOutcome.needsProfile);
    expect(s.container.read(authControllerProvider).role, UserRole.guest);
    await auth.provision('New Tenant');
    expect(s.container.read(authControllerProvider).role, UserRole.tenant);
  });

  test('wrong credentials surface as HTTP 400', () async {
    final s = _setUp(role: 'tenant', tokenStatus: 400);
    final auth = s.container.read(authControllerProvider.notifier);
    await expectLater(
      auth.signIn('tenant@example.test', 'bad', role: UserRole.tenant),
      throwsA(isA<ConnectedApiException>()),
    );
    expect(s.container.read(authControllerProvider).role, UserRole.guest);
  });
}
