import 'package:flutter/material.dart';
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
import '../../data/repositories/rental_offers_repository.dart';
import '../../data/repositories/jod.dart';

String offerErrorKey(Object error) => switch (error) {
  FormatException() || ConnectedApiException(status: 400) => 'offerInvalidTerms',
  ConnectedApiException(status: 403) => 'offerForbidden',
  ConnectedApiException(status: 404) => 'offerUnavailable',
  ConnectedApiException(status: 409) => 'offerConflict',
  ConnectedApiException(status: 429) => 'connectedTryLater',
  _ => 'offerRetryPending',
};

/// Only a clear answer from the server ends a command. After a timeout the
/// same command is sent again, so nothing is ever recorded twice.
bool isFinalAnswer(Object error) =>
    error is FormatException || (error is ConnectedApiException && error.status < 500);

StatusTone offerTone(RentalOfferStatus status) => switch (status) {
  RentalOfferStatus.accepted => StatusTone.good,
  RentalOfferStatus.countered => StatusTone.info,
  RentalOfferStatus.pending => StatusTone.waiting,
  RentalOfferStatus.rejected || RentalOfferStatus.cancelled => StatusTone.bad,
};

/// One real offer: its current terms, what happened before, and whatever the
/// signed-in side may do next. Both the owner and the tenant use it.
class OfferScreen extends ConsumerStatefulWidget {
  final String offerId;
  const OfferScreen({super.key, required this.offerId});

  @override
  ConsumerState<OfferScreen> createState() => _OfferScreenState();
}

class _OfferScreenState extends ConsumerState<OfferScreen> {
  RentalOfferCommand? _pending;
  bool _busy = false;
  String? _error;

  Future<void> _refresh() async {
    ref.invalidate(rentalOffersProvider);
    ref.invalidate(rentalOfferProvider(widget.offerId));
    try {
      await ref.read(rentalOfferProvider(widget.offerId).future);
    } catch (_) {
      // The page shows the failure itself.
    }
  }

  Future<void> _check() async {
    final shown = ref.read(rentalOfferProvider(widget.offerId)).valueOrNull;
    if (_busy || _pending != null || shown == null) return;
    final latest = await ref.connected(() => ref.read(rentalOffersRepositoryProvider).get(widget.offerId));
    if (!mounted || _busy || (latest.revision == shown.revision && latest.status == shown.status)) return;
    setState(() => _error = null);
    await _refresh();
  }

  Future<void> _send(RentalOfferCommand command) async {
    if (_busy) return;
    setState(() {
      _pending = command;
      _busy = true;
      _error = null;
    });
    try {
      await ref.connected(() => ref.read(rentalOffersRepositoryProvider).send(command));
      _pending = null;
      await _refresh();
    } catch (error) {
      if (isFinalAnswer(error)) _pending = null;
      if (mounted) setState(() => _error = offerErrorKey(error));
      if (error is ConnectedApiException && error.status == 409) await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(RentalOffer offer, RentalOfferDecision decision) async {
    final ok = await confirmAction(
      context,
      title: context.t(switch (decision) {
        RentalOfferDecision.accept => 'acceptOffer',
        RentalOfferDecision.reject => 'declineOffer',
        RentalOfferDecision.withdraw => 'offerWithdraw',
      }),
      body: context.t('offerConfirm_${decision.name}'),
      destructive: decision != RentalOfferDecision.accept,
    );
    if (ok && mounted) await _send(RentalOfferCommand.decide(offer.id, offer.revision, decision));
  }

  Future<void> _counter(RentalOffer offer) async {
    final command = await Navigator.of(context).push<RentalOfferCommand>(
      MaterialPageRoute(builder: (_) => _CounterOfferPage(offer: offer)),
    );
    if (command != null && mounted) await _send(command);
  }

  Future<void> _openContract(RentalOffer offer) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final contract = await ref.connected(() => ref.read(contractReviewRepositoryProvider).openDraft(offer.id));
      ref.invalidate(rentalContractsProvider);
      if (mounted) context.push('/contracts/${contract.id}');
    } catch (error) {
      if (mounted) setState(() => _error = isFinalAnswer(error) ? 'contractOpenFailed' : 'connectedAccountError');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    final offer = ref.watch(rentalOfferProvider(widget.offerId));
    return offer.when(
      skipLoadingOnRefresh: true,
      loading: () => const Scaffold(backgroundColor: AppColors.sand, body: LogoLoadingView()),
      error: (error, _) => Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(
          child: ErrorState(
            message: context.t(isFinalAnswer(error) ? offerErrorKey(error) : 'connectedAccountError'),
            onRetry: _refresh,
          ),
        ),
      ),
      data: (offer) => LiveRefresh(onCheck: _check, onUnavailable: (_) => _refresh(), child: _page(context, offer, actor)),
    );
  }

  Widget _page(BuildContext context, RentalOffer offer, String actor) {
    final current = offer.current;
    final terms = current.terms;
    final mine = current.proposerId == actor;
    final iAmOwner = offer.lessorId == actor;
    final home = ref.watch(journeyHomeProvider(offer.propertyId)).valueOrNull;
    final rent = parseJod(terms.monthlyRent);
    final delta = home == null || rent == null ? 0 : jodDifference(rent, home.priceJod);
    final stage = !offer.isOpen ? offer.status.name : (mine ? 'waiting' : 'yourTurn');
    final earlier = offer.revisions.where((item) => item.number != offer.revision).toList()
      ..sort((a, b) => b.number.compareTo(a.number));

    return JourneyPage(
      onRefresh: _refresh,
      header: JourneyHeader(
        title: context.t('offerDetailsTitle'),
        eyebrow: context.t(iAmOwner ? 'offerReceivedLabel' : 'offerSentLabel'),
        heroTitle: context.t('offerHero_$stage'),
        subtitle: context.t('offerHint_$stage'),
      ),
      action: _actions(context, offer, actor),
      children: [
        HomeSummaryCard(
          propertyId: offer.propertyId,
          rows: [
            if (home != null)
              KeyValueRow(
                label: context.t('listedRent'),
                value: '${home.priceJod} ${context.t('unitJod')} ${context.t('perMonth')}',
                showDivider: false,
              ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(child: Text(context.t('theOffer'), style: context.type.sectionHeading)),
            StatusBadge(context.t('offer_${offer.status.name}'), tone: offerTone(offer.status)),
          ],
        ),
        const SizedBox(height: 10),
        InfoCard(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '${formatJod(context, terms.monthlyRent)} ', style: context.type.priceLarge),
                            TextSpan(text: context.t('perMonth'), style: context.type.small),
                          ],
                        ),
                      ),
                      if (delta != 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          context.t(delta < 0 ? 'belowListedRent' : 'aboveListedRent', {'n': delta.abs()}),
                          style: context.type.small.copyWith(color: AppColors.rustText),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              KeyValueRow(
                label: context.t('leaseDuration'),
                value: leaseLength(context, terms.startsOn, terms.endsOn),
              ),
              KeyValueRow(label: context.t('moveInDate'), value: formatDay(context, terms.startsOn)),
              KeyValueRow(
                label: context.t('offerProposedBy'),
                value: context.t(mine ? 'offerByYou' : (iAmOwner ? 'prospectiveTenant' : 'propertyOwner')),
                showDivider: false,
              ),
            ],
          ),
        ),
        if (terms.notes.trim().isNotEmpty) ...[
          const SizedBox(height: 18),
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.t('offerNoteLabel'), style: context.type.small),
                const SizedBox(height: 6),
                Text(terms.notes, style: context.type.body),
              ],
            ),
          ),
        ],
        if (earlier.isNotEmpty) ...[
          const SizedBox(height: 18),
          ExpandableCard(
            icon: Icons.history,
            title: context.t('offerEarlier'),
            children: [
              for (final item in earlier)
                KeyValueRow(
                  label: context.t(
                    item.proposerId == actor ? 'offerOwnRevision' : 'offerOtherRevision',
                    {'revision': item.number},
                  ),
                  value: formatJod(context, item.terms.monthlyRent),
                  showDivider: item != earlier.last,
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        if (_error != null) ErrorNote(_error!) else NoteRow(context.t('offerPrivateNote'), icon: Icons.lock_outline),
        if (_busy) const BusyBar(),
      ],
    );
  }

  Widget? _actions(BuildContext context, RentalOffer offer, String actor) {
    final pending = _pending;
    if (pending != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextLinkButton(
            label: context.t('offerRefresh'),
            onPressed: _busy
                ? null
                : () {
                    setState(() {
                      _pending = null;
                      _error = null;
                    });
                    _refresh();
                  },
          ),
          PrimaryButton(label: context.t('offerRetryAction'), onPressed: _busy ? null : () => _send(pending)),
        ],
      );
    }
    if (offer.status == RentalOfferStatus.accepted) {
      return PrimaryButton(
        label: context.t('offerOpenContract'),
        onPressed: _busy ? null : () => _openContract(offer),
      );
    }
    final respond = offer.mayRespond(actor);
    final withdraw = offer.mayWithdraw(actor);
    if (!respond && !withdraw) return null;
    if (!respond) {
      return SecondaryButton(
        label: context.t('offerWithdraw'),
        onPressed: _busy ? null : () => _decide(offer, RentalOfferDecision.withdraw),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextLinkButton(
              label: context.t('declineOffer'),
              onPressed: _busy ? null : () => _decide(offer, RentalOfferDecision.reject),
            ),
            if (withdraw)
              TextLinkButton(
                label: context.t('offerWithdraw'),
                onPressed: _busy ? null : () => _decide(offer, RentalOfferDecision.withdraw),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: context.t('counterOfferButton'),
                onPressed: _busy ? null : () => _counter(offer),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PrimaryButton(
                label: context.t('acceptOffer'),
                onPressed: _busy ? null : () => _decide(offer, RentalOfferDecision.accept),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CounterOfferPage extends StatefulWidget {
  final RentalOffer offer;
  const _CounterOfferPage({required this.offer});

  @override
  State<_CounterOfferPage> createState() => _CounterOfferPageState();
}

class _CounterOfferPageState extends State<_CounterOfferPage> {
  late final _terms = LeaseTermsController(
    rent: widget.offer.current.terms.monthlyRent,
    start: widget.offer.current.terms.startsOn,
    end: widget.offer.current.terms.endsOn,
  );
  final _notes = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _terms.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final command = RentalOfferCommand.counter(
        widget.offer.id,
        widget.offer.revision,
        _terms.terms(notes: _notes.text),
      );
      Navigator.pop(context, command);
    } on FormatException {
      setState(() => _error = 'offerInvalidTerms');
    }
  }

  @override
  Widget build(BuildContext context) => JourneyPage(
    header: JourneyHeader(
      title: context.t('counterOfferButton'),
      eyebrow: context.t('journeyOffer'),
      heroTitle: context.t('counterHeroTitle'),
      subtitle: context.t('counterHeroSubtitle'),
    ),
    action: PrimaryButton(label: context.t('sendCounterOffer'), onPressed: _submit),
    children: [
      HomeSummaryCard(propertyId: widget.offer.propertyId),
      const SizedBox(height: 22),
      LeaseTermsFields(controller: _terms),
      const SizedBox(height: 18),
      Text(context.t('offerNotesOptional'), style: context.type.cardTitleMedium),
      const SizedBox(height: 8),
      TextField(
        controller: _notes,
        maxLines: 3,
        maxLength: 2000,
        decoration: InputDecoration(hintText: context.t('counterNoteHint')),
      ),
      if (_error != null) ErrorNote(_error!),
    ],
  );
}
