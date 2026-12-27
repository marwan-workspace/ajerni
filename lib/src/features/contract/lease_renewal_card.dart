import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/rental_journey_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/lease_terms_fields.dart';
import '../../core/widgets/live_refresh.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import 'contract_actions.dart';
import 'contract_screen.dart' show LeaseTermsPage;

/// Either side proposes new dates and rent before the lease ends; the other
/// side agrees or declines. An agreed renewal opens as a new draft contract.
class LeaseRenewalCard extends ConsumerStatefulWidget {
  final RentalContract contract;
  const LeaseRenewalCard({super.key, required this.contract});

  @override
  ConsumerState<LeaseRenewalCard> createState() => _LeaseRenewalCardState();
}

class _LeaseRenewalCardState extends ConsumerState<LeaseRenewalCard> {
  LeaseRenewalState? _state;
  String? _error;
  bool _busy = false;

  ContractReviewRepository get _repository => ref.read(contractReviewRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _run(() async {}, 'inboxLoadFailed');
  }

  /// Does one thing, then reads the latest renewal state again.
  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.connected(action);
    } catch (error) {
      _error = error is ConnectedApiException && error.status == 409 ? 'contractReviewConflict' : failure;
    }
    try {
      final state = await ref.connected(() => _repository.renewal(widget.contract.id));
      if (mounted) setState(() => _state = state);
    } catch (_) {
      _error ??= 'inboxLoadFailed';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    if (_busy) return;
    final state = await ref.connected(() => _repository.renewal(widget.contract.id));
    if (mounted && !_busy) setState(() => _state = state);
  }

  Future<void> _propose() async {
    final contract = widget.contract;
    final end = contract.endsOn!;
    final first = DateTime(end.year, end.month, end.day + 1);
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LeaseTermsPage(
          title: context.t('leaseRenewalTitle'),
          heroTitle: context.t('leaseRenewalPropose'),
          subtitle: context.t('leaseRenewalNotice'),
          rent: contract.monthlyRent ?? '',
          start: first,
          end: leaseEnd(first, leaseMonths(contract.startsOn, end) ?? 12),
          firstStart: first,
          onSubmit: (terms, key) => _repository.proposeRenewal(contract.id, end, terms, key),
        ),
      ),
    );
    if (sent == true && mounted) await _run(() async {}, 'inboxLoadFailed');
  }

  Future<void> _prepare(String proposal) => _run(() async {
    final id = await _repository.prepareSimulatedRenewal(widget.contract.id, proposal);
    ref.invalidate(rentalContractsProvider);
    if (mounted) context.push('/contracts/$id');
  }, 'simulatedRenewalUnavailable');

  @override
  Widget build(BuildContext context) => LiveRefresh(onCheck: _check, child: _card(context));

  Widget _card(BuildContext context) {
    final state = _state;
    final proposal = state?.proposal;
    if (!_busy && _error == null && proposal == null && state?.canPropose != true) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(context.t('leaseRenewalTitle'), style: context.type.cardTitleMedium)),
                if (proposal != null)
                  StatusBadge(
                    context.t('leaseRenewal_${proposal.status}'),
                    tone: switch (proposal.status) {
                      'agreed' => StatusTone.good,
                      'declined' => StatusTone.bad,
                      _ => StatusTone.waiting,
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(context.t('leaseRenewalNotice'), style: context.type.small),
            if (_busy) const BusyBar(),
            if (_error != null) ...[
              const SizedBox(height: 8),
              ErrorNote(_error!),
              TextLinkButton(label: context.t('retry'), onPressed: () => _run(() async {}, 'inboxLoadFailed')),
            ],
            if (proposal != null) ...[
              const SizedBox(height: 6),
              KeyValueRow(label: context.t('monthlyRent'), value: formatJod(context, proposal.monthlyRent)),
              KeyValueRow(label: context.t('startsLabel'), value: formatDay(context, proposal.startsOn)),
              KeyValueRow(
                label: context.t('endsLabel'),
                value: formatDay(context, proposal.endsOn),
                showDivider: false,
              ),
              if (state!.canRespond)
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: context.t('leaseRenewalDecline'),
                        onPressed: _busy
                            ? null
                            : () => _run(
                                () => _repository.respondToRenewal(widget.contract.id, proposal.id, false),
                                'connectedAccountError',
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(
                        label: context.t('leaseRenewalAgree'),
                        onPressed: _busy
                            ? null
                            : () => _run(
                                () => _repository.respondToRenewal(widget.contract.id, proposal.id, true),
                                'connectedAccountError',
                              ),
                      ),
                    ),
                  ],
                ),
              if (simulatedSigningEnabled && proposal.status == 'agreed')
                SecondaryButton(
                  label: context.t('simulatedPrepareRenewal'),
                  onPressed: _busy ? null : () => _prepare(proposal.id),
                ),
            ],
            if (state?.canPropose == true) ...[
              const SizedBox(height: 12),
              SecondaryButton(label: context.t('leaseRenewalPropose'), onPressed: _busy ? null : _propose),
            ],
          ],
        ),
      ),
    );
  }
}
