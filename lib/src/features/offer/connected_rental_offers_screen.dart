import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/sticky_action_bar.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../../data/repositories/rental_offers_repository.dart';
import '../auth/connected_account_screen.dart';
import '../contract/connected_contracts_screen.dart';

String _errorKey(Object error) => switch (error) {
  FormatException() ||
  ConnectedApiException(status: 400) => 'offerInvalidTerms',
  ConnectedApiException(status: 403) => 'offerForbidden',
  ConnectedApiException(status: 404) => 'offerUnavailable',
  ConnectedApiException(status: 409) => 'offerConflict',
  ConnectedApiException(status: 429) => 'connectedTryLater',
  _ => 'offerRetryPending',
};

bool _outcomeUncertain(Object error) =>
    error is! FormatException &&
    (error is! ConnectedApiException || error.status >= 500);

String _decisionLabel(RentalOfferDecision decision) => switch (decision) {
  RentalOfferDecision.accept => 'acceptOffer',
  RentalOfferDecision.reject => 'declineOffer',
  RentalOfferDecision.withdraw => 'offerWithdraw',
};

extension on WidgetRef {
  Future<T> _offers<T>(Future<T> Function(RentalOffersRepository) run) => read(
    connectedAccountProvider.notifier,
  ).runAuthenticated(() => run(read(rentalOffersRepositoryProvider)));
}

class ConnectedOfferButton extends ConsumerWidget {
  const ConnectedOfferButton({super.key, required this.listing});
  final PublicListing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(connectedAccountProvider)?.profile?.id;
    if (listing.purpose == PublicListingPurpose.sale || actor == null) {
      return const SizedBox.shrink();
    }
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(AppDimens.buttonHeight),
        shape: const StadiumBorder(),
      ),
      onPressed: () async {
        final id = await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => _OfferEditor(actor: actor, listing: listing),
          ),
        );
        if (context.mounted && id != null) {
          context.push('/browse/account/offers/${Uri.encodeComponent(id)}');
        }
      },
      child: Text(context.t('makeOfferButton')),
    );
  }
}

class ConnectedRentalOffersScreen extends ConsumerWidget {
  const ConnectedRentalOffersScreen({
    super.key,
    this.id,
    this.embedded = false,
  });
  final bool embedded;
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final profile = account?.profile;
    final title = context.t(id == null ? 'offersTab' : 'offerDetailsTitle');
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: embedded
          ? null
          : dark
          ? AppBar(title: Text(title))
          : GlassAppBar(title: title),
      body: profile == null
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('offerSignInRequired'),
              action: FilledButton(
                onPressed: () => context.go('/browse/account'),
                child: Text(context.t('connectedAccountTitle')),
              ),
            )
          : id == null
          ? _OfferList(key: ObjectKey(account), actor: profile.id)
          : _OfferDetail(
              key: ValueKey((account, id)),
              id: id!,
              actor: profile.id,
            ),
    );
  }
}

class _OfferList extends ConsumerStatefulWidget {
  const _OfferList({super.key, required this.actor});
  final String actor;

  @override
  ConsumerState<_OfferList> createState() => _OfferListState();
}

class _OfferListState extends ConsumerState<_OfferList> {
  final _items = <RentalOffer>[];
  String? _cursor;
  bool _loading = false;
  bool _failed = false;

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
      _failed = false;
    });
    try {
      final response = await ref._offers((repo) => repo.list(cursor: _cursor));
      if (!mounted) return;
      setState(() {
        _items.addAll(response.items);
        _cursor = response.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 140),
          children: [
            for (final (index, offer) in _items.indexed)
              _OfferSummary(
                offer: offer,
                order: index + 1,
                sent: offer.bidderId == widget.actor,
                onOpen: () async {
                  await context.push(
                    '/browse/account/offers/${Uri.encodeComponent(offer.id)}',
                  );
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
            if (_failed)
              ErrorState(
                message: context.t('inboxLoadFailed'),
                onRetry: () => _load(reset: false),
              ),
            if (!_loading && !_failed && _items.isEmpty)
              EmptyState(
                icon: Icons.handshake_outlined,
                title: context.t('noOffers'),
              ),
            if (!_loading && !_failed && _cursor != null)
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

class _OfferSummary extends StatelessWidget {
  const _OfferSummary({
    required this.offer,
    required this.order,
    required this.sent,
    required this.onOpen,
  });

  final RentalOffer offer;
  final int order;
  final bool sent;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final numbers = MaterialLocalizations.of(context);
    final revision = offer.acceptedRevision ?? offer.revision;
    final accent = switch (offer.status) {
      RentalOfferStatus.accepted => colors.primary,
      RentalOfferStatus.pending ||
      RentalOfferStatus.countered => colors.tertiary,
      _ => colors.onSurfaceVariant,
    };
    // Summaries omit terms. Keep identifiers in navigation and fetch
    // the complete revision history only when the participant opens an offer.
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
                      sent ? Icons.north_east : Icons.south_west,
                      size: 20,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        children: [
                          Text(
                            context.t(
                              sent ? 'offerSentLabel' : 'offerReceivedLabel',
                            ),
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            numbers.formatDecimal(order),
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                    const DirectionalIcon(Icons.chevron_right),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Text(
                          context.t('offer_${offer.status.name}'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      context.t('contractVersion', {
                        'version': numbers.formatDecimal(revision),
                      }),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OfferDetail extends ConsumerStatefulWidget {
  const _OfferDetail({super.key, required this.id, required this.actor});
  final String id;
  final String actor;

  @override
  ConsumerState<_OfferDetail> createState() => _OfferDetailState();
}

class _OfferDetailState extends ConsumerState<_OfferDetail> {
  late Future<RentalOffer> _detail;
  RentalOfferCommand? _pending;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _detail = _get();
  }

  Future<RentalOffer> _get() => ref._offers((repo) => repo.get(widget.id));
  void _reload() => setState(() {
    _detail = _get();
  });

  Future<void> _confirm(RentalOffer offer, RentalOfferDecision decision) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t(_decisionLabel(decision))),
        content: Text(
          context.t('offerConfirmRevision', {'revision': offer.revision}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t(_decisionLabel(decision))),
          ),
        ],
      ),
    );
    if (mounted && accepted == true && !_busy && _pending == null) {
      await _send(
        RentalOfferCommand.decide(offer.id, offer.revision, decision),
      );
    }
  }

  Future<void> _send(RentalOfferCommand command) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _pending = command;
      _error = null;
    });
    try {
      await ref._offers((repo) => repo.send(command));
      if (mounted) {
        _pending = null;
        _reload();
      }
    } catch (error) {
      if (!mounted) return;
      _error = _errorKey(error);
      if (!_outcomeUncertain(error)) {
        _pending = null;
        _reload();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _counter(RentalOffer offer) async {
    await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _OfferEditor(actor: widget.actor, offer: offer),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<RentalOffer>(
    future: _detail,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ErrorState(
          message: context.t(
            snapshot.error is ConnectedApiException &&
                    (snapshot.error! as ConnectedApiException).status == 404
                ? 'offerUnavailable'
                : 'inboxLoadFailed',
          ),
          onRetry: _reload,
        );
      }
      final offer = snapshot.requireData;
      final disabled = _busy || _pending != null;
      final received = offer.mayRespond(widget.actor);
      final counter = offer.status == RentalOfferStatus.countered;
      final type = Theme.of(context).extension<AppTypography>()?.styles;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (received &&
              type != null &&
              MediaQuery.textScalerOf(context).scale(14) <= 18) ...[
            Text(
              context.t(counter ? 'negotiationStep' : 'ownerOfferReceived'),
              style: type.eyebrow.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.t(
                counter && offer.bidderId == widget.actor
                    ? 'ownerRepliedTitle'
                    : counter
                    ? 'counterOfferReceived'
                    : 'someoneWantsHome',
              ),
              style: type.hero.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.t(counter ? 'counterSubtitle' : 'replyNote'),
              style: type.heroSubtitle.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            context.t('offer_${offer.status.name}'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (offer.acceptedRevision case final int number)
            Text(context.t('offerAcceptedRevision', {'revision': number})),
          const SizedBox(height: 12),
          for (final revision in offer.revisions.reversed)
            _RevisionCard(
              revision: revision,
              own: revision.proposerId == widget.actor,
              current: revision.number == offer.revision,
            ),
          const SizedBox(height: 12),
          if (offer.status == RentalOfferStatus.accepted)
            OpenAcceptedOfferDraft(offerId: offer.id),
          if (offer.mayRespond(widget.actor)) ...[
            FilledButton(
              onPressed: disabled
                  ? null
                  : () => _confirm(offer, RentalOfferDecision.accept),
              child: Text(context.t('acceptOffer')),
            ),
            OutlinedButton(
              onPressed: disabled ? null : () => _counter(offer),
              child: Text(context.t('counterOfferButton')),
            ),
            TextButton(
              onPressed: disabled
                  ? null
                  : () => _confirm(offer, RentalOfferDecision.reject),
              child: Text(context.t('declineOffer')),
            ),
          ],
          if (offer.mayWithdraw(widget.actor))
            TextButton(
              onPressed: disabled
                  ? null
                  : () => _confirm(offer, RentalOfferDecision.withdraw),
              child: Text(context.t('offerWithdraw')),
            ),
          if (_error case final String key) Text(context.t(key)),
          if (_pending case final RentalOfferCommand command)
            OutlinedButton(
              onPressed: _busy ? null : () => _send(command),
              child: Text(context.t('offerRetryAction')),
            ),
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (!disabled)
            TextButton(
              onPressed: _reload,
              child: Text(context.t('offerRefresh')),
            ),
        ],
      );
    },
  );
}

class _RevisionCard extends StatelessWidget {
  const _RevisionCard({
    required this.revision,
    required this.own,
    required this.current,
  });
  final RentalOfferRevision revision;
  final bool own;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final terms = revision.terms;
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        radius: 22,
        tint: context.surfaces.card,
        tintOpacity: .8,
        blurSigma: 18,
        borderColor: current ? colors.primary : colors.outlineVariant,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t(own ? 'offerOwnRevision' : 'offerOtherRevision', {
                  'revision': dates.formatDecimal(revision.number),
                }),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: current ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.t('publicRentPrice', {
                  'amount': ltr(terms.monthlyRent),
                }),
                style:
                    (current
                            ? theme.textTheme.titleLarge
                            : theme.textTheme.titleMedium)
                        ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                context.t('startsOn', {
                  'date': dates.formatShortDate(terms.startsOn),
                }),
              ),
              if (terms.endsOn case final DateTime end)
                Text(
                  context.t('offerEndsOn', {
                    'date': dates.formatShortDate(end),
                  }),
                ),
              if (terms.notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(terms.notes),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OfferEditor extends ConsumerStatefulWidget {
  const _OfferEditor({required this.actor, this.listing, this.offer})
    : assert(listing != null || offer != null);
  final String actor;
  final PublicListing? listing;
  final RentalOffer? offer;

  @override
  ConsumerState<_OfferEditor> createState() => _OfferEditorState();
}

class _OfferEditorState extends ConsumerState<_OfferEditor> {
  late final _rent = TextEditingController(
    text:
        widget.offer?.current.terms.monthlyRent ??
        widget.listing?.monthlyRentJod,
  );
  late final _notes = TextEditingController(
    text: widget.offer?.current.terms.notes,
  );
  late DateTime? _start = widget.offer?.current.terms.startsOn;
  late DateTime? _end = widget.offer?.current.terms.endsOn;
  RentalOfferCommand? _pending;
  bool _busy = false;
  bool _stale = false;
  String? _error;

  @override
  void dispose() {
    _rent.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool start}) async {
    final date = await showDatePicker(
      context: context,
      initialDate: (start ? _start : _end) ?? _start ?? DateTime.now(),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (mounted && date != null) {
      setState(() {
        if (start) {
          _start = date;
        } else {
          _end = date;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (_busy ||
        _stale ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    if (_start == null) {
      setState(() => _error = 'offerInvalidTerms');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final terms = RentalOfferTerms(
        monthlyRent: _rent.text,
        startsOn: _start!,
        endsOn: _end,
        notes: _notes.text,
      );
      final offer = widget.offer;
      final command = _pending ??= offer == null
          ? RentalOfferCommand.create(widget.listing!.id, terms)
          : RentalOfferCommand.counter(offer.id, offer.revision, terms);
      final id = await ref._offers((repo) => repo.send(command));
      if (mounted) Navigator.of(context).pop(id);
    } catch (error) {
      if (!mounted) return;
      _error = _errorKey(error);
      if (!_outcomeUncertain(error)) {
        _pending = null;
        _stale = error is ConnectedApiException && error.status == 409;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasProfile =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    final title = widget.offer == null
        ? 'makeOfferTitle'
        : 'counterOfferButton';
    final locked = _busy || _pending != null || _stale;
    final dates = MaterialLocalizations.of(context);
    final fullHeader =
        hasProfile &&
        Theme.of(context).brightness == Brightness.light &&
        Theme.of(context).extension<AppTypography>() != null &&
        MediaQuery.textScalerOf(context).scale(14) <= 18 &&
        MediaQuery.sizeOf(context).height >= 560;
    final submit = FilledButton(
      onPressed: _busy || _stale ? null : _submit,
      child: Text(
        context.t(
          _pending != null
              ? 'offerRetryAction'
              : widget.offer == null
              ? 'sendOffer'
              : 'sendCounterOffer',
        ),
      ),
    );
    return Scaffold(
      appBar: fullHeader ? null : AppBar(title: Text(context.t(title))),
      bottomNavigationBar: fullHeader ? StickyActionBar(child: submit) : null,
      body: !hasProfile
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('offerSignInRequired'),
            )
          : Column(
              children: [
                if (fullHeader)
                  JourneyHeader(
                    title: context.t(title),
                    eyebrow: context.t(
                      widget.offer == null ? 'journeyOffer' : 'negotiationStep',
                    ),
                    heroTitle: context.t(
                      widget.offer == null
                          ? 'homeOnYourTermsTitle'
                          : 'sendCounterOffer',
                    ),
                    subtitle: widget.offer == null
                        ? context.t('offerSubtitle')
                        : null,
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                if (widget.listing case final PublicListing listing) ...[
                  ConnectedSurface(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listing.title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            listing.city,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                TextField(
                  controller: _rent,
                  enabled: !locked,
                  maxLength: 14,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.t('priceLabelField'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: !locked,
                  title: Text(context.t('moveInDate')),
                  subtitle: _start == null
                      ? null
                      : Text(dates.formatShortDate(_start!)),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: locked ? null : () => _pick(start: true),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: !locked,
                  title: Text(context.t('offerEndOptional')),
                  subtitle: _end == null
                      ? null
                      : Text(dates.formatShortDate(_end!)),
                  trailing: _end == null
                      ? const Icon(Icons.calendar_today_outlined)
                      : IconButton(
                          tooltip: context.t('offerClearEnd'),
                          onPressed: locked
                              ? null
                              : () => setState(() => _end = null),
                          icon: const Icon(Icons.clear),
                        ),
                  onTap: locked ? null : () => _pick(start: false),
                ),
                const SizedBox(height: 12),
                ExcludeSemantics(
                  child: Text(
                    context.t('offerNotesOptional'),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: context.t('offerNotesOptional'),
                  child: TextField(
                    controller: _notes,
                    enabled: !locked,
                    maxLength: 2000,
                    maxLines: 3,
                  ),
                ),
                const SizedBox(height: 16),
                if (!fullHeader) submit,
                if (_busy) const Center(child: CircularProgressIndicator()),
                if (_error case final String key) Text(context.t(key)),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
