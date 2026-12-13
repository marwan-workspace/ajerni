import 'dart:async';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Accounts extends Fake implements ConnectedAccountRepository {
  @override
  Future<ConnectedProfile> signIn(String email, String password) async {
    if (password == 'wrong') throw const ConnectedApiException(401);
    return ConnectedProfile(email, 'Synthetic user', 'tenant', false);
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('signing out clears the previous email on a shared phone', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
          connectedSessionRestoreProvider.overrideWith((ref) async {}),
        ],
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: ConnectedAccountScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'first@example.test');
    await tester.enterText(fields.at(1), 'wrong');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(fields.first).controller!.text,
      'first@example.test',
    );
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
    await tester.enterText(fields.at(1), 'fixture');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic user'), findsOneWidget);
    final signOut = find.text('Sign out');
    await tester.scrollUntilVisible(signOut, 300);
    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.first).controller!.text, isEmpty);
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
  });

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
