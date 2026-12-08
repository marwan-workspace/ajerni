import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/tenancy_repository.dart';
import 'package:ajerni_app/src/features/rentals/simulated_rent_receipt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TenancyItem _charge(String status, {required bool reconciled}) =>
    TenancyItem.fromJson({
      'id': 'charge',
      'contractId': 'agreement',
      'status': status,
      'dueOn': '2026-12-10',
      'amount': {'amount': '350.250', 'currency': 'JOD'},
      'mode': 'simulated',
      'events': [
        {
          'id': 'payment-reference',
          'action': 'payment_simulated',
          'paymentMethod': 'cliq_demo',
          'createdAt': '2026-12-08T10:00:00Z',
        },
        if (reconciled)
          {
            'id': 'receipt-reference',
            'action': 'reconciled',
            'createdAt': '2026-12-08T11:00:00Z',
          },
      ],
    });

void main() {
  testWidgets('shows the exact reference and JOD only after reconciliation', (
    tester,
  ) async {
    Future<void> open(TenancyItem charge) => tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: Scaffold(body: SimulatedRentReceiptPanel(charge: charge)),
      ),
    );
    await open(_charge('payment_simulated', reconciled: false));
    await tester.pumpAndSettle();
    expect(find.text('Simulated rent receipt'), findsNothing);

    await open(_charge('reconciled', reconciled: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simulated rent receipt'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('receipt-reference', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('350.250'), findsOneWidget);
    expect(find.text('CliQ demo payment'), findsOneWidget);
    expect(find.text('Simulation only. No money moves.'), findsOneWidget);
  });
}
