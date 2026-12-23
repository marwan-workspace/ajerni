import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../core/widgets/common_widgets.dart' show ltr;
import '../../data/repositories/tenancy_repository.dart';

class SimulatedRentReceiptPanel extends StatelessWidget {
  const SimulatedRentReceiptPanel({super.key, required this.charge});

  final TenancyItem charge;

  @override
  Widget build(BuildContext context) {
    final payment = charge.events
        .where((event) => event.label == 'payment_simulated')
        .firstOrNull;
    final reconciliation = charge.events
        .where((event) => event.label == 'reconciled')
        .firstOrNull;
    final amount = charge.rent;
    final due = charge.due;
    final reference = reconciliation?.id;
    if (charge.status != 'reconciled' ||
        payment == null ||
        reconciliation == null ||
        reference == null ||
        amount == null ||
        due == null) {
      return const SizedBox.shrink();
    }

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      title: Text(context.t('rentReceiptTitle')),
      children: [
        Text(context.t('tenancySimulation')),
        if (payment.paymentMethod == 'cliq_demo')
          Text(context.t('rentReceiptCliqSimulation')),
        SelectableText(
          context.t('rentReceiptReference', {'id': ltr(reference)}),
        ),
        Text(context.t('rentReceiptAmount', {'amount': ltr(amount)})),
        Text(
          context.t('tenancyDue', {
            'date': MaterialLocalizations.of(context).formatShortDate(due),
          }),
        ),
        Text(
          context.t('rentReceiptPayment', {
            'time': formatConnectedLocalTime(context, payment.time),
          }),
        ),
        Text(
          context.t('rentReceiptReconciled', {
            'time': formatConnectedLocalTime(context, reconciliation.time),
          }),
        ),
      ],
    );
  }
}
