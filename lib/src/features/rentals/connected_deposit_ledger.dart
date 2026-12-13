import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/deposit_ledger_repository.dart';
import '../../data/repositories/owner_listings_repository.dart';
import '../auth/connected_account_screen.dart';
import 'simulated_deposit_receipt.dart';
import 'tenancy_forms.dart';

class ConnectedDepositLedger extends ConsumerStatefulWidget {
  const ConnectedDepositLedger({
    super.key,
    required this.contractId,
    required this.actor,
  });

  final String contractId;
  final String actor;

  @override
  ConsumerState<ConnectedDepositLedger> createState() => _LedgerState();
}

class _LedgerState extends ConsumerState<ConnectedDepositLedger> {
  DepositLedger? _ledger;
  final _events = <DepositEvent>[];
  int? _before;
  Object? _error;
  bool _busy = false;

  bool get _isActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;

  void _setPage(DepositLedger ledger, {required bool append}) {
    if (!append) {
      _ledger = ledger;
      _events.clear();
    }
    _events.addAll(ledger.events);
    _before = ledger.nextBefore;
    _error = null;
  }

  Future<void> _read({bool append = false}) async {
    if (_busy || !_isActor || (append && _before == null)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(depositLedgerRepositoryProvider);
      final page = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.read(
              widget.contractId,
              before: append ? _before : null,
            ),
          );
      if (!mounted || !_isActor) return;
      setState(() => _setPage(page, append: append));
    } catch (error) {
      if (!mounted || !_isActor) return;
      setState(() {
        _error = error;
        if (error is ConnectedApiException &&
            [401, 403, 404].contains(error.status)) {
          _ledger = null;
          _events.clear();
          _before = null;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(DepositLedger ledger, DepositAction action) async {
    final result = await showDialog<DepositLedger>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DepositActionDialog(
        contractId: widget.contractId,
        actor: widget.actor,
        ledger: ledger,
        action: action,
      ),
    );
    if (!mounted || !_isActor) return;
    if (result == null) {
      await _read();
    } else {
      setState(() => _setPage(result, append: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return const SizedBox.shrink();
    }
    final ledger = _ledger;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: Text(context.t('depositTitle')),
      onExpansionChanged: (expanded) {
        if (expanded) _read();
      },
      children: [
        Text(context.t('depositSimulation')),
        if (ledger != null) ...[
          const SizedBox(height: 8),
          Text(
            context.t('depositState_${ledger.state}'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          _Amounts(ledger.amount, ledger.returned),
          SimulatedDepositReceipt(ledger: ledger),
          Wrap(
            spacing: 8,
            children: [
              for (final action in ledger.actions)
                OutlinedButton(
                  onPressed: _busy || _error != null
                      ? null
                      : () => _edit(ledger, action),
                  child: Text(context.t('depositAction_${action.apiValue}')),
                ),
            ],
          ),
          for (final event in _events)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('depositAction_${event.action.apiValue}')),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('depositActor_${event.actor}')),
                  Text(formatConnectedLocalTime(context, event.time)),
                  _Amounts(event.amount, event.returned),
                  if (event.note case final String note) Text(note),
                ],
              ),
            ),
          if (_before != null)
            TextButton(
              onPressed: _busy ? null : () => _read(append: true),
              child: Text(context.t('publicLoadMore')),
            ),
        ],
        if (_busy) const LinearProgressIndicator(),
        if (_error case final Object error)
          Text(context.t(tenancyError(error))),
        TextButton(
          onPressed: _busy ? null : _read,
          child: Text(context.t('inspectionReviewRefresh')),
        ),
      ],
    );
  }
}

class _Amounts extends StatelessWidget {
  const _Amounts(this.deposit, this.returned);

  final String? deposit;
  final String? returned;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (deposit case final String amount)
        Text('${context.t('depositAmount')} $amount JOD'),
      if (returned case final String amount)
        Text('${context.t('depositReturnAmount')} $amount JOD'),
    ],
  );
}

class _DepositActionDialog extends ConsumerStatefulWidget {
  const _DepositActionDialog({
    required this.contractId,
    required this.actor,
    required this.ledger,
    required this.action,
  });

  final String contractId;
  final String actor;
  final DepositLedger ledger;
  final DepositAction action;

  @override
  ConsumerState<_DepositActionDialog> createState() => _DepositActionState();
}

class _DepositActionState extends ConsumerState<_DepositActionDialog> {
  static final _money = RegExp(r'^(?:0|[1-9]\d{0,9})(?:\.\d{1,3})?$');
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DepositCommand? _pending;
  Object? _error;
  bool _busy = false;

  bool get _stale =>
      _error is ConnectedApiException &&
      (_error as ConnectedApiException).status == 409;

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
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    final action = widget.action;
    final amount = OwnerDraft.normalizePrice(_amount.text);
    final note = _note.text.trim();
    if (action.takesAmount && !_money.hasMatch(amount)) {
      setState(() => _error = const ConnectedApiException(400));
      return;
    }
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
      final repository = ref.read(depositLedgerRepositoryProvider);
      final ledger = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.record(widget.contractId, command),
          );
      if (mounted &&
          ref.read(connectedAccountProvider)?.profile?.id == widget.actor) {
        Navigator.pop(context, ledger);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final permitted =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    final action = widget.action;
    final ledger = widget.ledger;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(context.t('depositAction_${action.apiValue}')),
        content: permitted
            ? SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('depositSimulation')),
                    _Amounts(ledger.amount, ledger.returned),
                    SimulatedDepositReceipt(ledger: ledger),
                    if (action.takesAmount)
                      TextField(
                        controller: _amount,
                        enabled: !_busy && !_stale,
                        onChanged: _changed,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: context.t(
                            action == DepositAction.proposeHold
                                ? 'depositAmount'
                                : 'depositReturnAmount',
                          ),
                        ),
                      ),
                    if (action.isDispute ||
                        action == DepositAction.proposeSettlement)
                      TextField(
                        controller: _note,
                        enabled: !_busy && !_stale,
                        onChanged: _changed,
                        maxLines: 3,
                        maxLength: 500,
                        decoration: InputDecoration(
                          labelText: context.t(
                            action.isDispute
                                ? 'depositReasonRequired'
                                : 'depositDeductionReason',
                          ),
                        ),
                      ),
                    if (_busy) const LinearProgressIndicator(),
                    if (_error case final Object error)
                      Text(
                        context.t(
                          _stale ? 'depositStale' : tenancyError(error),
                        ),
                      ),
                  ],
                ),
              )
            : Text(context.t('connectedSignIn')),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(
              context.t(_stale ? 'inspectionReviewRefresh' : 'cancel'),
            ),
          ),
          if (permitted && !_stale)
            FilledButton(
              onPressed:
                  _busy || (action.isDispute && _note.text.trim().isEmpty)
                  ? null
                  : _submit,
              child: Text(context.t('save')),
            ),
        ],
      ),
    );
  }
}
