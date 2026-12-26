import 'dart:async';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/features/contract/property_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Accounts extends Fake implements ConnectedAccountRepository {
  @override
  Future<ConnectedProfile?> signIn(String email, String password) async =>
      ConnectedProfile(email, 'Test tenant', 'tenant', false);
  @override
  Future<void> signOut() async {}
}

class _History extends Fake implements ContractReviewRepository {
  final calls = <String>[];

  @override
  Future<List<PropertyHistoryEvent>> propertyHistory(String id) async {
    calls.add(id);
    if (calls.length == 2) throw const ConnectedApiException(503);
    return [
      PropertyHistoryEvent.fromJson({
        'kind': id == 'first' ? 'check_in' : 'repair_completed',
        'recordedAt': '2026-12-08T08:00:00Z',
      }),
    ];
  }
}

void main() {
  testWidgets(
    'private history resets for a new agreement, retries and refetches after account changes',
    (tester) async {
      final history = _History();
      final contract = ValueNotifier('first');
      addTearDown(contract.dispose);
      final container = ProviderContainer(
        overrides: [
          connectedAccountsEnabledProvider.overrideWithValue(true),
          connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
          contractReviewRepositoryProvider.overrideWithValue(history),
        ],
      );
      addTearDown(container.dispose);
      final session = container.read(authControllerProvider.notifier);
      Future<void> signIn(String id) async {
        await session.signIn(id, 'synthetic', role: UserRole.tenant);
      }

      await signIn('tenant');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.build(const Locale('en')),
            localizationsDelegates: const [AppLocalizations.delegate],
            home: ValueListenableBuilder(
              valueListenable: contract,
              builder: (_, id, _) => PropertyHistoryScreen(contractId: id),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Move-in inspection acknowledged'), findsOneWidget);
      contract.value = 'second';
      await tester.pumpAndSettle();
      expect(find.text('Move-in inspection acknowledged'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Repair completed'), findsOneWidget);
      session.logOut();
      await tester.pumpAndSettle();
      expect(find.text('Repair completed'), findsNothing);
      await signIn('unrelated');
      await tester.pumpAndSettle();
      expect(find.text('Repair completed'), findsNothing);
      expect(history.calls, ['first', 'second', 'second']);
      await signIn('tenant');
      await tester.pumpAndSettle();
      expect(history.calls, ['first', 'second', 'second', 'second']);
      expect(find.text('Repair completed'), findsOneWidget);
    },
  );
  for (final unauthorized in [true, false]) {
    test(
      'previous actor response cannot reach or clear a later session (401 = $unauthorized)',
      () async {
        final container = ProviderContainer(
          overrides: [
            connectedAccountsEnabledProvider.overrideWithValue(true),
            connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
          ],
        );
        addTearDown(container.dispose);
        final session = container.read(authControllerProvider.notifier);
        await session.signIn('tenant', 'synthetic', role: UserRole.tenant);
        final pending = Completer<String>();
        final request = session.authenticated((_) => pending.future);
        session.logOut();
        await session.signIn('next', 'synthetic', role: UserRole.tenant);
        final result = expectLater(
          request,
          throwsA(
            isA<ConnectedApiException>().having((e) => e.status, 'status', 401),
          ),
        );
        if (unauthorized) {
          pending.completeError(const ConnectedApiException(401));
        } else {
          pending.complete('private response');
        }
        await result;
        expect(container.read(authControllerProvider).id, 'next');
        expect(await session.authenticated((_) async => 'next'), 'next');
      },
    );
  }
}
