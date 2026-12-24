import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart' show ltr;
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../auth/connected_account_screen.dart';
import 'contract_revision_editor.dart';
import 'simulated_signing_panel.dart' show simulatedSigningEnabled;

class LeaseRenewalPanel extends ConsumerStatefulWidget {
  const LeaseRenewalPanel({
    super.key,
    required this.contract,
    required this.actor,
  });

  final RentalContract contract;
  final String actor;

  @override
  ConsumerState<LeaseRenewalPanel> createState() => _LeaseRenewalPanelState();
}

class _LeaseRenewalPanelState extends ConsumerState<LeaseRenewalPanel> {
  LeaseRenewalState? _state;
  String? _error;
  bool _busy = false;
  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? proposal, bool agree = false}) async {
    if (_busy || !_sameActor) return;
    setState(() {
      _busy = true;
      _error = null;
      _state = null;
    });
    try {
      final account = ref.read(connectedAccountProvider.notifier);
      final repository = ref.read(contractReviewRepositoryProvider);
      final id = widget.contract.id;
      if (proposal != null) {
        await account.runAuthenticated(
          () => repository.respondToRenewal(id, proposal, agree),
        );
      }
      if (!mounted || !_sameActor) return;
      final state = await account.runAuthenticated(
        () => repository.renewal(id),
      );
      if (mounted && _sameActor) setState(() => _state = state);
    } on Exception catch (error) {
      if (mounted && _sameActor) {
        setState(
          () => _error = error is ConnectedApiException && error.status == 409
              ? 'contractReviewConflict'
              : 'inboxLoadFailed',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _prepare(String proposal) async {
    if (_busy || !_sameActor) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(contractReviewRepositoryProvider);
      final id = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.prepareSimulatedRenewal(widget.contract.id, proposal),
          );
      if (mounted && _sameActor) {
        await context.push(
          '/browse/account/contracts/${Uri.encodeComponent(id)}',
        );
      }
    } on Exception {
      if (mounted && _sameActor) {
        setState(() => _error = 'simulatedRenewalUnavailable');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openEditor() async {
    if (_busy) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContractRevisionEditor.renewal(
          contract: widget.contract,
          actor: widget.actor,
        ),
      ),
    );
    if (mounted && changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return const SizedBox.shrink();
    }
    final state = _state;
    final proposal = state?.proposal;
    final dates = MaterialLocalizations.of(context);
    if (!_busy &&
        _error == null &&
        proposal == null &&
        state?.canPropose != true) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t('leaseRenewalTitle'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(context.t('leaseRenewalNotice')),
            if (_busy) const LinearProgressIndicator(),
            if (_error case final String error) ...[
              Text(context.t(error)),
              TextButton(onPressed: _load, child: Text(context.t('retry'))),
            ],
            if (proposal != null) ...[
              Text(context.t('leaseRenewal_${proposal.status}')),
              if (simulatedSigningEnabled && proposal.status == 'agreed')
                OutlinedButton(
                  onPressed: _busy ? null : () => _prepare(proposal.id),
                  child: Text(context.t('simulatedPrepareRenewal')),
                ),
              Text(
                context.t('publicRentPrice', {
                  'amount': ltr(proposal.monthlyRent),
                }),
              ),
              Text(
                context.t('startsOn', {
                  'date': dates.formatShortDate(proposal.startsOn),
                }),
              ),
              Text(
                context.t('offerEndsOn', {
                  'date': dates.formatShortDate(proposal.endsOn),
                }),
              ),
              if (state!.canRespond)
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _load(proposal: proposal.id, agree: true),
                      child: Text(context.t('leaseRenewalAgree')),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _load(proposal: proposal.id),
                      child: Text(context.t('leaseRenewalDecline')),
                    ),
                  ],
                ),
            ],
            if (state?.canPropose == true)
              OutlinedButton(
                onPressed: _busy ? null : _openEditor,
                child: Text(context.t('leaseRenewalPropose')),
              ),
            if (state != null)
              TextButton(
                onPressed: _busy ? null : _load,
                child: Text(context.t('contractRefresh')),
              ),
          ],
        ),
      ),
    );
  }
}
