import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/private_inbox_repository.dart';
import '../../data/repositories/rental_offers_repository.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/listing_discovery_repository.dart';
import '../../data/repositories/listing_gallery_repository.dart';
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

class ConnectedOwnerHomeScreen extends StatelessWidget {
  const ConnectedOwnerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) => _LessorPage(
    title: 'myListings',
    builder: (profile) =>
        _OwnerListingsPage(key: ObjectKey(profile), home: profile),
  );
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool highlighted;
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: dark
              ? (highlighted ? colors.primaryContainer : colors.surface)
              : highlighted
              ? AppColors.badgeGreenBg
              : AppColors.card,
          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
          border: Border.all(
            color: dark
                ? colors.outlineVariant
                : highlighted
                ? AppColors.green
                : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: dark ? colors.primary : AppColors.green,
              size: 20,
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: context.type.hero.copyWith(
                fontSize: 22,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: context.type.small.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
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
  const _OwnerListingsPage({super.key, this.home});
  final ConnectedProfile? home;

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
    _refreshHome();
  }

  RentalOfferPage? _offers;
  bool _hasUnread = false;

  Future<void> _refreshHome() async {
    final listings = _load(reset: true);
    if (widget.home == null) return listings;
    final request = _request;
    final auth = ref.read(connectedAccountProvider.notifier);
    final offers = ref.read(rentalOffersRepositoryProvider);
    final inbox = ref.read(privateInboxRepositoryProvider);
    await Future.wait([
      listings,
      auth
          .runAuthenticated(() => offers.list())
          .then<void>(
            (page) {
              if (mounted && request == _request) {
                setState(() => _offers = page);
              }
            },
            onError: (Object _) {
              // Unknown counts are shown as a dash. The card still opens the full queue.
              if (mounted && request == _request) {
                setState(() => _offers = null);
              }
            },
          ),
      auth
          .runAuthenticated(() => inbox.list(unreadOnly: true))
          .then<void>(
            (page) {
              if (mounted && request == _request) {
                setState(() => _hasUnread = page.items.isNotEmpty);
              }
            },
            onError: (Object _) {
              if (mounted && request == _request) {
                setState(() => _hasUnread = false);
              }
            },
          ),
    ]);
  }

  Future<void> _visit(String area) async {
    await context.push<void>('/browse/account/$area');
    if (mounted) await _refreshHome();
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

  Future<void> _open(
    String? id, {
    bool edit = false,
    _ListingAction? action,
  }) async {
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
        MaterialPageRoute(
          builder: (_) => _detail(target, owner, edit: edit, action: action),
        ),
      );
    }
    if (mounted) await _refreshHome();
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

  Widget _badge(OwnedListing item) {
    final (bg, fg) = switch (item.status) {
      OwnerListingStatus.available || OwnerListingStatus.rented => (
        AppColors.badgeGreenBg,
        AppColors.badgeGreenText,
      ),
      OwnerListingStatus.reserved => (
        AppColors.badgeAmberBg,
        AppColors.badgeAmberText,
      ),
      _ => (AppColors.segmentBg, AppColors.textMuted),
    };
    return AppBadge(
      label: _status(context, item.status),
      background: bg,
      foreground: fg,
    );
  }

  Widget _preview(OwnedListing item) {
    final listing = item.listing;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final row = Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          child: SizedBox.square(
            dimension: 52,
            child: ListingImagePlaceholder(
              height: 52,
              variant: listing.id.codeUnits.fold<int>(0, (a, b) => a + b),
              photoUrl: _cover(item),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                listing.title,
                style: context.type.cardTitleMedium.copyWith(
                  color: colors.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              DefaultTextStyle(
                style: context.type.small.copyWith(
                  color: dark ? colors.primary : AppColors.rustText,
                ),
                child:
                    listing.monthlyRentJod == null &&
                        listing.salePriceJod == null
                    ? Text(listing.city)
                    : ListingPrices(listing: listing),
              ),
              if (compact) ...[const SizedBox(height: 6), _badge(item)],
            ],
          ),
        ),
        if (!compact) ...[const SizedBox(width: 8), _badge(item)],
      ],
    );
    return InkWell(
      onTap: () => _open(listing.id),
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      child: dark
          ? GlassSurface(
              tint: colors.surface,
              padding: const EdgeInsets.all(10),
              child: row,
            )
          : InfoCard(padding: const EdgeInsets.all(10), child: row),
    );
  }

  Widget _dashboard(ConnectedProfile owner) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final pending = _offers?.items
        .where((offer) => offer.lessorId == owner.id && offer.isOpen)
        .length;
    const gutter = AppDimens.screenPadding;
    return Scaffold(
      backgroundColor: dark ? colors.surface : AppColors.sand,
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: context.t('ownerNewDraft'),
        backgroundColor: AppColors.rust,
        onPressed: () => _open(null),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshHome,
        color: AppColors.green,
        backgroundColor: AppColors.card,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: [
            Container(
              color: dark ? colors.surfaceContainer : AppColors.card,
              padding: EdgeInsets.fromLTRB(
                gutter,
                MediaQuery.paddingOf(context).top + 12,
                gutter,
                20,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t('ownerWelcomeBack', {
                            'name': owner.fullName.isEmpty
                                ? context.t('roleOwner')
                                : owner.fullName,
                          }),
                          style: context.type.sectionHeading.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.t('ownerHomeSubtitle'),
                          style: context.type.small.copyWith(
                            color: dark ? colors.primary : AppColors.rustText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.t('navExplore'),
                    icon: const Icon(Icons.explore_outlined),
                    onPressed: () => context.go('/browse?explore=1'),
                  ),
                  Semantics(
                    button: true,
                    label: context.t('navNotifications'),
                    child: GlassCircle(
                      tint: dark
                          ? colors.surfaceContainerHighest
                          : AppColors.surfaceMuted,
                      tintOpacity: 1,
                      onTap: () => _visit('notifications'),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            Icons.notifications_none,
                            color: colors.onSurface,
                          ),
                          if (_hasUnread)
                            const Positioned(
                              right: -4,
                              top: -4,
                              child: CircleAvatar(
                                radius: 5,
                                backgroundColor: AppColors.badgeDot,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(gutter, 18, gutter, 160),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              icon: Icons.home_work_outlined,
                              label: context.t('myListings'),
                              value: _loading || _failed
                                  ? '—'
                                  : '${_listings.length}${_cursor == null ? "" : "+"}',
                              onTap: () => _visit('listings'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.local_offer_outlined,
                              label: context.t('pendingOffersCount'),
                              value:
                                  pending == null ||
                                      (pending == 0 &&
                                          _offers?.nextCursor != null)
                                  ? '—'
                                  : '$pending${_offers?.nextCursor == null ? "" : "+"}',
                              highlighted: (pending ?? 0) > 0,
                              onTap: () => _visit('offers'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.t('yourListingsSection'),
                              style: context.type.sectionHeading.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          if (_listings.isNotEmpty)
                            TextButton(
                              onPressed: () => _visit('listings'),
                              child: Text(context.t('viewAll')),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_loading)
                        const Center(child: CircularProgressIndicator())
                      else if (_failed)
                        ErrorState(
                          message: context.t('publicLoadError'),
                          onRetry: _refreshHome,
                        )
                      else if (_listings.isEmpty)
                        EmptyState(
                          icon: Icons.home_work_outlined,
                          title: context.t('addAListingPrompt'),
                          action: FilledButton(
                            onPressed: () => _open(null),
                            child: Text(context.t('addAListing')),
                          ),
                        )
                      else
                        for (final item in _listings.take(3))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _preview(item),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.home case final owner?) return _dashboard(owner);
    final verified =
        ref.watch(connectedAccountProvider)?.profile?.isVerified == true;
    final compact =
        MediaQuery.sizeOf(context).width < 390 ||
        MediaQuery.textScalerOf(context).scale(14) > 16;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      backgroundColor: theme.brightness == Brightness.dark
          ? colors.surface
          : AppColors.sand,
      appBar: theme.brightness == Brightness.dark
          ? AppBar(title: Text(context.t('myListings')))
          : GlassAppBar(title: context.t('myListings')),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        AppDimens.inputRadiusLarge,
                                      ),
                                      child: SizedBox.square(
                                        dimension: 76,
                                        child: ListingImagePlaceholder(
                                          height: 76,
                                          variant: item.listing.id.codeUnits
                                              .fold<int>(0, (a, b) => a + b),
                                          photoUrl: _cover(item),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.listing.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.type.sectionHeading
                                                .copyWith(
                                                  color: colors.onSurface,
                                                ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(item.listing.city),
                                          const SizedBox(height: 6),
                                          DefaultTextStyle.merge(
                                            style: TextStyle(
                                              color:
                                                  theme.brightness ==
                                                      Brightness.dark
                                                  ? colors.primary
                                                  : AppColors.rustText,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            child: ListingPrices(
                                              listing: item.listing,
                                            ),
                                          ),
                                          if (compact) ...[
                                            const SizedBox(height: 6),
                                            _badge(item),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (!compact) ...[
                                      const SizedBox(width: 8),
                                      _badge(item),
                                    ],
                                  ],
                                ),
                                if (item.canArchive ||
                                    item.status ==
                                        OwnerListingStatus.archived ||
                                    (verified &&
                                        item.status ==
                                            OwnerListingStatus.reserved)) ...[
                                  const SizedBox(height: 14),
                                  const Divider(height: 1),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 6,
                                    children: [
                                      if (item.canArchive) ...[
                                        IconButton.filledTonal(
                                          icon: const Icon(Icons.edit_outlined),
                                          tooltip: context.t('editListing'),
                                          onPressed: () => _open(
                                            item.listing.id,
                                            edit: true,
                                          ),
                                        ),
                                        IconButton.filledTonal(
                                          icon: const Icon(
                                            Icons.archive_outlined,
                                          ),
                                          tooltip: context.t('ownerArchive'),
                                          onPressed: () => _open(
                                            item.listing.id,
                                            action: _ListingAction.archive,
                                          ),
                                        ),
                                      ],
                                      if (item.status ==
                                          OwnerListingStatus.archived)
                                        IconButton.filledTonal(
                                          icon: const Icon(
                                            Icons.unarchive_outlined,
                                          ),
                                          tooltip: context.t(
                                            'unarchiveListing',
                                          ),
                                          onPressed: () => _open(
                                            item.listing.id,
                                            action: _ListingAction.unarchive,
                                          ),
                                        ),
                                      if (verified &&
                                          item.status ==
                                              OwnerListingStatus.draft)
                                        OutlinedButton(
                                          onPressed: () => _open(
                                            item.listing.id,
                                            action: _ListingAction.publish,
                                          ),
                                          child: Text(
                                            context.t('publishListing'),
                                          ),
                                        ),
                                      if (verified &&
                                          item.status ==
                                              OwnerListingStatus.reserved)
                                        OutlinedButton(
                                          onPressed: () => _open(
                                            item.listing.id,
                                            action: _ListingAction.markRented,
                                          ),
                                          child: Text(
                                            context.t('ownerMarkRented'),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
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

Widget _detail(
  String id,
  String owner, {
  required bool edit,
  _ListingAction? action,
}) => _LessorPage(
  owner: owner,
  title: 'publicListingDetails',
  builder: (profile) => _OwnerDetail(
    key: ObjectKey(profile),
    id: id,
    verified: profile.isVerified,
    edit: edit,
    action: action,
  ),
);

enum _ListingAction { publish, archive, markRented, unpublish, unarchive }

class _OwnerDetail extends ConsumerStatefulWidget {
  const _OwnerDetail({
    super.key,
    required this.id,
    required this.verified,
    required this.edit,
    this.action,
  });
  final bool edit;
  final _ListingAction? action;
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
    if (widget.edit || widget.action != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openActionWhenReady(),
      );
    }
  }

  Future<void> _openActionWhenReady() async {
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
    if (widget.action case final action?) {
      // Refresh the listing before prompting. Its state may have changed since the list loaded.
      final allowed = switch (action) {
        _ListingAction.publish =>
          widget.verified && item.status == OwnerListingStatus.draft,
        _ListingAction.archive => item.canArchive,
        _ListingAction.unarchive => item.status == OwnerListingStatus.archived,
        _ListingAction.markRented =>
          widget.verified && item.status == OwnerListingStatus.reserved,
        _ListingAction.unpublish => item.status == OwnerListingStatus.available,
      };
      if (allowed) {
        await _transition(
          action,
          preview: action == _ListingAction.publish ? item.listing : null,
        );
      }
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

typedef PickedDraftPhoto = ({Uint8List bytes, String contentType});

const _maxDraftPhotoBytes = 5 * 1024 * 1024;

String? _detectDraftPhotoType(Uint8List bytes) {
  if (bytes.length < 8) return null;
  if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  return null;
}

/// Injectable photo picker used by photo-first listing creation.
final draftPhotoPickerProvider = Provider<Future<PickedDraftPhoto?> Function()>(
  (_) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 92,
    );
    if (file == null) return null;
    if (await file.length() > _maxDraftPhotoBytes) {
      throw const FormatException();
    }
    final bytes = await file.readAsBytes();
    final type = _detectDraftPhotoType(bytes);
    if (bytes.length > _maxDraftPhotoBytes || type == null) {
      throw const FormatException();
    }
    return (bytes: bytes, contentType: type);
  },
);

class _PendingDraftPhoto {
  _PendingDraftPhoto({
    required this.bytes,
    required this.contentType,
    required this.key,
  });
  final Uint8List bytes;
  final String contentType;
  final String key;
  String? uploadedId;
}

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
  bool _amenitiesEdited = false;
  bool _loadingAmenities = false;
  bool _amenitiesFailed = false;
  OwnedListingDiscovery? _discovery;
  final _amenities = <String>{};
  final _pendingPhotos = <_PendingDraftPhoto>[];
  String? _photoErrorKey;

  Future<void> _pickLocalPhoto() async {
    if (_busy || _createUncertain || _pendingPhotos.length >= 10) return;
    setState(() => _photoErrorKey = null);
    try {
      final picked = await ref.read(draftPhotoPickerProvider)();
      if (picked == null || !mounted) return;
      setState(() {
        _pendingPhotos.add(
          _PendingDraftPhoto(
            bytes: picked.bytes,
            contentType: picked.contentType,
            key: newConnectedCommandKey(),
          ),
        );
      });
    } on FormatException {
      if (mounted) setState(() => _photoErrorKey = 'listingPhotosInvalid');
    } catch (_) {
      if (mounted) setState(() => _photoErrorKey = 'connectedAccountError');
    }
  }

  void _makePendingCover(int index) {
    if (_busy || index <= 0 || index >= _pendingPhotos.length) return;
    setState(() {
      final chosen = _pendingPhotos.removeAt(index);
      _pendingPhotos.insert(0, chosen);
    });
  }

  void _removePendingPhoto(int index) {
    if (_busy || index < 0 || index >= _pendingPhotos.length) return;
    setState(() => _pendingPhotos.removeAt(index));
  }

  Widget _photoFirstSection(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final actorId = ref.watch(connectedAccountProvider)?.profile?.id;
    final existingId = widget.item?.listing.id ?? _createdId;
    if (widget.item != null && actorId != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          maintainState: false,
          leading: Icon(Icons.photo_library_outlined, color: colors.primary),
          title: Text(
            context.t('photosSection'),
            style: context.type.cardTitleMedium.copyWith(
              color: colors.onSurface,
            ),
          ),
          children: [
            OwnerListingGallery(
              actorId: actorId,
              listingId: widget.item!.listing.id,
              canUpload: true,
              inline: true,
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.t('photosSection'),
          style: context.type.cardTitleMedium.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 104,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              if (_pendingPhotos.length < 10)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: InkWell(
                    key: const ValueKey('owner-draft-add-photo'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: _busy || _createUncertain ? null : _pickLocalPhoto,
                    child: Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        color: dark ? context.surfaces.card : AppColors.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: dark
                              ? context.surfaces.borderSubtle
                              : AppColors.border,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              context.t('addPhoto'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.small.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              for (final (index, photo) in _pendingPhotos.indexed)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: Stack(
                    children: [
                      InkWell(
                        onTap: () => _makePendingCover(index),
                        borderRadius: BorderRadius.circular(16),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            photo.bytes,
                            width: 104,
                            height: 104,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      if (index == 0)
                        PositionedDirectional(
                          start: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.green.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              context.t('listingPhotosCover'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      PositionedDirectional(
                        top: 4,
                        end: 4,
                        child: Material(
                          color: Colors.black54,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _busy || photo.uploadedId != null
                                ? null
                                : () => _removePendingPhoto(index),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_photoErrorKey case final String err)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.t(err),
              style: context.type.small.copyWith(color: colors.error),
            ),
          )
        else if (existingId == null && _pendingPhotos.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.t('addPhoto'),
              style: context.type.small.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: 18),
      ],
    );
  }

  Future<void> _loadAmenities() async {
    final id = widget.item?.listing.id;
    if (id == null || _loadingAmenities || _discovery != null) return;
    setState(() {
      _loadingAmenities = true;
      _amenitiesFailed = false;
    });
    try {
      final repo = ref.read(listingDiscoveryRepositoryProvider);
      final details = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => repo.read(id));
      if (!mounted) return;
      setState(() {
        _discovery = details;
        _amenities.addAll(details.amenities);
      });
    } catch (_) {
      if (mounted) setState(() => _amenitiesFailed = true);
    } finally {
      if (mounted) setState(() => _loadingAmenities = false);
    }
  }

  Widget _chip(String label, bool selected, ValueChanged<bool> action) =>
      ChoiceChip(
        shape: const StadiumBorder(),
        showCheckmark: false,
        selectedColor: AppColors.green,
        label: Text(
          label,
          style: selected ? const TextStyle(color: Colors.white) : null,
        ),
        selected: selected,
        onSelected: _busy ? null : action,
      );

  Widget _numbers(String key, int? value, ValueChanged<int?> change) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.t(key), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final number in [0, 1, 2, 3, 4])
            _chip(
              '$number',
              value == number,
              (selected) => setState(() {
                change(selected ? number : null);
                _specsEdited = true;
              }),
            ),
          DropdownButton<int>(
            value: value != null && value > 4 ? value : null,
            hint: const Text('5+'),
            items: [
              for (var n = 5; n <= 20; n++)
                DropdownMenuItem(value: n, child: Text('$n')),
            ],
            onChanged: _busy
                ? null
                : (n) => setState(() {
                    change(n == value ? null : n);
                    _specsEdited = true;
                  }),
          ),
        ],
      ),
      const SizedBox(height: 12),
    ],
  );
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
      if (mounted && _amenitiesEdited) {
        final repo = ref.read(listingDiscoveryRepositoryProvider);
        final details = OwnedListingDiscovery(
          neighborhood: _discovery?.neighborhood ?? '',
          pin: _discovery?.pin,
          amenities: Set.of(_amenities),
        );
        await ref
            .read(connectedAccountProvider.notifier)
            .runAuthenticated(() => repo.save(savedId, details));
      }
      if (mounted && _pendingPhotos.isNotEmpty) {
        final gallery = ref.read(listingGalleryRepositoryProvider);
        for (final photo in _pendingPhotos) {
          if (photo.uploadedId != null) continue;
          final uploaded = await ref
              .read(connectedAccountProvider.notifier)
              .runAuthenticated(
                () => gallery.add(
                  savedId,
                  photo.bytes,
                  photo.contentType,
                  photo.key,
                ),
              );
          photo.uploadedId = uploaded.id;
        }
        final orderedIds = _pendingPhotos
            .map((p) => p.uploadedId)
            .whereType<String>()
            .toList(growable: false);
        if (orderedIds.length > 1) {
          await ref
              .read(connectedAccountProvider.notifier)
              .runAuthenticated(() => gallery.order(savedId, orderedIds));
        }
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
        _createUncertain = id == null && _createdId == null && uncertain;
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
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? context.surfaces.page
          : AppColors.sand,
      appBar: AppBar(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? context.surfaces.card
            : AppColors.card,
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
      bottomNavigationBar: _pricing
          ? null
          : SafeArea(
              minimum: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: FilledButton(
                onPressed: _busy ? null : () => _step(true),
                child: Text(context.t('continueLabel')),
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
                      _photoFirstSection(context),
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
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final type in listingPropertyTypes)
                                    _chip(
                                      context.t('mapPropertyType_$type'),
                                      _propertyType == type,
                                      (selected) => setState(() {
                                        _propertyType = selected ? type : null;
                                        _specsEdited = true;
                                      }),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            _numbers(
                              'bedroomsLabel',
                              _bedrooms,
                              (n) => _bedrooms = n,
                            ),
                            _numbers(
                              'bathroomsLabel',
                              _bathrooms,
                              (n) => _bathrooms = n,
                            ),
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
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(context.t('amenitiesFilter')),
                        onExpansionChanged: (open) {
                          if (open) _loadAmenities();
                        },
                        children: [
                          if (_loadingAmenities)
                            const LinearProgressIndicator()
                          else if (_amenitiesFailed)
                            ErrorState(
                              message: context.t('connectedAccountError'),
                              onRetry: _loadAmenities,
                            )
                          else if (widget.item == null || _discovery != null)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final key in listingAmenities)
                                    _chip(
                                      context.t('mapAmenity_$key'),
                                      _amenities.contains(key),
                                      (selected) => setState(() {
                                        selected
                                            ? _amenities.add(key)
                                            : _amenities.remove(key);
                                        _amenitiesEdited = true;
                                      }),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ] else ...[
                      Text(
                        [_title.text.trim(), _city.text.trim()].join(' · '),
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
