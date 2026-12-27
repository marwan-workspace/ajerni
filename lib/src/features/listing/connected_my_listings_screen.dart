import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/connected_listing_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/owner_listing_repository.dart';

String ownerStatusLabel(BuildContext context, OwnerListingStatus status) => switch (status) {
  OwnerListingStatus.draft => context.t('statusDraft'),
  OwnerListingStatus.available => context.t('statusAvailable'),
  OwnerListingStatus.reserved => context.t('statusReserved'),
  OwnerListingStatus.rented => context.t('statusRented'),
  OwnerListingStatus.sold => context.t('statusSold'),
  OwnerListingStatus.archived => context.t('statusArchived'),
};

(Color, Color) ownerStatusColors(OwnerListingStatus status) => switch (status) {
  OwnerListingStatus.available || OwnerListingStatus.rented => (AppColors.badgeGreenBg, AppColors.badgeGreenText),
  OwnerListingStatus.reserved => (AppColors.badgeAmberBg, AppColors.badgeAmberText),
  _ => (AppColors.segmentBg, AppColors.textMuted),
};

String _ownerActionError(Object error, BuildContext context) {
  if (error is ConnectedApiException && error.status == 403) return context.t('ownerForbidden');
  return context.t('ownerActionFailed');
}

/// The lessor's own listings: status filter, create/edit drafts, and the
/// publish/archive/mark-rented lifecycle actions (handoff section 12).
class ConnectedMyListingsScreen extends ConsumerStatefulWidget {
  const ConnectedMyListingsScreen({super.key});

  @override
  ConsumerState<ConnectedMyListingsScreen> createState() => _ConnectedMyListingsScreenState();
}

class _ConnectedMyListingsScreenState extends ConsumerState<ConnectedMyListingsScreen> {
  OwnerListingStatus? _statusFilter;
  List<OwnedListing>? _listings;
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _failed;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _failed = null;
      _nextCursor = null;
    });
    try {
      final page = await ref.read(authControllerProvider.notifier).authenticated(
        (account) => OwnerListingRepository(account).list(status: _statusFilter),
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _listings = page.items;
        _nextCursor = page.nextCursor;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _failed = error;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null || _loadingMore) return;
    final generation = _generation;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(authControllerProvider.notifier).authenticated(
        (account) => OwnerListingRepository(account).list(cursor: cursor, status: _statusFilter),
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _listings = [...?_listings, ...page.items];
        _nextCursor = page.nextCursor;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_ownerActionError(error, context))));
    }
  }

  Future<void> _openEditor([String? id]) async {
    final changed = await context.push<bool>(id == null ? '/create-listing' : '/edit-listing/$id');
    if (changed == true) {
      ref.invalidate(ownedListingsProvider);
      _load();
    }
  }

  /// Pen-icon edit on a published listing: quietly unpublishes it to draft
  /// (the only status the backend allows editing title/address/price on),
  /// then opens the normal editor — no separate "unpublish" step for the owner.
  Future<void> _editPublished(OwnedListing listing) async {
    if (!await _confirm('unpublishListingConfirm')) return;
    try {
      await ref.read(authControllerProvider.notifier).authenticated(
        (account) => OwnerListingRepository(account).unpublish(listing.id),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_ownerActionError(error, context))));
      return;
    }
    ref.invalidate(ownedListingsProvider);
    ref.invalidate(listingsProvider);
    if (!mounted) return;
    await _openEditor(listing.id);
    if (!mounted) return;
    _load();
  }

  Future<void> _act(
    Future<void> Function(OwnerListingRepository repo) action,
    String successKey, {
    bool affectsPublicBrowse = false,
  }) async {
    try {
      await ref.read(authControllerProvider.notifier).authenticated(
        (account) => action(OwnerListingRepository(account)),
      );
      ref.invalidate(ownedListingsProvider);
      if (affectsPublicBrowse) ref.invalidate(listingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(successKey))));
      _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_ownerActionError(error, context))));
    }
  }

  Future<bool> _confirm(String titleKey) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          content: Text(context.t(titleKey)),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(context.t('cancel'))),
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(context.t('confirm'))),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('myListings')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 14, AppDimens.screenPadding, 0),
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FilterChip(
                      label: context.t('statusAll'),
                      selected: _statusFilter == null,
                      onTap: () {
                        setState(() => _statusFilter = null);
                        _load();
                      },
                    ),
                    for (final status in OwnerListingStatus.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 8),
                        child: _FilterChip(
                          label: ownerStatusLabel(context, status),
                          selected: _statusFilter == status,
                          onTap: () {
                            setState(() => _statusFilter = status);
                            _load();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(child: _body(context, isAr)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: context.t('addAListing'),
        backgroundColor: AppColors.rust,
        onPressed: () => _openEditor(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _body(BuildContext context, bool isAr) {
    if (_loading) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(AppDimens.screenPadding),
        child: ListingListSkeleton(),
      );
    }
    final failed = _failed;
    if (failed != null) {
      return ErrorState(message: _ownerActionError(failed, context), onRetry: _load);
    }
    final listings = _listings ?? const [];
    if (listings.isEmpty) {
      return EmptyState(
        icon: Icons.home_work_outlined,
        title: context.t(_statusFilter == null ? 'noListingsOwnerYet' : 'noListingsWithStatus'),
        action: _statusFilter == null
            ? SecondaryButton(label: context.t('addAListing'), expand: false, onPressed: () => _openEditor())
            : null,
      );
    }
    final hasMore = _nextCursor != null;
    final api = ref.watch(connectedApiProvider);
    final publicListings = ref.watch(listingsProvider).value;
    final publicCoverUrls = publicListings == null
        ? const <String, String>{}
        : {
            for (final item in publicListings)
              if (item.photoUrl != null) item.id: item.photoUrl!,
          };
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.green,
      backgroundColor: AppColors.card,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 140),
        itemCount: listings.length + (hasMore ? 1 : 0),
        separatorBuilder: (context, i) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (i == listings.length) {
            return Center(
              child: SecondaryButton(
                label: context.t('loadMore'),
                expand: false,
                onPressed: _loadingMore ? null : _loadMore,
              ),
            );
          }
          final listing = listings[i];
          final photoUrl = listing.publicCoverPhotoUrl(api) ??
              (listing.status == OwnerListingStatus.available ? publicCoverUrls[listing.id] : null);
          return _OwnedListingCard(
            listing: listing,
            photoUrl: photoUrl,
            isAr: isAr,
            onTap: switch (listing.status) {
              OwnerListingStatus.draft => () => _openEditor(listing.id),
              OwnerListingStatus.available => () => context.push('/details/${listing.id}'),
              _ => null,
            },
            onEdit: switch (listing.status) {
              OwnerListingStatus.draft => () => _openEditor(listing.id),
              OwnerListingStatus.available => () => _editPublished(listing),
              _ => null,
            },
            onPublish: listing.canPublish
                ? () => _act((repo) => repo.publish(listing.id), 'listingPublished', affectsPublicBrowse: true)
                : null,
            onArchive: listing.canArchive
                ? () async {
                    if (!await _confirm('archiveListingConfirm')) return;
                    await _act((repo) => repo.archive(listing.id), 'listingArchived', affectsPublicBrowse: true);
                  }
                : null,
            onUnarchive: listing.canUnarchive
                ? () async {
                    if (!await _confirm('unarchiveListingConfirm')) return;
                    await _act((repo) => repo.unarchive(listing.id), 'listingUnarchived');
                  }
                : null,
            onMarkRented: listing.canMarkRented
                ? () async {
                    if (!await _confirm('markRentedConfirm')) return;
                    await _act((repo) => repo.markRented(listing.id), 'listingMarkedRented');
                  }
                : null,
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.green : AppColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? AppColors.green : AppColors.border),
        ),
        child: Text(
          label,
          style: context.type.chip.copyWith(fontSize: 13, color: selected ? Colors.white : AppColors.textMain),
        ),
      ),
    );
  }
}

class _OwnedListingCard extends StatelessWidget {
  final OwnedListing listing;
  final String? photoUrl;
  final bool isAr;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onPublish;
  final VoidCallback? onArchive;
  final VoidCallback? onMarkRented;
  final VoidCallback? onUnarchive;

  const _OwnedListingCard({
    required this.listing,
    this.photoUrl,
    required this.isAr,
    this.onTap,
    this.onEdit,
    this.onPublish,
    this.onArchive,
    this.onMarkRented,
    this.onUnarchive,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = ownerStatusColors(listing.status);
    final currency = isAr ? 'دينار' : 'JOD';
    final variant = listing.id.codeUnits.fold<int>(0, (a, b) => a + b);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: AppColors.card,
        tintOpacity: 0.6,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: ListingImagePlaceholder(
                      variant: variant,
                      height: 76,
                      photoUrl: photoUrl,
                      photoAsset: fallbackListingPhotoAsset(listing.id),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bilingualTitle(listing.title, arabic: context.isAr), style: context.type.sectionHeading, maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      Text(listing.city, style: context.type.body),
                      if (listing.priceJod != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${listing.priceJod} $currency ${context.t('perMonth')}',
                          style: context.type.body.copyWith(color: AppColors.rustText, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AppBadge(label: ownerStatusLabel(context, listing.status), background: bg, foreground: fg),
              ],
            ),
            if (onEdit != null || onPublish != null || onArchive != null || onMarkRented != null || onUnarchive != null) ...[
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (onEdit != null) ...[
                    _RoundIconButton(icon: Icons.edit_outlined, tooltip: context.t('editListing'), onPressed: onEdit!),
                    const SizedBox(width: 10),
                  ],
                  if (onArchive != null) ...[
                    _RoundIconButton(icon: Icons.archive_outlined, tooltip: context.t('archiveListing'), onPressed: onArchive!),
                    const SizedBox(width: 10),
                  ],
                  if (onUnarchive != null) ...[
                    _RoundIconButton(icon: Icons.unarchive_outlined, tooltip: context.t('unarchiveListing'), onPressed: onUnarchive!),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        if (onPublish != null) SecondaryButton(label: context.t('publishListing'), expand: false, onPressed: onPublish),
                        if (onMarkRented != null) SecondaryButton(label: context.t('markRentedAction'), expand: false, onPressed: onMarkRented),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const _RoundIconButton({required this.icon, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.sand,
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, size: 20, color: AppColors.textMain),
        ),
      ),
    );
  }
}
