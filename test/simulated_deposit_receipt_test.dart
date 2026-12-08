import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/deposit_ledger_repository.dart';
import 'package:ajerni_app/src/features/rentals/simulated_deposit_receipt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DepositLedger _ledger({
  required String state,
  required String action,
  required String returned,
  String? eventId = 'settlement-ref',
}) => DepositLedger.fromJson('fixture-rental', {
  'contractId': 'fixture-rental',
  'mode': 'simulated',
  'currency': 'JOD',
  'state': state,
  'latestEventId': 'settlement-ref',
  'amountJod': '345.126',
  'returnJod': returned,
  'actions': [],
  'events': [
    {
      'id': eventId,
      'action': action,
      'actor': 'tenant',
      'amountJod': '345.126',
      'returnJod': returned,
      'createdAt': '2026-12-08T10:00:00Z',
    },
  ],
  'nextBefore': null,
});

void main() {
  testWidgets(
    'requires the confirmed event and displays exact settlement fils',
    (tester) async {
      Future<void> open(DepositLedger ledger) => tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(body: SimulatedDepositReceipt(ledger: ledger)),
        ),
      );
      final receipt = find.text('Simulated deposit receipt');
      await open(
        _ledger(
          state: 'settlement_pending',
          action: 'propose_settlement',
          returned: '340.005',
        ),
      );
      expect(receipt, findsNothing);
      await open(
        _ledger(
          state: 'deducted',
          action: 'confirm_settlement',
          returned: '340.005',
          eventId: 'old-ref',
        ),
      );
      expect(receipt, findsNothing);

      await open(
        _ledger(
          state: 'deducted',
          action: 'confirm_settlement',
          returned: '340.005',
        ),
      );
      await tester.tap(receipt);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('settlement-ref', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('345.126'), findsOneWidget);
      expect(find.textContaining('340.005'), findsOneWidget);
      expect(find.textContaining('5.121'), findsOneWidget);
      expect(find.text('Simulation only. No money moves.'), findsOneWidget);

      await open(
        _ledger(
          state: 'returned',
          action: 'confirm_settlement',
          returned: '345.126',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('0.000'), findsOneWidget);
    },
  );
}
