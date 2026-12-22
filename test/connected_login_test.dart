import 'dart:convert';

import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_config.dart';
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
  test('connected sign-in cannot use fixture shortcuts', () async {
    final s = _setUp(role: 'tenant');
    final auth = s.container.read(authControllerProvider.notifier);
    await expectLater(
      auth.continueAsRole(UserRole.admin),
      throwsA(isA<ConnectedApiException>()),
    );
    await expectLater(
      auth.continueWithPhone('fixture'),
      throwsA(isA<ConnectedApiException>()),
    );
    expect(s.container.read(authControllerProvider).role, UserRole.guest);
    expect(s.calls, isEmpty);
  });

  test('a pending profile never inherits the previous user', () async {
    final s = _setUp(role: null);
    final auth = s.container.read(authControllerProvider.notifier);
    auth.syncProfile(const ConnectedProfile('old', 'Previous', 'lessor', true));
    expect(
      await auth.signIn('new@example.test', 'pw', role: UserRole.owner),
      SignInOutcome.needsProfile,
    );
    expect(s.container.read(authControllerProvider).role, UserRole.guest);
    await auth.provision('New Tenant');
    expect(s.container.read(authControllerProvider).id, 'new-user');
  });

  test(
    'owner entry cannot grant ownership during tenant provisioning',
    () async {
      final s = _setUp(role: null);
      final auth = s.container.read(authControllerProvider.notifier);
      expect(
        await auth.signIn('new@example.test', 'pw', role: UserRole.owner),
        SignInOutcome.needsProfile,
      );
      await auth.provision('New Tenant');
      expect(s.container.read(authControllerProvider).role, UserRole.tenant);
    },
  );

  test('connected switches respect the current profile and logout', () async {
    final s = _setUp(role: 'tenant');
    final auth = s.container.read(authControllerProvider.notifier);
    await auth.signIn('t@example.test', 'pw', role: UserRole.owner);
    expect(s.container.read(authControllerProvider).role, UserRole.tenant);
    for (final role in [UserRole.owner, UserRole.admin]) {
      auth.switchRole(role);
      expect(s.container.read(authControllerProvider).role, UserRole.tenant);
    }
    await auth.logOut();
    auth.switchRole(UserRole.owner);
    expect(s.container.read(authControllerProvider).role, UserRole.guest);
  });

  test(
    'profile refresh drops revoked privileges and preserves permitted views',
    () async {
      final s = _setUp(role: 'lessor');
      final auth = s.container.read(authControllerProvider.notifier);
      await auth.signIn('o@example.test', 'pw', role: UserRole.owner);
      auth.switchRole(UserRole.admin);
      expect(s.container.read(authControllerProvider).role, UserRole.owner);
      auth.switchRole(UserRole.tenant);
      auth.syncProfile(
        const ConnectedProfile('user-1', 'Owner', 'lessor', true),
      );
      expect(s.container.read(authControllerProvider).role, UserRole.tenant);
      auth.switchRole(UserRole.owner);
      auth.syncProfile(
        const ConnectedProfile('user-1', 'Tenant', 'tenant', true),
      );
      expect(s.container.read(authControllerProvider).role, UserRole.tenant);
      auth.syncProfile(
        const ConnectedProfile('user-2', 'Staff', 'admin', true),
      );
      auth.switchRole(UserRole.tenant);
      expect(s.container.read(authControllerProvider).role, UserRole.admin);
    },
  );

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

  test('a staff account is refused on the tenant sign-in', () async {
    final s = _setUp(role: 'admin');
    final auth = s.container.read(authControllerProvider.notifier);
    await expectLater(
      auth.signIn('s@example.test', 'pw', role: UserRole.tenant),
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
