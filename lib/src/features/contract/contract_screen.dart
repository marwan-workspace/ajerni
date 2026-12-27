import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/rental_journey_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/lease_terms_fields.dart';
import '../../core/widgets/live_refresh.dart';
import '../../core/widgets/logo_loader.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/rental_offers_repository.dart' show RentalOfferTerms;
import '../../data/repositories/tenancy_repository.dart' show TenancyArea;
import 'contract_actions.dart';
import 'lease_renewal_card.dart';

String contractErrorKey(Object error) => switch (error) {
  ConnectedApiException(status: 403) || ConnectedApiException(status: 404) => 'contractUnavailable',
  ConnectedApiException(status: 409) || ConnectedApiException(status: 400) => 'contractReviewConflict',
  _ => 'connectedAccountError',
};

StatusTone contractTone(ContractStatus status) => switch (status) {
  ContractStatus.active => StatusTone.good,
  ContractStatus.completed => StatusTone.info,
  ContractStatus.draft || ContractStatus.pendingSignatures => StatusTone.waiting,
  ContractStatus.disputed || ContractStatus.terminated => StatusTone.bad,
};

/// A real rental agreement from draft to active tenancy. Both people read
/// and approve the same version here before it can be signed.
class ContractScreen extends ConsumerStatefulWidget {
  final String contractId;
  const ContractScreen({super.key, required this.contractId});

  @override
  ConsumerState<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends ConsumerState<ContractScreen> {
  String? _selected;
  bool? _showArabic;
  bool _busy = false;
  String? _error;
  ({String version, ContractReviewDecision decision, String? note})? _pendingReview;

  ContractReviewRepository get _repository => ref.read(contractReviewRepositoryProvider);

  Future<void> _refresh() async {
    ref.invalidate(rentalContractsProvider);
    ref.invalidate(contractReviewsProvider);
    ref.invalidate(signingStatusProvider);
    ref.invalidate(rentalContractProvider(widget.contractId));
    try {
      await ref.read(rentalContractProvider(widget.contractId).future);
    } catch (_) {
      // The page shows the failure itself.
    }
  }

  /// Reads again only once the other side approved, revised, signed or started
  /// the agreement, so an unchanged page never moves.
  Future<void> _check() async {
    final shown = ref.read(rentalContractProvider(widget.contractId)).valueOrNull;
    if (_busy || _pendingReview != null || shown == null) return;
    final latest = await ref.connected(() => _repository.get(widget.contractId));
    var changed = latest.status != shown.status || latest.versions.lastOrNull?.id != shown.versions.lastOrNull?.id;
    if (!changed && latest.status == ContractStatus.draft && latest.versions.isNotEmpty) {
      final id = (contract: widget.contractId, version: latest.versions.last.id);
      // A historical selection watches its own reviews only. Reading an
      // unwatched latest provider here would invalidate the page every poll.
      if (_selected != null && _selected != id.version) return;
      final reviews = await ref.connected(() => _repository.reviews(id.contract, id.version));
      if (!mounted) return;
      final known = ref.read(contractReviewsProvider(id)).valueOrNull;
      changed = known?.items.length != reviews.items.length || known?.frozenSha256 != reviews.frozenSha256;
      if (!changed && reviews.frozenSha256 != null && simulatedSigningEnabled) {
        final signed = await ref.connected(() => _repository.simulatedSigningStatus(id.contract, id.version));
        if (!mounted) return;
        changed = ref.read(signingStatusProvider(id)).valueOrNull != signed;
      }
    }
    if (!changed || !mounted || _busy) return;
    setState(() => _error = null);
    await _refresh();
  }

  Future<void> _run(Future<void> Function() action, String Function(Object error) describe) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = describe(error));
      if (error is ConnectedApiException && error.status == 409) await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review(ContractVersion version, ContractReviewDecision decision) async {
    final asking = decision == ContractReviewDecision.changesRequested;
    final note = await askForNote(
      context,
      title: context.t('contractDecision_${decision.wireName}'),
      body: context.t('contractReviewConfirm', {'version': version.number}),
      label: context.t(asking ? 'contractChangesHint' : 'contractNoteHint'),
      confirm: context.t('contractSaveReview'),
    );
    if (note == null || !mounted) return;
    _pendingReview = (version: version.id, decision: decision, note: note.isEmpty ? null : note);
    await _sendReview();
  }

  Future<void> _sendReview() => _run(() async {
    final review = _pendingReview!;
    try {
      await ref.connected(() => _repository.record(widget.contractId, review.version, review.decision, review.note));
      _pendingReview = null;
    } on ConnectedApiException catch (error) {
      if (error.status < 500) _pendingReview = null;
      rethrow;
    }
    await _refresh();
  }, (error) => _pendingReview == null ? contractErrorKey(error) : 'contractReviewUncertain');

  Future<void> _revise(ContractVersion latest) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LeaseTermsPage(
          title: context.t('contractProposeRevision'),
          heroTitle: context.t('contractReviseTitle'),
          subtitle: context.t('contractNewVersionNotice'),
          rent: latest.monthlyRent,
          start: latest.startsOn,
          end: latest.endsOn,
          onSubmit: (terms, key) => _repository.propose(widget.contractId, latest.id, terms, key),
        ),
      ),
    );
    if (changed == true && mounted) {
      setState(() => _selected = null);
      await _refresh();
    }
  }

  Future<void> _sign(RentalContract contract, ContractVersion version, String digest) async {
    await context.push('/contracts/${contract.id}/sign/${version.id}/$digest');
    if (mounted) await _refresh();
  }

  Future<void> _save(String version, String? issueDigest) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await saveSignedPdf(
      context,
      ref,
      contract: widget.contractId,
      version: version,
      issueDigest: issueDigest,
    );
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  Future<void> _activate(ContractVersion version, String digest) async {
    final ok = await confirmAction(
      context,
      title: context.t('simulatedActivate'),
      body: context.t('simulatedActivateNotice'),
    );
    if (!ok || !mounted) return;
    await _run(
      () async {
        await ref.connected(() => _repository.activateSimulatedTenancy(widget.contractId, version.id, digest));
        await _refresh();
      },
      (error) => error is ConnectedApiException && error.status == 409
          ? 'simulatedActivateConflict'
          : 'connectedAccountError',
    );
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    return ref.watch(rentalContractProvider(widget.contractId)).when(
      skipLoadingOnRefresh: true,
      loading: () => const Scaffold(backgroundColor: AppColors.sand, body: LogoLoadingView()),
      error: (error, _) => Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(child: ErrorState(message: context.t(contractErrorKey(error)), onRetry: _refresh)),
      ),
      data: (contract) => LiveRefresh(onCheck: _check, onUnavailable: (_) => _refresh(), child: _page(context, contract, actor)),
    );
  }

  Widget _page(BuildContext context, RentalContract contract, String actor) {
    final latest = contract.versions.lastOrNull;
    final version = contract.versions.where((item) => item.id == _selected).firstOrNull ?? latest;
    if (version == null || latest == null) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(child: ErrorState(message: context.t('contractNoVersions'), onRetry: _refresh)),
      );
    }
    final isLatest = version.id == latest.id;
    final previous = contract.versions.where((item) => item.number == version.number - 1).firstOrNull;
    final id = (contract: contract.id, version: version.id);
    final reviews = ref.watch(contractReviewsProvider(id));
    final digest = reviews.valueOrNull?.frozenSha256;
    final signing = digest != null && simulatedSigningEnabled ? ref.watch(signingStatusProvider(id)) : null;
    final signed = signing?.valueOrNull;
    final bothSigned = signed != null && signed.yours && signed.other;
    final isDraft = contract.status == ContractStatus.draft;
    final started = !isDraft && contract.status != ContractStatus.pendingSignatures;
    final isOwner = contract.lessorId == actor;
    final open = isLatest && isDraft && contract.includes(actor);

    final (hero, hint, step) = switch (contract.status) {
      ContractStatus.active => ('contractHeroActive', 'contractHintActive', 4),
      ContractStatus.draft when bothSigned => ('allSetTitle', 'simulatedSigningBoth', 4),
      ContractStatus.draft when signed != null && signed.yours => ('contractHeroWaiting', 'contractHintWaiting', 3),
      ContractStatus.draft when digest != null => ('contractHeroSign', 'contractHintSign', 3),
      ContractStatus.draft => ('contractReadyTitle', 'reviewSubtitle', 2),
      _ => ('contractHeroPast', 'contractHintPast', 0),
    };

    return JourneyPage(
      onRefresh: _refresh,
      header: JourneyHeader(
        title: context.t(isDraft ? 'reviewContractTitle' : 'contractRecord'),
        eyebrow: context.t(bothSigned && isDraft ? 'contractPersonSigned' : 'contractStatus_${contract.status.wireName}'),
        heroTitle: context.t(hero),
        subtitle: context.t(
          bothSigned && isDraft && version.startsOn.isAfter(DateTime.now()) ? 'contractHintStartsLater' : hint,
          {'date': formatDay(context, version.startsOn)},
        ),
        totalSteps: isDraft ? 4 : 0,
        currentStep: step,
      ),
      action: _action(
        context,
        version: version,
        open: open,
        reviews: reviews.valueOrNull,
        actor: actor,
        signed: signed,
        isOwner: isOwner,
        started: started,
      ),
      children: [
        if (_error != null) ...[ErrorNote(_error!), const SizedBox(height: 14)],
        if (_busy) const BusyBar(),
        HomeSummaryCard(
          propertyId: contract.propertyId,
          rows: [
            KeyValueRow(label: context.t('monthlyRent'), value: formatJod(context, version.monthlyRent)),
            KeyValueRow(label: context.t('leaseDuration'), value: leaseLength(context, version.startsOn, version.endsOn)),
            KeyValueRow(label: context.t('startsLabel'), value: formatDay(context, version.startsOn)),
            if (version.endsOn != null)
              KeyValueRow(label: context.t('endsLabel'), value: formatDay(context, version.endsOn!)),
            KeyValueRow(label: context.t('paymentLabel'), value: context.t('monthly'), showDivider: false),
          ],
        ),
        const SizedBox(height: 22),
        if (started) ..._tenancy(context, contract, actor),
        Text(context.t('contractPeople'), style: context.type.sectionHeading),
        const SizedBox(height: 10),
        reviews.when(
          skipLoadingOnRefresh: true,
          loading: () => const BusyBar(),
          error: (error, _) => ErrorState(message: context.t(contractErrorKey(error)), onRetry: _refresh),
          data: (value) => _People(contract: contract, actor: actor, reviews: value, signed: signed),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(child: Text(context.t('fullContractText'), style: context.type.sectionHeading)),
            if (contract.versions.length > 1)
              PopupMenuButton<String>(
                tooltip: context.t('contractVersions'),
                onSelected: (value) => setState(() => _selected = value),
                itemBuilder: (_) => [
                  for (final item in contract.versions.reversed)
                    PopupMenuItem(value: item.id, child: Text(context.t('contractVersion', {'version': item.number}))),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Text(context.t('contractVersion', {'version': version.number}), style: context.type.chip),
                      const Icon(Icons.expand_more, size: 18),
                    ],
                  ),
                ),
              )
            else
              Text(context.t('contractVersion', {'version': version.number}), style: context.type.small),
          ],
        ),
        const SizedBox(height: 10),
        if (!isLatest) ...[NoteRow(context.t('contractHistoryNotice'), icon: Icons.history), const SizedBox(height: 12)],
        if (previous != null) ...[
          InfoCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      context.t('contractRevisionFrom', {'version': previous.number}),
                      style: context.type.cardTitleMedium,
                    ),
                  ),
                ),
                const Divider(height: 1),
                KeyValueRow(label: context.t('monthlyRent'), value: formatJod(context, previous.monthlyRent)),
                KeyValueRow(label: context.t('startsLabel'), value: formatDay(context, previous.startsOn)),
                KeyValueRow(
                  label: context.t('leaseDuration'),
                  value: leaseLength(context, previous.startsOn, previous.endsOn),
                  showDivider: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (version.agreementPreview case final AgreementPreview preview) _clauses(context, preview),
        const SizedBox(height: 14),
        NoteRow(context.t('contractBuiltNote')),
        if (open && !(signed?.yours ?? false) && !(signed?.other ?? false)) ...[
          const SizedBox(height: 14),
          SecondaryButton(
            label: context.t('contractProposeRevision'),
            onPressed: _busy ? null : () => _revise(latest),
          ),
        ],
        if (digest != null) ...[
          const SizedBox(height: 22),
          Text(context.t('contractRecord'), style: context.type.sectionHeading),
          const SizedBox(height: 10),
          _Fingerprint(digest: digest),
        ],
        if (bothSigned) ...[
          const SizedBox(height: 14),
          LinkCard(
            icon: Icons.verified_outlined,
            title: context.t('verifyAContract'),
            subtitle: context.t('contractVerifyHint'),
            onTap: () => context.push('/verify-contract'),
          ),
        ],
      ],
    );
  }

  Widget _clauses(BuildContext context, AgreementPreview preview) {
    final arabic = _showArabic ?? context.l10n.locale.languageCode == 'ar';
    return Column(
      children: [
        SegmentedToggle(
          labels: [context.t('englishLabel'), context.t('arabicLabel')],
          selectedIndex: arabic ? 1 : 0,
          onChanged: (i) => setState(() => _showArabic = i == 1),
          backgroundOnLight: AppColors.card,
        ),
        const SizedBox(height: 14),
        InfoCard(
          padding: EdgeInsets.zero,
          child: Directionality(
            textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, section) in preview.sections.indexed) ...[
                    if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                    ExpansionTile(
                      key: ValueKey((index, arabic)),
                      shape: const Border(),
                      collapsedShape: const Border(),
                      iconColor: AppColors.green,
                      collapsedIconColor: AppColors.textMuted,
                      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      title: Text(
                        (arabic ? section.ar : section.en).title,
                        style: context.type.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                      children: [Text((arabic ? section.ar : section.en).body, style: context.type.small)],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _tenancy(BuildContext context, RentalContract contract, String actor) => [
    Text(context.t('contractManage'), style: context.type.sectionHeading),
    const SizedBox(height: 10),
    for (final (area, icon) in [
      (TenancyArea.rent, Icons.payments_outlined),
      (TenancyArea.maintenance, Icons.build_outlined),
      (TenancyArea.inspections, Icons.photo_camera_outlined),
    ])
      LinkCard(
        icon: icon,
        title: context.t('tenancy_${area.name}'),
        subtitle: context.t('tenancyHint_${area.name}'),
        onTap: () => context.push('/contracts/${contract.id}/tenancy/${area.name}'),
      ),
    LinkCard(
      icon: Icons.history,
      title: context.t('propertyHistoryTitle'),
      subtitle: context.t('propertyHistoryHint'),
      onTap: () => context.push('/contracts/${contract.id}/history'),
    ),
    if (contract.status == ContractStatus.active && contract.endsOn != null)
      LeaseRenewalCard(key: ValueKey((contract.id, contract.endsOn, actor)), contract: contract),
    const SizedBox(height: 14),
  ];

  Widget? _action(
    BuildContext context, {
    required ContractVersion version,
    required bool open,
    required ContractReviews? reviews,
    required String actor,
    required SimulatedSigningStatus? signed,
    required bool isOwner,
    required bool started,
  }) {
    final digest = reviews?.frozenSha256;
    if (_pendingReview != null) {
      return PrimaryButton(label: context.t('offerRetryAction'), onPressed: _busy ? null : _sendReview);
    }
    final bothSigned = signed != null && signed.yours && signed.other;
    final save = canSaveFiles && bothSigned
        ? SecondaryButton(
            label: context.t('simulatedDocumentSave'),
            onPressed: _busy ? null : () => _save(version.id, open ? digest : null),
          )
        : null;
    // The backend refuses to activate before the lease starts, so the button
    // appears on that day.
    if (open && bothSigned && isOwner && !version.startsOn.isAfter(DateTime.now())) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (save != null) ...[save, const SizedBox(height: 10)],
          PrimaryButton(
            label: context.t('simulatedActivate'),
            onPressed: _busy ? null : () => _activate(version, digest!),
          ),
        ],
      );
    }
    if (bothSigned) return save;
    if (!open || reviews == null) return null;
    if (digest != null) {
      if (signed == null || signed.yours) return null;
      return PrimaryButton(
        label: context.t('continueToSign'),
        onPressed: _busy ? null : () => _sign(ref.read(rentalContractProvider(widget.contractId)).requireValue, version, digest),
      );
    }
    if (reviews.items.any((item) => item.actor == actor)) return null;
    return Row(
      children: [
        Expanded(
          child: SecondaryButton(
            label: context.t('contractDecision_changes_requested'),
            onPressed: _busy ? null : () => _review(version, ContractReviewDecision.changesRequested),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: PrimaryButton(
            label: context.t('contractApprove'),
            onPressed: _busy ? null : () => _review(version, ContractReviewDecision.approved),
          ),
        ),
      ],
    );
  }
}

/// Landlord and tenant, with where each of them stands on this version.
class _People extends StatelessWidget {
  final RentalContract contract;
  final String actor;
  final ContractReviews reviews;
  final SimulatedSigningStatus? signed;
  const _People({required this.contract, required this.actor, required this.reviews, required this.signed});

  @override
  Widget build(BuildContext context) {
    Widget row(String person, String roleKey, IconData icon) {
      final mine = person == actor;
      final review = reviews.items.where((item) => item.actor == person).firstOrNull;
      final hasSigned = signed != null && (mine ? signed!.yours : signed!.other);
      final (label, tone) = hasSigned
          ? ('contractPersonSigned', StatusTone.good)
          : switch (review?.decision) {
              ContractReviewDecision.approved => ('contractTermsApproved', StatusTone.good),
              ContractReviewDecision.changesRequested => ('contractReviewState_changes_requested', StatusTone.bad),
              null => ('contractReviewState_awaiting_review', StatusTone.waiting),
            };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.tan,
              child: Icon(icon, color: AppColors.green, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t(roleKey), style: context.type.cardTitleMedium),
                  Text(context.t(mine ? 'you' : 'contractOtherParty'), style: context.type.small),
                  if (review?.note case final String note) ...[
                    const SizedBox(height: 4),
                    Text(note, style: context.type.body),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(child: StatusBadge(context.t(label), tone: tone)),
          ],
        ),
      );
    }

    return InfoCard(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          row(contract.lessorId, 'landlord', Icons.home_work_outlined),
          const Divider(height: 1),
          row(contract.tenantId, 'tenant', Icons.key_outlined),
        ],
      ),
    );
  }
}

class _Fingerprint extends StatelessWidget {
  final String digest;
  const _Fingerprint({required this.digest});

  @override
  Widget build(BuildContext context) => InfoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t('contractFingerprint'), style: context.type.small),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: LtrText(
                '${digest.substring(0, 12)}…${digest.substring(digest.length - 12)}',
                style: context.type.small.copyWith(fontFamily: 'monospace', color: AppColors.textMain),
              ),
            ),
            IconButton(
              tooltip: context.t('copy'),
              icon: const Icon(Icons.copy_outlined, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: digest));
                showNotice(context, 'copied');
              },
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(context.t('contractFingerprintNote'), style: context.type.small),
      ],
    ),
  );
}

/// Edits rent and dates for a new contract version or a renewal proposal.
class LeaseTermsPage extends ConsumerStatefulWidget {
  final String title;
  final String heroTitle;
  final String subtitle;
  final String rent;
  final DateTime start;
  final DateTime? end;
  final DateTime? firstStart;
  final Future<void> Function(RentalOfferTerms terms, String commandKey) onSubmit;
  const LeaseTermsPage({
    super.key,
    required this.title,
    required this.heroTitle,
    required this.subtitle,
    required this.rent,
    required this.start,
    required this.end,
    this.firstStart,
    required this.onSubmit,
  });

  @override
  ConsumerState<LeaseTermsPage> createState() => _LeaseTermsPageState();
}

class _LeaseTermsPageState extends ConsumerState<LeaseTermsPage> {
  late final _terms = LeaseTermsController(
    rent: widget.rent,
    start: widget.start,
    end: widget.end,
    firstStart: widget.firstStart,
  );
  String? _key;
  String? _error;
  bool _busy = false;
  bool _stale = false;

  @override
  void dispose() {
    _terms.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_stale) return Navigator.pop(context, true);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final terms = _terms.terms();
      final key = _key ??= newConnectedCommandKey();
      await ref.connected(() => widget.onSubmit(terms, key));
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is FormatException || (error is ConnectedApiException && error.status == 400)) {
          _key = null;
          _error = 'contractRevisionInvalid';
        } else if (error is ConnectedApiException && error.status < 500) {
          _stale = true;
          _error = 'contractReviewConflict';
        } else {
          // Keep the key so a retry can't create the same version twice.
          _error = 'offerRetryPending';
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => JourneyPage(
    header: JourneyHeader(title: widget.title, heroTitle: widget.heroTitle, subtitle: widget.subtitle),
    action: PrimaryButton(
      label: context.t(_stale ? 'contractRefresh' : (_key != null ? 'offerRetryAction' : 'contractSendTerms')),
      onPressed: _busy ? null : _submit,
    ),
    children: [
      LeaseTermsFields(controller: _terms, enabled: !_busy && _key == null),
      if (_error != null) ...[const SizedBox(height: 16), ErrorNote(_error!)],
      if (_busy) const BusyBar(),
    ],
  );
}
