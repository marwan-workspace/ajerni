import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';
import 'package:ajerni_app/src/data/mock/dev_admin_credentials.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a missing or incorrect mock password never grants admin', () async {
    final repo = MockAuthRepository();
    expect(await repo.signInAdmin(kDevAdminEmail, ''), isNull);
    expect(await repo.signInAdmin(kDevAdminEmail, '   '), isNull);
    expect(
      await repo.signInAdmin(kDevAdminEmail, '${kDevAdminPassword}x'),
      isNull,
    );
    expect(
      await repo.signInAdmin('other@example.test', kDevAdminPassword),
      isNull,
    );
  });

  test('mock admin access requires explicit debug configuration', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final provider = container.read(authControllerProvider.notifier);
    final ok = await provider.signInAdmin(kDevAdminEmail, kDevAdminPassword);
    final configured = kDevAdminPassword.trim().isNotEmpty;
    expect(ok, configured);
    expect(
      container.read(authControllerProvider).role,
      configured ? UserRole.admin : UserRole.guest,
    );
    final router = container.read(routerProvider);
    for (final path in ['/admin-login', '/admin']) {
      expect(
        router.configuration.findMatch(Uri.parse(path)).isError,
        !kDevAdminEnabled,
      );
    }
    provider.logOut();
    expect(container.read(authControllerProvider).role, UserRole.guest);
  });
}
