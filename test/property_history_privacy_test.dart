import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/contract/property_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Session extends ConnectedAccountController {
  @override
  ConnectedAccount build() => profile('tenant');

  ConnectedAccount profile(String id) =>
      ConnectedAccount(ConnectedProfile(id, 'Synthetic user', 'tenant', false));

  void switchTo(String id) => state = profile(id);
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
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedAccountProvider.overrideWith(_Session.new),
            contractReviewRepositoryProvider.overrideWithValue(history),
          ],
          child: MaterialApp(
            theme: AppTheme.build(const Locale('en')),
            localizationsDelegates: const [AppLocalizations.delegate],
            home: ValueListenableBuilder(
              valueListenable: contract,
              builder: (_, id, _) =>
                  PropertyHistoryScreen(contractId: id, actor: 'tenant'),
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
      final session =
          ProviderScope.containerOf(
                tester.element(find.byType(PropertyHistoryScreen)),
                listen: false,
              ).read(connectedAccountProvider.notifier)
              as _Session;
      session.switchTo('unrelated');
      await tester.pumpAndSettle();
      expect(find.text('Repair completed'), findsNothing);
      expect(history.calls, ['first', 'second', 'second']);
      session.switchTo('tenant');
      await tester.pumpAndSettle();
      expect(history.calls, ['first', 'second', 'second', 'second']);
      expect(find.text('Repair completed'), findsOneWidget);
    },
  );
}
