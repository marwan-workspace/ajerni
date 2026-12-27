import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/localized_numbers.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/live_refresh.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/deposit_ledger_repository.dart';
import '../../data/repositories/jod.dart';
import 'tenancy_form_screen.dart' show tenancyErrorKey;

/// The simulated security deposit: proposed, confirmed or disputed by both
/// sides, then settled at the end. No money moves.
class DepositCard extends ConsumerStatefulWidget {
  final String contractId;
  const DepositCard({super.key, required this.contractId});

  @override
  ConsumerState<DepositCard> createState() => _DepositCardState();
}

class _DepositCardState extends ConsumerState<DepositCard> {
  DepositLedger? _ledger;
  final _events = <DepositEvent>[];
  int? _before;
  String? _error;
  bool _busy = false;

  Future<void> _load({bool more = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await ref.connected(
        () => ref.read(depositLedgerRepositoryProvider).read(widget.contractId, before: more ? _before : null),
      );
      if (mounted) _show(page, more: more);
    } catch (error) {
      if (mounted) setState(() => _error = tenancyErrorKey(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    final shown = _ledger;
    if (_busy || shown == null) return;
    final latest = await ref.connected(() => ref.read(depositLedgerRepositoryProvider).read(widget.contractId));
    if (mounted && !_busy && _ledger == shown && latest.latestEventId != shown.latestEventId) _show(latest);
  }

  void _show(DepositLedger ledger, {bool more = false}) => setState(() {
    if (!more) {
      _ledger = ledger;
      _events.clear();
    }
    _events.addAll(ledger.events);
    _before = ledger.nextBefore;
  });

  Future<void> _act(DepositLedger ledger, DepositAction action) async {
    final updated = await showDialog<DepositLedger>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DepositDialog(contractId: widget.contractId, ledger: ledger, action: action),
    );
    if (!mounted) return;
    if (updated != null) {
      _show(updated);
    } else {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ledger = _ledger;
    return LiveRefresh(onCheck: _check, child: ExpandableCard(
      icon: Icons.savings_outlined,
      title: context.t('depositTitle'),
      onExpansionChanged: (open) {
        if (open && _ledger == null) _load();
      },
      children: [
        Text(context.t('depositSimulation'), style: context.type.small),
        if (ledger != null) ...[
          const SizedBox(height: 10),
          Text(context.t('depositState_${ledger.state}'), style: context.type.cardTitleMedium),
          if (ledger.amount != null)
            KeyValueRow(
              label: context.t('depositAmount'),
              value: formatJod(context, ledger.amount!),
              showDivider: ledger.returned != null,
            ),
          if (ledger.returned != null)
            KeyValueRow(
              label: context.t('depositReturnAmount'),
              value: formatJod(context, ledger.returned!),
              showDivider: false,
            ),
          _DepositReceipt(ledger: ledger),
          for (final action in ledger.actions)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SecondaryButton(
                label: context.t('depositAction_${action.apiValue}'),
                onPressed: _busy ? null : () => _act(ledger, action),
              ),
            ),
          if (_events.isNotEmpty) const SizedBox(height: 14),
          for (final event in _events)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('depositAction_${event.action.apiValue}'), style: context.type.cardTitleMedium),
                  Text(
                    [
                      '${context.t('depositActor_${event.actor}')} · ${formatMoment(context, event.time)}',
                      ?event.note,
                    ].join('\n'),
                    style: context.type.small,
                  ),
                ],
              ),
            ),
          if (_before != null)
            TextLinkButton(label: context.t('loadMore'), onPressed: _busy ? null : () => _load(more: true)),
        ],
        if (_busy) const BusyBar(),
        if (_error != null) ...[
          ErrorNote(_error!),
          TextLinkButton(label: context.t('refresh'), onPressed: _busy ? null : _load),
        ],
      ],
    ));
  }
}

/// What was held, returned and deducted, once both sides confirmed it.
class _DepositReceipt extends StatelessWidget {
  final DepositLedger ledger;
  const _DepositReceipt({required this.ledger});

  static String _jod(int fils) => '${fils ~/ 1000}.${(fils % 1000).toString().padLeft(3, '0')}';

  @override
  Widget build(BuildContext context) {
    final latest = ledger.events.firstOrNull;
    final held = parseJodFils(latest?.amount ?? '');
    final returned = parseJodFils(latest?.returned ?? '');
    if (latest == null ||
        latest.action != DepositAction.confirmSettlement ||
        latest.id == null ||
        latest.id != ledger.latestEventId ||
        held == null ||
        returned == null ||
        returned > held) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text(context.t('depositReceiptTitle'), style: context.type.cardTitleMedium),
        for (final line in [
          context.t('depositReceiptHeld', {'amount': ltr(_jod(held))}),
          context.t('depositReceiptReturned', {'amount': ltr(_jod(returned))}),
          context.t('depositReceiptDeducted', {'amount': ltr(_jod(held - returned))}),
          context.t('depositReceiptConfirmed', {'time': formatMoment(context, latest.time)}),
        ])
          Text(line, style: context.type.small),
        SelectableText(context.t('rentReceiptReference', {'id': ltr(latest.id!)}), style: context.type.small),
      ],
    );
  }
}

class _DepositDialog extends ConsumerStatefulWidget {
  final String contractId;
  final DepositLedger ledger;
  final DepositAction action;
  const _DepositDialog({required this.contractId, required this.ledger, required this.action});

  @override
  ConsumerState<_DepositDialog> createState() => _DepositDialogState();
}

class _DepositDialogState extends ConsumerState<_DepositDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DepositCommand? _pending;
  String? _error;
  bool _busy = false;
  bool _stale = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _changed(String _) => setState(() {
    _pending = null;
    _error = null;
  });

  Future<void> _submit() async {
    final action = widget.action;
    final amount = normalizeDecimalInput(_amount.text);
    if (action.takesAmount && parseJodFils(amount) == null) {
      setState(() => _error = 'tenancyInvalid');
      return;
    }
    final note = _note.text.trim();
    final command = _pending ??= DepositCommand(
      action,
      widget.ledger.latestEventId,
      action.takesAmount ? amount : null,
      note.isEmpty ? null : note,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ledger = await ref.connected(
        () => ref.read(depositLedgerRepositoryProvider).record(widget.contractId, command),
      );
      if (mounted) Navigator.pop(context, ledger);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _stale = error is ConnectedApiException && error.status == 409;
          _error = _stale ? 'depositStale' : tenancyErrorKey(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    final locked = _busy || _stale;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(context.t('depositAction_${action.apiValue}')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.t('depositSimulation')),
            const SizedBox(height: 14),
            if (action.takesAmount)
              TextField(
                controller: _amount,
                enabled: !locked,
                onChanged: _changed,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: context.t(action == DepositAction.proposeHold ? 'depositAmount' : 'depositReturnAmount'),
                  suffixText: context.t('unitJod'),
                ),
              ),
            if (action.isDispute || action == DepositAction.proposeSettlement) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _note,
                enabled: !locked,
                onChanged: _changed,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  hintText: context.t(action.isDispute ? 'depositReasonRequired' : 'depositDeductionReason'),
                ),
              ),
            ],
            if (_busy) const BusyBar(),
            if (_error != null) ...[const SizedBox(height: 10), ErrorNote(_error!)],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(context.t(_stale ? 'refresh' : 'cancel')),
          ),
          if (!_stale)
            FilledButton(
              onPressed: _busy || (action.isDispute && _note.text.trim().isEmpty) ? null : _submit,
              child: Text(context.t('save')),
            ),
        ],
      ),
    );
  }
}
