import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/owner_listings_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../auth/connected_account_screen.dart';
import '../auth/simulated_verification_screen.dart';
import 'connected_listing_gallery.dart';
import 'owner_listing_discovery_screen.dart';
import 'listing_prices.dart';

String _status(BuildContext context, OwnerListingStatus status) =>
    context.t('ownerStatus_${status.name}');

String _actionError(Object error) => switch (error) {
  FormatException() ||
  ConnectedApiException(status: 400) => 'ownerInvalidDraft',
  ConnectedApiException(status: 403) => 'ownerForbidden',
  ConnectedApiException(status: 404) => 'ownerUnavailable',
  ConnectedApiException(status: 409) => 'ownerConflict',
  ConnectedApiException(status: 429) => 'connectedTryLater',
  _ => 'connectedAccountError',
};

extension on WidgetRef {
  Future<T> _ownerRequest<T>(Future<T> Function(OwnerListingsRepository) run) {
    if (read(connectedAccountProvider)?.profile?.isLessor != true) {
      return Future.error(const ConnectedApiException(403));
    }
    return read(
      connectedAccountProvider.notifier,
    ).runAuthenticated(() => run(read(ownerListingsRepositoryProvider)));
  }
}

class _LessorPage extends ConsumerWidget {
  const _LessorPage({required this.title, required this.builder});
  final String title;
  final Widget Function(ConnectedProfile) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(connectedAccountProvider)?.profile;
    if (profile?.isLessor == true) return builder(profile!);
    return Scaffold(
      appBar: AppBar(title: Text(context.t(title))),
      body: EmptyState(
        icon: Icons.lock_outline,
        title: context.t('ownerForbidden'),
        action: FilledButton(
          onPressed: () => context.go('/browse/account'),
          child: Text(context.t('connectedAccountTitle')),
        ),
      ),
    );
  }
}

class ConnectedOwnerListingsScreen extends StatelessWidget {
  const ConnectedOwnerListingsScreen({super.key});

  @override
  Widget build(BuildContext context) => _LessorPage(
    title: 'myListings',
    builder: (profile) => _OwnerListingsPage(key: ObjectKey(profile)),
  );
}

class _OwnerListingsPage extends ConsumerStatefulWidget {
  const _OwnerListingsPage({super.key});

  @override
  ConsumerState<_OwnerListingsPage> createState() => _OwnerListingsPageState();
}

class _OwnerListingsPageState extends ConsumerState<_OwnerListingsPage> {
  final _listings = <OwnedListing>[];
  String? _cursor;
  OwnerListingStatus? _statusFilter;
  bool _loading = false;
  bool _failed = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (_loading && !reset) return;
    final request = ++_request;
    setState(() {
      if (reset) {
        _cursor = null;
        _listings.clear();
      }
      _failed = false;
      _loading = true;
    });
    try {
      final page = await ref._ownerRequest(
        (repository) => repository.list(cursor: _cursor, status: _statusFilter),
      );
      if (!mounted || request != _request) return;
      setState(() {
        _listings.addAll(page.items);
        _cursor = page.nextCursor;
      });
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _open(String? id) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => id == null ? _editor(null) : _detail(id),
      ),
    );
    if (mounted) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('myListings'))),
    body: RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          FilledButton.icon(
            onPressed: () => _open(null),
            icon: const Icon(Icons.add),
            label: Text(context.t('ownerNewDraft')),
          ),
          DropdownButton<OwnerListingStatus?>(
            value: _statusFilter,
            isExpanded: true,
            hint: Text(context.t('ownerAllStatuses')),
            items: [
              DropdownMenuItem(
                value: null,
                child: Text(context.t('ownerAllStatuses')),
              ),
              for (final status in OwnerListingStatus.values)
                DropdownMenuItem(
                  value: status,
                  child: Text(_status(context, status)),
                ),
            ],
            onChanged: (status) {
              setState(() => _statusFilter = status);
              _load(reset: true);
            },
          ),
          for (final item in _listings)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.listing.title),
              subtitle: Text(
                '${item.listing.city} · ${_status(context, item.status)}',
              ),
              trailing: const DirectionalIcon(Icons.chevron_right),
              onTap: () => _open(item.listing.id),
            ),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_failed)
            ErrorState(
              message: context.t('publicLoadError'),
              onRetry: () => _load(reset: false),
            ),
          if (!_loading && !_failed && _listings.isEmpty)
            EmptyState(
              icon: Icons.home_work_outlined,
              title: context.t('ownerNoListings'),
            ),
          if (!_loading && !_failed && _cursor != null)
            OutlinedButton(
              onPressed: () => _load(reset: false),
              child: Text(context.t('publicLoadMore')),
            ),
        ],
      ),
    ),
  );
}

Widget _detail(String id) => _LessorPage(
  title: 'publicListingDetails',
  builder: (profile) => _OwnerDetail(
    key: ObjectKey(profile),
    id: id,
    verified: profile.isVerified,
  ),
);

enum _ListingAction { publish, archive, markRented }

class _OwnerDetail extends ConsumerStatefulWidget {
  const _OwnerDetail({super.key, required this.id, required this.verified});
  final String id;
  final bool verified;

  @override
  ConsumerState<_OwnerDetail> createState() => _OwnerDetailState();
}

class _OwnerDetailState extends ConsumerState<_OwnerDetail> {
  late Future<OwnedListing> _listing;
  bool _busy = false;
  String? _errorKey;

  @override
  void initState() {
    super.initState();
    _listing = ref._ownerRequest((repository) => repository.get(widget.id));
  }

  void _refresh() => setState(() {
    _listing = ref._ownerRequest((repository) => repository.get(widget.id));
  });

  Future<void> _edit(OwnedListing listing) async {
    final saved = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => _editor(listing)));
    if (mounted && saved == true) _refresh();
  }

  Future<void> _transition(_ListingAction action) async {
    if (_busy) return;
    final (title, explanation) = switch (action) {
      _ListingAction.publish => ('publishListing', 'ownerConfirmPublish'),
      _ListingAction.archive => ('ownerArchive', 'ownerConfirmArchive'),
      _ListingAction.markRented => (
        'ownerMarkRented',
        'ownerConfirmMarkRented',
      ),
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t(title)),
        content: Text(context.t(explanation)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t(title)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await ref._ownerRequest(
        (repository) => switch (action) {
          _ListingAction.publish => repository.publish(widget.id),
          _ListingAction.archive => repository.archive(widget.id),
          _ListingAction.markRented => repository.markRented(widget.id),
        },
      );
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) {
        setState(() => _errorKey = _actionError(error));
        if (error is! ConnectedApiException ||
            error.status == 404 ||
            error.status >= 500) {
          _refresh();
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('publicListingDetails'))),
    body: FutureBuilder<OwnedListing>(
      future: _listing,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorState(
            message: context.t(_actionError(snapshot.error!)),
            onRetry: _refresh,
          );
        }
        final item = snapshot.requireData;
        final listing = item.listing;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              listing.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(_status(context, item.status)),
            const SizedBox(height: 12),
            Text(listing.city),
            Text(context.t('ownerPrivateAddress')),
            Text(item.address),
            const SizedBox(height: 12),
            ListingPrices(listing: listing),
            if (listing.description case final String description)
              Text(description),
            const SizedBox(height: 16),
            if (ref.watch(connectedAccountProvider)?.profile?.id
                case final String actorId) ...[
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => OwnerListingDiscoveryScreen(
                            actorId: actorId,
                            listingId: widget.id,
                          ),
                        ),
                      ),
                icon: const Icon(Icons.map_outlined),
                label: Text(context.t('mapListingDiscovery')),
              ),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => OwnerListingGallery(
                            actorId: actorId,
                            listingId: widget.id,
                            canUpload:
                                item.status == OwnerListingStatus.draft ||
                                item.status == OwnerListingStatus.available,
                          ),
                        ),
                      ),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(context.t('listingPhotosTitle')),
              ),
              if (demoOwnershipEnabled &&
                  item.status != OwnerListingStatus.archived)
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                SimulatedVerificationScreen.ownership(
                                  actor: actorId,
                                  listingId: widget.id,
                                ),
                          ),
                        ),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(context.t('demoOwnershipTitle')),
                ),
            ],
            if (item.status == OwnerListingStatus.draft) ...[
              OutlinedButton(
                onPressed: _busy ? null : () => _edit(item),
                child: Text(context.t('editListing')),
              ),
              if (widget.verified)
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _transition(_ListingAction.publish),
                  child: Text(context.t('publishListing')),
                )
              else
                Text(context.t('ownerVerificationRequired')),
            ],
            if (item.status == OwnerListingStatus.reserved && widget.verified)
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _transition(_ListingAction.markRented),
                child: Text(context.t('ownerMarkRented')),
              ),
            if (item.canArchive)
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _transition(_ListingAction.archive),
                child: Text(context.t('ownerArchive')),
              ),
            if (_busy) const Center(child: CircularProgressIndicator()),
            if (_errorKey case final String key) Text(context.t(key)),
          ],
        );
      },
    ),
  );
}

Widget _editor(OwnedListing? item) => _LessorPage(
  title: item == null ? 'ownerNewDraft' : 'editListingTitle',
  builder: (profile) => _OwnerDraftEditor(key: ObjectKey(profile), item: item),
);

class _OwnerDraftEditor extends ConsumerStatefulWidget {
  const _OwnerDraftEditor({super.key, this.item});
  final OwnedListing? item;

  @override
  ConsumerState<_OwnerDraftEditor> createState() => _OwnerDraftEditorState();
}

class _OwnerDraftEditorState extends ConsumerState<_OwnerDraftEditor> {
  late final _title = TextEditingController(text: widget.item?.listing.title);
  late final _city = TextEditingController(text: widget.item?.listing.city);
  late final _address = TextEditingController(text: widget.item?.address);
  late final _description = TextEditingController(
    text: widget.item?.listing.description,
  );
  late final _rent = TextEditingController(
    text: widget.item?.listing.monthlyRentJod,
  );
  late final _sale = TextEditingController(
    text: widget.item?.listing.salePriceJod,
  );
  late var _purpose = widget.item?.listing.purpose ?? PublicListingPurpose.rent;
  bool _busy = false;
  bool _createUncertain = false;
  String? _errorKey;

  @override
  void dispose() {
    for (final field in [_title, _city, _address, _description, _rent, _sale]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || _createUncertain) return;
    final id = widget.item?.listing.id;
    final draft = OwnerDraft(
      title: _title.text,
      city: _city.text,
      address: _address.text,
      description: _description.text,
      purpose: _purpose,
      rent: _rent.text,
      sale: _sale.text,
    );
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await ref._ownerRequest((repository) => repository.save(draft, id: id));
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final uncertain =
          error is! FormatException &&
          (error is! ConnectedApiException || error.status >= 500);
      setState(() {
        _createUncertain = id == null && uncertain;
        _errorKey = _createUncertain
            ? 'ownerCreateUncertain'
            : _actionError(error);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String key,
    int length, {
    bool price = false,
    bool multiline = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: controller,
      enabled: !_busy,
      maxLength: length,
      minLines: multiline ? 3 : 1,
      maxLines: multiline ? 5 : 1,
      keyboardType: price
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(
        labelText: context.t(key),
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        context.t(widget.item == null ? 'ownerNewDraft' : 'editListingTitle'),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _field(_title, 'titleLabel', 200),
        _field(_city, 'publicCity', 100),
        _field(_address, 'ownerPrivateAddress', 500),
        _field(_description, 'descriptionLabel', 4000, multiline: true),
        DropdownButtonFormField<PublicListingPurpose>(
          initialValue: _purpose,
          decoration: InputDecoration(labelText: context.t('publicPurpose')),
          items: [
            for (final purpose in PublicListingPurpose.values)
              DropdownMenuItem(
                value: purpose,
                child: Text(
                  context.t(switch (purpose) {
                    PublicListingPurpose.rent => 'publicRent',
                    PublicListingPurpose.sale => 'publicSale',
                    PublicListingPurpose.both => 'ownerPurposeBoth',
                  }),
                ),
              ),
          ],
          onChanged: _busy
              ? null
              : (purpose) {
                  if (purpose != null) setState(() => _purpose = purpose);
                },
        ),
        const SizedBox(height: 12),
        if (_purpose != PublicListingPurpose.sale)
          _field(_rent, 'priceLabelField', 14, price: true),
        if (_purpose != PublicListingPurpose.rent)
          _field(_sale, 'ownerSalePrice', 16, price: true),
        FilledButton(
          onPressed: _busy || _createUncertain ? null : _save,
          child: Text(
            context.t(widget.item == null ? 'ownerSaveDraft' : 'saveChanges'),
          ),
        ),
        if (_busy) const Center(child: CircularProgressIndicator()),
        if (_errorKey case final String key) Text(context.t(key)),
      ],
    ),
  );
}
