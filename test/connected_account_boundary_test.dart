import 'dart:async';

import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Accounts extends Fake implements ConnectedAccountRepository {
  @override
  Future<ConnectedProfile> signIn(String email, String password) async =>
      ConnectedProfile(email, 'Synthetic user', 'tenant', false);

  @override
  Future<void> signOut() async {}
}

void main() {
  for (final unauthorized in [false, true]) {
    test('previous actor response cannot reach or clear the next account '
        '(unauthorized = $unauthorized)', () async {
      final container = ProviderContainer(
        overrides: [
          connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
        ],
      );
      addTearDown(container.dispose);
      final account = container.read(connectedAccountProvider.notifier);
      await account.signIn('first@example.test', 'fixture');
      final waiting = Completer<String>();
      final request = account.runAuthenticated(() => waiting.future);
      await account.signOut();
      await account.signIn('second@example.test', 'fixture');
      final result = expectLater(
        request,
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 401),
        ),
      );
      if (unauthorized) {
        waiting.completeError(const ConnectedApiException(401));
      } else {
        waiting.complete('previous actor details');
      }
      await result;
      expect(
        container.read(connectedAccountProvider)?.profile?.id,
        'second@example.test',
      );
      expect(await account.runAuthenticated(() async => 'second'), 'second');
    });
  }
}
