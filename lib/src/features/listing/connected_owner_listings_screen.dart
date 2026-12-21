import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/listing_discovery_repository.dart';
import '../../data/repositories/owner_listings_repository.dart';
import '../../data/repositories/jod.dart';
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
  const _LessorPage({required this.title, required this.builder, this.owner});
  final String? owner;
  final String title;
  final Widget Function(ConnectedProfile) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(connectedAccountProvider)?.profile;
    if (profile != null &&
        profile.isLessor &&
        (owner == null || profile.id == owner)) {
      return builder(profile);
    }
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

  Future<void> _open(String? id, {bool edit = false}) async {
    final owner = ref.read(connectedAccountProvider)?.profile?.id;
    if (owner == null) return;
    final navigator = Navigator.of(context);
    final target =
        id ??
        await navigator.push<String>(
          MaterialPageRoute(builder: (_) => _editor(null, owner)),
        );
    if (!mounted) return;
    if (target != null &&
        ref.read(connectedAccountProvider)?.profile?.id == owner) {
      await navigator.push<void>(
        MaterialPageRoute(builder: (_) => _detail(target, owner, edit: edit)),
      );
    }
    if (mounted) await _load(reset: true);
  }

  String? _cover(OwnedListing item) {
    final photo = item.listing.coverPhotoId;
    if (item.status != OwnerListingStatus.available ||
        photo == null ||
        photo.isEmpty) {
      return null;
    }
    return ref.watch(connectedApiProvider).resolve([
      'properties',
      item.listing.id,
      'photos',
      photo,
      'content',
    ]).toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('myListings'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => _open(null),
                  icon: const Icon(Icons.add),
                  label: Text(context.t('ownerNewDraft')),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final status in <OwnerListingStatus?>[
                        null,
                        ...OwnerListingStatus.values,
                      ])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            shape: const StadiumBorder(),
                            label: Text(
                              status == null
                                  ? context.t('ownerAllStatuses')
                                  : _status(context, status),
                            ),
                            selected: _statusFilter == status,
                            onSelected: (_) {
                              if (_statusFilter == status) return;
                              setState(() => _statusFilter = status);
                              _load(reset: true);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (final item in _listings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassSurface(
                      tint: colors.surface,
                      tintOpacity: .68,
                      blurSigma: 16,
                      borderColor: colors.outlineVariant,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _open(item.listing.id),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox.square(
                                  dimension: 72,
                                  child: ListingImagePlaceholder(
                                    variant: item.listing.id.codeUnits
                                        .fold<int>(0, (a, b) => a + b),
                                    borderRadius: BorderRadius.circular(16),
                                    photoUrl: _cover(item),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.listing.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      Text(item.listing.city),
                                      const SizedBox(height: 6),
                                      DefaultTextStyle.merge(
                                        style: TextStyle(
                                          color: colors.tertiary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        child: ListingPrices(
                                          listing: item.listing,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: colors.secondaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          child: Text(
                                            _status(context, item.status),
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                  color: colors
                                                      .onSecondaryContainer,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (item.status == OwnerListingStatus.draft ||
                                    item.status == OwnerListingStatus.available)
                                  IconButton.filledTonal(
                                    icon: const Icon(Icons.edit_outlined),
                                    tooltip: context.t('editListing'),
                                    onPressed: () =>
                                        _open(item.listing.id, edit: true),
                                  )
                                else
                                  const DirectionalIcon(Icons.chevron_right),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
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
      ),
    );
  }
}

Widget _detail(String id, String owner, {required bool edit}) => _LessorPage(
  owner: owner,
  title: 'publicListingDetails',
  builder: (profile) => _OwnerDetail(
    key: ObjectKey(profile),
    id: id,
    verified: profile.isVerified,
    edit: edit,
  ),
);

enum _ListingAction { publish, archive, markRented, unpublish, unarchive }

class _OwnerDetail extends ConsumerStatefulWidget {
  const _OwnerDetail({
    super.key,
    required this.id,
    required this.verified,
    required this.edit,
  });
  final bool edit;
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
    if (widget.edit) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openEditorWhenReady(),
      );
    }
  }

  Future<void> _openEditorWhenReady() async {
    final pending = _listing;
    final OwnedListing item;
    try {
      item = await pending;
    } catch (_) {
      // The detail FutureBuilder owns the error and retry UI.
      return;
    }
    if (!mounted ||
        _busy ||
        pending != _listing ||
        !ModalRoute.of(context)!.isCurrent) {
      return;
    }
    if (item.status == OwnerListingStatus.draft) {
      await _edit(item);
    } else if (item.status == OwnerListingStatus.available) {
      await _transition(_ListingAction.unpublish);
    }
  }

  void _refresh() => setState(() {
    _listing = ref._ownerRequest((repository) => repository.get(widget.id));
  });

  Future<void> _edit(OwnedListing listing) async {
    final owner = ref.read(connectedAccountProvider)?.profile?.id;
    if (owner == null) return;
    final saved = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => _editor(listing, owner)));
    if (mounted && saved == listing.listing.id) _refresh();
  }

  Future<void> _transition(
    _ListingAction action, {
    PublicListing? preview,
  }) async {
    if (_busy) return;
    final (title, explanation) = switch (action) {
      _ListingAction.unpublish => ('editListing', 'unpublishListingConfirm'),
      _ListingAction.unarchive => (
        'unarchiveListing',
        'unarchiveListingConfirm',
      ),
      _ListingAction.publish => ('publishListing', 'ownerConfirmPublish'),
      _ListingAction.archive => ('ownerArchive', 'ownerConfirmArchive'),
      _ListingAction.markRented => (
        'ownerMarkRented',
        'ownerConfirmMarkRented',
      ),
    };
    final owner = ref.read(connectedAccountProvider)?.profile?.id;
    if (owner == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final profile = ref.watch(connectedAccountProvider)?.profile;
          if (profile == null || !profile.isLessor || profile.id != owner) {
            return AlertDialog(
              content: Text(context.t('ownerForbidden')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.t('cancel')),
                ),
              ],
            );
          }
          return AlertDialog(
            title: Text(context.t(title)),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (preview != null) ...[
                  Text(
                    preview.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(preview.city),
                  ListingPrices(listing: preview),
                  if (preview.description case final d? when d.isNotEmpty)
                    Text(d),
                  const SizedBox(height: 16),
                  Text(
                    context.t('ownerReviewPrivacy'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Divider(height: 24),
                ],
                Text(context.t(explanation)),
              ],
            ),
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
          );
        },
      ),
    );
    if (!mounted ||
        confirmed != true ||
        _busy ||
        ref.read(connectedAccountProvider)?.profile?.id != owner) {
      return;
    }
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await ref._ownerRequest(
        (repository) => switch (action) {
          _ListingAction.unpublish => repository.unpublish(widget.id),
          _ListingAction.unarchive => repository.unarchive(widget.id),
          _ListingAction.publish => repository.publish(widget.id),
          _ListingAction.archive => repository.archive(widget.id),
          _ListingAction.markRented => repository.markRented(widget.id),
        },
      );
      if (!mounted) return;
      _refresh();
      if (action == _ListingAction.unpublish) {
        final draft = await _listing;
        if (mounted &&
            draft.status == OwnerListingStatus.draft &&
            ref.read(connectedAccountProvider)?.profile?.id == owner &&
            ModalRoute.of(context)!.isCurrent) {
          await _edit(draft);
        }
      }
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
                    : () async {
                        final updated = await Navigator.of(context).push<bool>(
                          MaterialPageRoute<bool>(
                            builder: (_) => OwnerListingDiscoveryScreen(
                              actorId: actorId,
                              listingId: widget.id,
                              canEdit:
                                  item.status == OwnerListingStatus.draft ||
                                  item.status == OwnerListingStatus.available ||
                                  item.status == OwnerListingStatus.reserved,
                            ),
                          ),
                        );
                        if (mounted && updated == true) _refresh();
                      },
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
            if (item.status == OwnerListingStatus.available)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _transition(_ListingAction.unpublish),
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.t('editListing')),
              ),
            if (item.status == OwnerListingStatus.archived)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _transition(_ListingAction.unarchive),
                icon: const Icon(Icons.unarchive_outlined),
                label: Text(context.t('unarchiveListing')),
              ),
            if (item.status == OwnerListingStatus.draft) ...[
              OutlinedButton(
                onPressed: _busy ? null : () => _edit(item),
                child: Text(context.t('editListing')),
              ),
              if (widget.verified)
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _transition(
                          _ListingAction.publish,
                          preview: listing,
                        ),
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

Widget _editor(OwnedListing? item, String owner) => _LessorPage(
  owner: owner,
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
  late final _areaSqm = TextEditingController(
    text: widget.item?.listing.areaSqm?.toString() ?? '',
  );
  late var _purpose = widget.item?.listing.purpose ?? PublicListingPurpose.rent;
  late String? _propertyType = widget.item?.listing.propertyType;
  late int? _bedrooms = widget.item?.listing.bedrooms;
  late int? _bathrooms = widget.item?.listing.bathrooms;
  bool _specsEdited = false;
  bool _specsLoading = false;
  late bool _specsLoaded = widget.item == null;
  bool _specsLoadFailed = false;
  String? _createdId;
  bool _busy = false;
  bool _createUncertain = false;
  bool _pricing = false;
  final _form = GlobalKey<FormState>();
  String? _errorKey;

  Future<void> _loadExistingSpecs() async {
    final existingId = widget.item?.listing.id;
    if (existingId == null || _specsLoading || _specsLoaded) return;
    setState(() {
      _specsLoading = true;
      _specsLoadFailed = false;
    });
    try {
      final discovery = ref.read(listingDiscoveryRepositoryProvider);
      final specs = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => discovery.readSpecs(existingId));
      if (!mounted) return;
      setState(() {
        _propertyType = specs.propertyType;
        _bedrooms = specs.bedrooms;
        _bathrooms = specs.bathrooms;
        _areaSqm.text = specs.areaSqm?.toString() ?? '';
        _specsLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _specsLoadFailed = true);
    } finally {
      if (mounted) setState(() => _specsLoading = false);
    }
  }

  @override
  void dispose() {
    for (final field in [
      _title,
      _city,
      _address,
      _description,
      _rent,
      _sale,
      _areaSqm,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  OwnedListingSpecs _draftSpecs() => OwnedListingSpecs(
    bedrooms: _bedrooms,
    bathrooms: _bathrooms,
    areaSqm: OwnedListingSpecs.parseOptionalInt(_areaSqm.text),
    propertyType: _propertyType,
  );

  Future<void> _save() async {
    if (_busy || _createUncertain || !_form.currentState!.validate()) return;
    final specs = _draftSpecs();
    if (_specsEdited && !specs.isValid) {
      setState(() => _errorKey = 'ownerInvalidSpecs');
      return;
    }
    FocusScope.of(context).unfocus();
    final id = widget.item?.listing.id ?? _createdId;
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
      final savedId = await ref._ownerRequest(
        (repository) => repository.save(draft, id: id),
      );
      if (savedId.trim().isEmpty) throw const FormatException();
      _createdId = savedId;
      if (_specsLoaded && (_specsEdited || (id == null && specs.hasAny))) {
        final discovery = ref.read(listingDiscoveryRepositoryProvider);
        await ref
            .read(connectedAccountProvider.notifier)
            .runAuthenticated(() => discovery.saveSpecs(savedId, specs));
      }
      if (mounted) Navigator.of(context).pop(savedId);
    } catch (error) {
      if (!mounted) return;
      // Field validation runs locally. A malformed success response may have
      // committed the creation, so the owner must check their listing inventory.
      final uncertain =
          error is! ConnectedApiException ||
          error.status >= 500 ||
          error.status == 408;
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
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      key: ValueKey(controller),
      controller: controller,
      enabled: !_busy && !_createUncertain,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (raw) {
        final value = raw?.trim() ?? '';
        if (value.isEmpty && !multiline) return context.t('ownerFieldRequired');
        if (price) {
          final amount = OwnerDraft.normalizePrice(value);
          if (parseJodFils(amount, allowSalePrice: controller == _sale) ==
              null) {
            return context.t('ownerPriceHelp', {
              'digits': controller == _sale ? 12 : 10,
            });
          }
        }
        if (value.runes.length > length) {
          return context.t('ownerFieldLimit', {'count': length});
        }
        return null;
      },
      maxLength: price ? null : length,
      minLines: multiline ? 3 : 1,
      maxLines: multiline ? 5 : 1,
      autocorrect: controller != _address,
      enableSuggestions: controller != _address,
      keyboardType: price
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(
        labelText: context.t(key),
        errorMaxLines: 6,
        helperMaxLines: 6,
        helperText: controller == _address
            ? context.t('ownerReviewPrivacy')
            : null,
        prefixIcon: Icon(
          controller == _address
              ? Icons.lock_outline
              : controller == _city
              ? Icons.location_city_outlined
              : controller == _title
              ? Icons.home_outlined
              : controller == _description
              ? Icons.notes_outlined
              : Icons.payments_outlined,
        ),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );

  void _step(bool pricing) {
    if (_busy || _createUncertain) return;
    if (pricing && !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _pricing = pricing;
      _errorKey = null;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: (!_pricing || _createUncertain) && !_busy,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && _pricing) _step(false);
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          context.t(widget.item == null ? 'ownerNewDraft' : 'editListingTitle'),
        ),
        automaticallyImplyLeading: !_busy,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: _busy
                ? null
                : _pricing
                ? 1
                : .5,
          ),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              key: ValueKey(_pricing),
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.t(
                        _pricing ? 'ownerPricingStep' : 'ownerDetailsStep',
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 20),
                    if (!_pricing) ...[
                      _field(_title, 'titleLabel', 200),
                      _field(_city, 'publicCity', 100),
                      _field(_address, 'ownerPrivateAddress', 500),
                      _field(
                        _description,
                        'descriptionLabel',
                        4000,
                        multiline: true,
                      ),
                      ExpansionTile(
                        dense: true,
                        maintainState: true,
                        visualDensity: VisualDensity.compact,
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 12),
                        title: Text(context.t('ownerSpecsHeading')),
                        onExpansionChanged: (open) {
                          if (open && widget.item != null && !_specsLoaded) {
                            _loadExistingSpecs();
                          }
                        },
                        children: [
                          if (_specsLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: LinearProgressIndicator(),
                            )
                          else if (_specsLoadFailed)
                            ErrorState(
                              message: context.t('connectedAccountError'),
                              onRetry: _loadExistingSpecs,
                            )
                          else ...[
                            DropdownButtonFormField<String?>(
                              key: ValueKey('type_$_propertyType'),
                              initialValue: _propertyType,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: context.t('mapPropertyType'),
                                border: const OutlineInputBorder(),
                              ),
                              items: [
                                DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text(context.t('specUnspecified')),
                                ),
                                for (final type in listingPropertyTypes)
                                  DropdownMenuItem<String?>(
                                    value: type,
                                    child: Text(
                                      context.t('mapPropertyType_$type'),
                                    ),
                                  ),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (value) => setState(() {
                                      _propertyType = value;
                                      _specsEdited = true;
                                    }),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<int?>(
                                    key: ValueKey('beds_$_bedrooms'),
                                    initialValue: _bedrooms,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: context.t('bedroomsLabel'),
                                      border: const OutlineInputBorder(),
                                    ),
                                    items: [
                                      DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text(
                                          context.t('specUnspecified'),
                                        ),
                                      ),
                                      DropdownMenuItem<int?>(
                                        value: 0,
                                        child: Text(context.t('specStudio')),
                                      ),
                                      for (var count = 1; count <= 20; count++)
                                        DropdownMenuItem<int?>(
                                          value: count,
                                          child: Text('$count'),
                                        ),
                                    ],
                                    onChanged: _busy
                                        ? null
                                        : (value) => setState(() {
                                            _bedrooms = value;
                                            _specsEdited = true;
                                          }),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: DropdownButtonFormField<int?>(
                                    key: ValueKey('baths_$_bathrooms'),
                                    initialValue: _bathrooms,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: context.t('bathroomsLabel'),
                                      border: const OutlineInputBorder(),
                                    ),
                                    items: [
                                      DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text(
                                          context.t('specUnspecified'),
                                        ),
                                      ),
                                      for (var count = 0; count <= 20; count++)
                                        DropdownMenuItem<int?>(
                                          value: count,
                                          child: Text('$count'),
                                        ),
                                    ],
                                    onChanged: _busy
                                        ? null
                                        : (value) => setState(() {
                                            _bathrooms = value;
                                            _specsEdited = true;
                                          }),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _areaSqm,
                              enabled: !_busy && !_createUncertain,
                              keyboardType: TextInputType.number,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              onChanged: (_) => _specsEdited = true,
                              validator: (raw) {
                                final parsed =
                                    OwnedListingSpecs.parseOptionalInt(
                                      raw ?? '',
                                    );
                                if (parsed != null &&
                                    (parsed < 10 || parsed > 10000)) {
                                  return context.t('ownerInvalidSpecs');
                                }
                                return null;
                              },
                              decoration: InputDecoration(
                                labelText: context.t('areaLabelField'),
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ],
                      ),
                      FilledButton(
                        onPressed: () => _step(true),
                        child: Text(context.t('continueLabel')),
                      ),
                    ] else ...[
                      Text(
                        [_title.text.trim(), _city.text.trim()].join(' Â· '),
                      ),
                      const SizedBox(height: 18),
                      DropdownButtonFormField<PublicListingPurpose>(
                        initialValue: _purpose,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: context.t('publicPurpose'),
                        ),
                        items: [
                          for (final purpose in PublicListingPurpose.values)
                            DropdownMenuItem(
                              value: purpose,
                              child: Text(
                                context.t(switch (purpose) {
                                  PublicListingPurpose.rent => 'publicRent',
                                  PublicListingPurpose.sale => 'publicSale',
                                  PublicListingPurpose.both =>
                                    'ownerPurposeBoth',
                                }),
                              ),
                            ),
                        ],
                        onChanged: _busy || _createUncertain
                            ? null
                            : (purpose) {
                                if (purpose != null) {
                                  setState(() => _purpose = purpose);
                                }
                              },
                      ),
                      const SizedBox(height: 18),
                      if (_purpose != PublicListingPurpose.sale)
                        _field(_rent, 'priceLabelField', 14, price: true),
                      if (_purpose != PublicListingPurpose.rent)
                        _field(_sale, 'ownerSalePrice', 16, price: true),
                      Text(
                        context.t('ownerNextSteps'),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      if (_errorKey case final key?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              context.t(key),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      FilledButton(
                        onPressed: _busy || _createUncertain ? null : _save,
                        child: Text(
                          context.t(
                            widget.item == null
                                ? 'ownerSaveDraft'
                                : 'saveChanges',
                          ),
                        ),
                      ),
                      if (_createUncertain)
                        OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(context.t('myListings')),
                        )
                      else
                        TextButton(
                          onPressed: _busy ? null : () => _step(false),
                          child: Text(context.t('back')),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
