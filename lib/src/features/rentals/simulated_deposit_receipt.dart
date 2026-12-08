import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../core/widgets/common_widgets.dart' show ltr;
import '../../data/repositories/deposit_ledger_repository.dart';

class SimulatedDepositReceipt extends StatelessWidget {
  const SimulatedDepositReceipt({super.key, required this.ledger});

  final DepositLedger ledger;

  static final _decimalJod = RegExp(r'^[0-9]{1,10}\.[0-9]{3}$');

  static int? _fils(String? amount) {
    if (amount == null || !_decimalJod.hasMatch(amount)) return null;
    return int.parse(amount.replaceFirst('.', ''));
  }

  static String _jod(int fils) =>
      '${fils ~/ 1000}.${(fils % 1000).toString().padLeft(3, '0')}';

  @override
  Widget build(BuildContext context) {
    final latest = ledger.events.firstOrNull;
    final reference = ledger.latestEventId;
    final held = _fils(latest?.amount);
    final returned = _fils(latest?.returned);
    if (latest == null ||
        latest.action != DepositAction.confirmSettlement ||
        reference == null ||
        reference != latest.id ||
        held == null ||
        returned == null ||
        held <= 0 ||
        returned > held ||
        ledger.state != (returned == held ? 'returned' : 'deducted')) {
      return const SizedBox.shrink();
    }

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      title: Text(context.t('depositReceiptTitle')),
      children: [
        Text(context.t('tenancySimulation')),
        SelectableText(
          context.t('rentReceiptReference', {'id': ltr(reference)}),
        ),
        Text(context.t('depositReceiptHeld', {'amount': ltr(_jod(held))})),
        Text(
          context.t('depositReceiptReturned', {'amount': ltr(_jod(returned))}),
        ),
        Text(
          context.t('depositReceiptDeducted', {
            'amount': ltr(_jod(held - returned)),
          }),
        ),
        Text(
          context.t('depositReceiptConfirmed', {
            'time': formatConnectedLocalTime(context, latest.time),
          }),
        ),
      ],
    );
  }
}
