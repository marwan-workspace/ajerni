import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/rental_offers_repository.dart';
import '../auth/connected_account_screen.dart';

class ContractRevisionEditor extends ConsumerStatefulWidget {
  const ContractRevisionEditor({
    super.key,
    required this.id,
    required ContractVersion this.version,
    required this.actor,
  }) : renewal = null;

  ContractRevisionEditor.renewal({
    super.key,
    required RentalContract contract,
    required this.actor,
  }) : id = contract.id,
       version = null,
       renewal = contract;

  final String id;
  final ContractVersion? version;
  final RentalContract? renewal;
  final String actor;

  @override
  ConsumerState<ContractRevisionEditor> createState() =>
      _ContractRevisionEditorState();
}

class _ContractRevisionEditorState
    extends ConsumerState<ContractRevisionEditor> {
  late final TextEditingController _rent = TextEditingController(
    text: widget.version?.monthlyRent ?? widget.renewal?.monthlyRent,
  );
  DateTime get _renewalMin {
    final end = widget.renewal!.endsOn!;
    return DateTime(end.year, end.month, end.day + 1);
  }

  late DateTime _start = widget.version?.startsOn ?? _renewalMin;
  late DateTime? _end = widget.version?.endsOn;
  String? _commandKey;
  String? _error;
  bool _busy = false;
  bool _stale = false;

  @override
  void dispose() {
    _rent.dispose();
    super.dispose();
  }

  Future<void> _pick(bool startsOn) async {
    final date = await showDatePicker(
      context: context,
      initialDate: startsOn ? _start : _end ?? _start,
      firstDate: widget.renewal == null ? DateTime(1) : _renewalMin,
      lastDate: DateTime(9999, 12, 31),
    );
    if (mounted && date != null) {
      setState(() {
        if (startsOn) {
          _start = date;
        } else {
          _end = date;
        }
      });
    }
  }

  Future<void> _propose() async {
    if (_busy ||
        _stale ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    final terms = RentalOfferTerms(
      monthlyRent: _rent.text,
      startsOn: _start,
      endsOn: _end,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final key = _commandKey ??= newConnectedCommandKey();
      await ref.read(connectedAccountProvider.notifier).runAuthenticated(
        () async {
          final repository = ref.read(contractReviewRepositoryProvider);
          if (widget.renewal case final RentalContract contract) {
            await repository.proposeRenewal(
              widget.id,
              contract.endsOn!,
              terms,
              key,
            );
          } else {
            await repository.propose(widget.id, widget.version!.id, terms, key);
          }
        },
      );
      if (mounted) Navigator.pop(context, true);
    } on Exception catch (error) {
      if (!mounted) return;
      if (error is FormatException ||
          error is ConnectedApiException && error.status == 400) {
        _commandKey = null;
        _error = 'contractRevisionInvalid';
      } else if (error is ConnectedApiException && error.status == 409) {
        _stale = true;
        _error = 'contractReviewConflict';
      } else {
        // An uncertain outcome is retried with the original key and terms.
        _error = 'connectedAccountError';
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sameActor =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    final editable = !_busy && !_stale && _commandKey == null;
    final dates = MaterialLocalizations.of(context);
    final submit = widget.renewal == null
        ? 'contractProposeRevision'
        : 'leaseRenewalPropose';
    return Scaffold(
      appBar: AppBar(title: Text(context.t(submit))),
      body: !sameActor
          ? Center(child: Text(context.t('contractSignIn')))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (widget.version case final ContractVersion version) ...[
                  Text(context.t('contractNewVersionNotice')),
                  const SizedBox(height: 12),
                  Text(
                    context.t('contractRevisionFrom', {
                      'version': version.number,
                    }),
                  ),
                ] else
                  Text(context.t('leaseRenewalNotice')),
                const SizedBox(height: 12),
                TextField(
                  controller: _rent,
                  enabled: editable,
                  maxLength: 14,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.t('priceLabelField'),
                  ),
                ),
                ListTile(
                  title: Text(context.t('moveInDate')),
                  subtitle: Text(dates.formatShortDate(_start)),
                  onTap: editable ? () => _pick(true) : null,
                ),
                ListTile(
                  title: Text(
                    context.t(
                      widget.renewal == null
                          ? 'offerEndOptional'
                          : 'leaseRenewalEnd',
                    ),
                  ),
                  subtitle: _end == null
                      ? null
                      : Text(dates.formatShortDate(_end!)),
                  onTap: editable ? () => _pick(false) : null,
                  trailing: _end == null || widget.renewal != null
                      ? null
                      : IconButton(
                          tooltip: context.t('contractClearEnd'),
                          onPressed: editable
                              ? () => setState(() {
                                  _end = null;
                                })
                              : null,
                          icon: const Icon(Icons.clear),
                        ),
                ),
                if (_error case final String error) Text(context.t(error)),
                if (_busy) const LinearProgressIndicator(),
                if (_stale)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(context.t('contractRefresh')),
                  )
                else
                  FilledButton(
                    onPressed: _busy ? null : _propose,
                    child: Text(
                      context.t(_commandKey == null ? submit : 'retry'),
                    ),
                  ),
              ],
            ),
    );
  }
}
