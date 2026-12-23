import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/tenancy_repository.dart';
import '../auth/connected_account_screen.dart';
import '../rentals/connected_tenancy_screen.dart';
import 'agreement_preview_panel.dart';
import 'contract_revision_editor.dart';
import 'simulated_signing_panel.dart';
import 'lease_renewal_panel.dart';
import 'property_history_screen.dart';

String _path(String id) =>
    '/browse/account/contracts/${Uri.encodeComponent(id)}';
String _label(Object error) => switch (error) {
  ConnectedApiException(status: 403) ||
  ConnectedApiException(status: 404) => 'contractUnavailable',
  ConnectedApiException(status: 409) => 'contractReviewConflict',
  _ => 'inboxLoadFailed',
};

extension on WidgetRef {
  Future<T> _contracts<T>(
    Future<T> Function(ContractReviewRepository) action,
  ) => read(
    connectedAccountProvider.notifier,
  ).runAuthenticated(() => action(read(contractReviewRepositoryProvider)));
}

class OpenAcceptedOfferDraft extends ConsumerStatefulWidget {
  const OpenAcceptedOfferDraft({super.key, required this.offerId});
  final String offerId;

  @override
  ConsumerState<OpenAcceptedOfferDraft> createState() =>
      _OpenAcceptedOfferDraftState();
}

class _OpenAcceptedOfferDraftState
    extends ConsumerState<OpenAcceptedOfferDraft> {
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final draft = await ref._contracts(
        (repo) => repo.openDraft(widget.offerId),
      );
      if (mounted) context.push(_path(draft.id));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.t(_label(error)))));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    onPressed: _opening ? null : _open,
    child: Text(context.t('contractOpenDraft')),
  );
}

class ConnectedContractsScreen extends ConsumerWidget {
  const ConnectedContractsScreen({super.key, this.id, this.pastRentals});
  // Null keeps the all-agreements account route, including pending revisions.
  final bool? pastRentals;
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final actor = account?.profile?.id;
    final title = context.t(
      id == null ? 'connectedContracts' : 'connectedContractDetail',
    );
    return Scaffold(
      appBar: pastRentals != null
          ? null
          : Theme.of(context).brightness == Brightness.light
          ? GlassAppBar(title: title)
          : AppBar(title: Text(title)),
      body: actor == null
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('contractSignIn'),
              action: FilledButton(
                onPressed: () => context.go('/browse/account'),
                child: Text(context.t('connectedAccountTitle')),
              ),
            )
          : id == null
          ? _Contracts(key: ObjectKey(account), pastRentals: pastRentals)
          : _Contract(key: ValueKey((account, id)), id: id!, actor: actor),
    );
  }
}

class _Contracts extends ConsumerStatefulWidget {
  const _Contracts({super.key, required this.pastRentals});
  final bool? pastRentals;
  @override
  ConsumerState<_Contracts> createState() => _ContractsState();
}

class _ContractsState extends ConsumerState<_Contracts> {
  final _items = <RentalContract>[];
  bool _loading = false;
  String? _cursor;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (_loading) return;
    setState(() {
      if (reset) {
        _items.clear();
        _cursor = null;
      }
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref._contracts((repo) => repo.list(cursor: _cursor));
      if (mounted) {
        setState(() {
          _items.addAll(page.items);
          _cursor = page.nextCursor;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final past = widget.pastRentals;
    final visible = _items.where((c) {
      if (past == null) return true;
      final ended =
          c.status == ContractStatus.completed ||
          c.status == ContractStatus.terminated;
      return c.agreementType == 'rent' &&
          (past
              ? ended
              : c.status == ContractStatus.active ||
                    c.status == ContractStatus.disputed);
    }).toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 18, 20, past == null ? 28 : 140),
            children: [
              if (past == false)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    icon: const Icon(Icons.description_outlined),
                    label: Text(context.t('connectedContracts')),
                    onPressed: () => context.push('/browse/account/contracts'),
                  ),
                ),
              for (final contract in visible)
                if (past != null)
                  _RentalCard(
                    contract: contract,
                    onOpen: () async {
                      await context.push(_path(contract.id));
                      if (mounted) await _load(reset: true);
                    },
                  )
                else
                  _AgreementSummary(
                    contract: contract,
                    onOpen: () async {
                      await context.push(_path(contract.id));
                      if (mounted) await _load(reset: true);
                    },
                  ),
              if (_loading && _items.isEmpty)
                const ConnectedCardListSkeleton()
              else if (_loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error case final Object error)
                ErrorState(
                  message: context.t(_label(error)),
                  onRetry: () => _load(reset: false),
                ),
              if (!_loading &&
                  _error == null &&
                  visible.isEmpty &&
                  _cursor == null)
                EmptyState(
                  icon: Icons.description_outlined,
                  title: context.t(
                    past == null
                        ? 'contractListEmpty'
                        : past
                        ? 'noPastRentals'
                        : 'noActiveRentals',
                  ),
                ),
              if (!_loading && _error == null && _cursor != null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => _load(reset: false),
                  child: Text(context.t('publicLoadMore')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RentalCard extends StatelessWidget {
  const _RentalCard({required this.contract, required this.onOpen});
  final RentalContract contract;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final active = contract.status == ContractStatus.active;
    final dates = MaterialLocalizations.of(context);
    Widget stat(String label, String value) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : AppColors.segmentBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.type.small.copyWith(color: colors.onSurfaceVariant),
          ),
          Text(
            value,
            style: context.type.cardTitleMedium.copyWith(
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ConnectedSurface(
        child: InkWell(
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  const ListingImagePlaceholder(height: 140),
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    end: 12,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: switch (contract.status) {
                            ContractStatus.disputed => colors.error,
                            ContractStatus.completed ||
                            ContractStatus.terminated => colors.secondary,
                            _ => AppColors.green,
                          },
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            context.t(
                              'contractStatus_${contract.status.wireName}',
                            ),
                            style: context.type.chip.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (contract.monthlyRent case final String rent)
                      Text(
                        context.t('publicRentPrice', {'amount': ltr(rent)}),
                        style: context.type.cardTitle.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        stat(
                          context.t('startsLabel'),
                          dates.formatShortDate(contract.startsOn),
                        ),
                        if (contract.endsOn case final DateTime end)
                          stat(
                            context.t('endsLabel'),
                            dates.formatShortDate(end),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: onOpen,
                          child: Text(context.t('viewContract')),
                        ),
                        if (active) ...[
                          FilledButton(
                            onPressed: () => context.push(
                              tenancyPath(
                                TenancyArea.inspections,
                                contract: contract.id,
                              ),
                            ),
                            child: Text(context.t('tenancy_inspections')),
                          ),
                          OutlinedButton(
                            onPressed: () => context.push(
                              tenancyPath(
                                TenancyArea.maintenance,
                                contract: contract.id,
                              ),
                            ),
                            child: Text(context.t('tenancy_maintenance')),
                          ),
                          OutlinedButton(
                            onPressed: () => context.push(
                              tenancyPath(
                                TenancyArea.rent,
                                contract: contract.id,
                              ),
                            ),
                            child: Text(context.t('tenancy_rent')),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgreementSummary extends StatelessWidget {
  const _AgreementSummary({required this.contract, this.version, this.onOpen});
  final RentalContract contract;
  final ContractVersion? version;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = contract.status;
    final start = version?.startsOn ?? contract.startsOn;
    final end = version == null ? contract.endsOn : version!.endsOn;
    final rent = version?.monthlyRent ?? contract.monthlyRent;
    final accent = switch (status) {
      ContractStatus.active => colors.primary,
      ContractStatus.disputed => colors.error,
      _ => colors.onSurfaceVariant,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ConnectedSurface(
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      status == ContractStatus.active
                          ? Icons.key_outlined
                          : Icons.description_outlined,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.t('contractStatus_${status.wireName}'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: accent,
                        ),
                      ),
                    ),
                    if (onOpen != null)
                      DirectionalIcon(
                        Icons.arrow_forward,
                        color: colors.primary,
                      ),
                  ],
                ),
                if (rent != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.t('publicRentPrice', {'amount': ltr(rent)}),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  context.t('startsOn', {'date': dates.formatShortDate(start)}),
                ),
                if (end != null)
                  Text(
                    context.t('offerEndsOn', {
                      'date': dates.formatShortDate(end),
                    }),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Contract extends ConsumerStatefulWidget {
  const _Contract({super.key, required this.id, required this.actor});
  final String id;
  final String actor;
  @override
  ConsumerState<_Contract> createState() => _ContractState();
}

class _ContractState extends ConsumerState<_Contract> {
  late Future<RentalContract> _record;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _record = ref._contracts((repo) => repo.get(widget.id));
  }

  void _refresh() {
    final request = ref._contracts((repo) => repo.get(widget.id));
    setState(() {
      _record = request;
    });
  }

  Future<void> _openRevision(ContractVersion version) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContractRevisionEditor(
          id: widget.id,
          version: version,
          actor: widget.actor,
        ),
      ),
    );
    if (mounted && changed == true) {
      _selected = null;
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<RentalContract>(
    future: _record,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ErrorState(
          message: context.t(_label(snapshot.error!)),
          onRetry: _refresh,
        );
      }
      final contract = snapshot.requireData;
      final versions = contract.versions;
      final latest = versions.lastOrNull;
      final chosen =
          versions.where((version) => version.id == _selected).firstOrNull ??
          latest;
      final previous = chosen == null
          ? null
          : versions
                .where((version) => version.number == chosen.number - 1)
                .firstOrNull;
      final dates = MaterialLocalizations.of(context);
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (Theme.of(context).extension<AppTypography>()
              case final AppTypography typography
              when chosen == latest &&
                  contract.status == ContractStatus.draft) ...[
            Text(
              context.t('reviewStep'),
              style: typography.styles.eyebrow.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.t('contractReadyTitle'),
              style: typography.styles.hero.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.t('reviewSubtitle'),
              style: typography.styles.heroSubtitle.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
          ],
          _AgreementSummary(contract: contract, version: chosen),
          if (chosen != latest)
            Text(context.t('contractHistoryNotice'))
          else if (contract.status == ContractStatus.draft)
            Text(context.t('contractDraftNotice')),
          if (chosen != null) ...[
            DropdownButton<String>(
              value: chosen.id,
              isExpanded: true,
              items: [
                for (final version in versions)
                  DropdownMenuItem(
                    value: version.id,
                    child: Text(
                      context.t('contractVersion', {'version': version.number}),
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _selected = value),
            ),
            Text(
              context.t('contractSourceOfferRevision', {
                'revision': chosen.sourceRevision,
              }),
            ),
          ] else
            Text(context.t('contractNoVersions')),
          if (previous != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                context.t('contractRevisionFrom', {'version': previous.number}),
              ),
              subtitle: Text(
                [
                  context.t('publicRentPrice', {
                    'amount': ltr(previous.monthlyRent),
                  }),
                  context.t('startsOn', {
                    'date': dates.formatShortDate(previous.startsOn),
                  }),
                  if (previous.endsOn case final DateTime end)
                    context.t('offerEndsOn', {
                      'date': dates.formatShortDate(end),
                    }),
                ].join('\n'),
              ),
            ),
          if (latest != null &&
              chosen == latest &&
              contract.status == ContractStatus.draft &&
              contract.agreementType == 'rent' &&
              contract.includes(widget.actor))
            OutlinedButton(
              onPressed: () => _openRevision(latest),
              child: Text(context.t('contractProposeRevision')),
            ),
          if (chosen case ContractVersion(
            id: final id,
            agreementPreview: final AgreementPreview preview,
          ))
            AgreementPreviewPanel(key: ValueKey(id), preview: preview),
          const SizedBox(height: 12),
          if (chosen != null)
            _ReviewPanel(
              key: ValueKey(chosen.id),
              id: contract.id,
              version: chosen,
              actor: widget.actor,
              canReview:
                  contract.includes(widget.actor) &&
                  contract.status == ContractStatus.draft &&
                  chosen == latest,
              isOwner: contract.lessorId == widget.actor,
              refreshContract: _refresh,
            ),
          if (chosen == latest &&
              contract.status == ContractStatus.active &&
              contract.agreementType == 'rent' &&
              contract.endsOn != null &&
              contract.includes(widget.actor))
            LeaseRenewalPanel(
              key: ValueKey((contract.id, contract.endsOn, widget.actor)),
              contract: contract,
              actor: widget.actor,
            ),
          if (contract.agreementType == 'rent' &&
              contract.status != ContractStatus.draft &&
              contract.status != ContractStatus.pendingSignatures)
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PropertyHistoryScreen(
                    contractId: contract.id,
                    actor: widget.actor,
                  ),
                ),
              ),
              child: Text(context.t('propertyHistoryTitle')),
            ),
          if (contract.status != ContractStatus.draft &&
              contract.status != ContractStatus.pendingSignatures)
            for (final area in TenancyArea.values)
              OutlinedButton(
                onPressed: () =>
                    context.push(tenancyPath(area, contract: contract.id)),
                child: Text(context.t('tenancy_${area.name}')),
              ),
          TextButton(
            onPressed: _refresh,
            child: Text(context.t('contractRefresh')),
          ),
        ],
      );
    },
  );
}

class _ReviewPanel extends ConsumerStatefulWidget {
  const _ReviewPanel({
    super.key,
    required this.id,
    required this.version,
    required this.actor,
    required this.canReview,
    required this.isOwner,
    required this.refreshContract,
  });
  final String id;
  final ContractVersion version;
  final String actor;
  final bool canReview;
  final bool isOwner;
  final VoidCallback refreshContract;

  @override
  ConsumerState<_ReviewPanel> createState() => _ReviewPanelState();
}

class _ReviewPanelState extends ConsumerState<_ReviewPanel> {
  late Future<ContractReviews> _reviews;
  ({ContractReviewDecision decision, String? note})? _pending;
  bool _posting = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _reviews = _get();
  }

  Future<ContractReviews> _get() =>
      ref._contracts((repo) => repo.reviews(widget.id, widget.version.id));

  Future<void> _choose(ContractReviewDecision decision) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) =>
          _ReviewDialog(decision: decision, version: widget.version.number),
    );
    if (mounted && note != null && _pending == null) {
      await _submit((
        decision: decision,
        note: note.trim().isEmpty ? null : note.trim(),
      ));
    }
  }

  Future<void> _submit(
    ({ContractReviewDecision decision, String? note}) intent,
  ) async {
    if (_posting ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    setState(() {
      _posting = true;
      _pending = intent;
      _message = null;
    });
    try {
      await ref._contracts(
        (repo) => repo.record(
          widget.id,
          widget.version.id,
          intent.decision,
          intent.note,
        ),
      );
      if (mounted) {
        _pending = null;
        _reviews = _get();
      }
    } catch (error) {
      if (!mounted) return;
      if (error is ConnectedApiException && error.status < 500) {
        _pending = null;
        _message = _label(error);
        _reviews = _get();
      } else {
        _message = 'contractReviewUncertain';
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ContractReviews>(
    future: _reviews,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ErrorState(
          message: context.t(_label(snapshot.error!)),
          onRetry: widget.refreshContract,
        );
      }
      final reviews = snapshot.requireData;
      final available =
          widget.canReview &&
          !reviews.items.any((review) => review.actor == widget.actor);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('contractReviewState_${reviews.state.wireName}')),
          if (reviews.frozenSha256 case final String digest)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(context.t('agreementReviewCopyFrozen')),
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.t('contractFingerprint')),
                  subtitle: SelectableText(
                    digest,
                    textDirection: TextDirection.ltr,
                  ),
                ),
              ],
            ),
          if (reviews.frozenSha256 case final String digest
              when simulatedSigningEnabled)
            SimulatedSigningPanel(
              key: ValueKey((
                widget.actor,
                widget.id,
                widget.version.id,
                digest,
              )),
              number: widget.version.number,
              rent: widget.version.monthlyRent,
              contract: widget.id,
              version: widget.version.id,
              digest: digest,
              actor: widget.actor,
              canSign: widget.canReview,
              onActivated: widget.canReview && widget.isOwner
                  ? widget.refreshContract
                  : null,
            ),
          for (final review in reviews.items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                context.t(
                  review.actor == widget.actor
                      ? 'contractYourReview'
                      : 'contractOtherReview',
                ),
              ),
              subtitle: Text(
                [
                  context.t(
                    review.decision == ContractReviewDecision.approved
                        ? 'contractTermsApproved'
                        : 'contractReviewState_changes_requested',
                  ),
                  if (review.note case final String note) note,
                ].join('\n'),
              ),
            ),
          if (_message case final String message) Text(context.t(message)),
          if (_pending != null)
            OutlinedButton(
              onPressed: _posting ? null : () => _submit(_pending!),
              child: Text(context.t('offerRetryAction')),
            )
          else if (available)
            for (final decision in ContractReviewDecision.values)
              OutlinedButton(
                onPressed: _posting ? null : () => _choose(decision),
                child: Text(context.t('contractDecision_${decision.wireName}')),
              ),
          if (_posting) const Center(child: CircularProgressIndicator()),
        ],
      );
    },
  );
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.decision, required this.version});
  final ContractReviewDecision decision;
  final int version;
  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _note = TextEditingController();
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t('contractDecision_${widget.decision.wireName}')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t('contractReviewConfirm', {'version': widget.version})),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: Text(
            context.t('offerNotesOptional'),
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: context.t('offerNotesOptional'),
          child: TextField(controller: _note, maxLength: 1000, maxLines: 3),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('cancel')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _note.text),
        child: Text(context.t('contractSaveReview')),
      ),
    ],
  );
}
