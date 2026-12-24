import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/providers/rental_journey_providers.dart';
import '../../core/providers/inbox_providers.dart';
import '../../core/providers/listing_filter.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/favorite_button.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/models/app_user.dart';
import '../../data/models/deal.dart';
import '../rentals/rentals_screen.dart' show rentalsTabProvider;
import '../../data/models/listing.dart';
import '../../data/repositories/connected_accounts.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/connected_listing_repository.dart' show bilingualTitle, fallbackListingPhotoAsset;
import '../../data/repositories/owner_listing_repository.dart';
import '../listing/connected_my_listings_screen.dart';
import '../listing/smart_search_sheet.dart';
import 'listings_map_view.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _viewIndex = 0; // 0 = list, 1 = map

  Future<void> _refresh() async {
    ref.invalidate(listingsProvider);
    await ref.read(listingsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final user = ref.watch(authControllerProvider);

    if (user.role == UserRole.owner) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: Stack(
          children: [
            _OwnerHomeBody(isAr: isAr, user: user),
            PositionedDirectional(
              bottom: AppDimens.navHeight + AppDimens.navBottomOffset + 16,
              end: 20,
              child: FloatingActionButton(
                backgroundColor: AppColors.rust,
                onPressed: () async {
                  final changed = await context.push<bool>('/create-listing');
                  if (changed == true) ref.invalidate(ownedListingsProvider);
                },
                child: const Icon(Icons.add, color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }

    final listingsAsync = ref.watch(filteredListingsProvider);
    final filter = ref.watch(listingFilterProvider);

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _refresh,
            color: AppColors.green,
            backgroundColor: AppColors.card,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              slivers: [
                SliverToBoxAdapter(child: _Header(isAr: isAr)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.screenPadding,
                      16,
                      AppDimens.screenPadding,
                      8,
                    ),
                    child: listingsAsync.when(
                      data: (listings) => Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(context.count('homes', listings.length), style: context.type.sectionHeading),
                          SegmentedToggle(
                            labels: [context.t('listView'), context.t('mapView')],
                            selectedIndex: _viewIndex,
                            onChanged: (i) => setState(() => _viewIndex = i),
                          ),
                        ],
                      ),
                      loading: () => const SizedBox(height: 32),
                      error: (e, _) => Text('$e'),
                    ),
                  ),
                ),
                listingsAsync.when(
                  data: (listings) {
                    final featured = listings.where((l) => l.featured).toList();
                    if (featured.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
                    return SliverToBoxAdapter(child: _FeaturedSection(listings: featured, isAr: isAr));
                  },
                  loading: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
                  error: (e, _) => const SliverToBoxAdapter(child: SizedBox.shrink()),
                ),
                if (_viewIndex == 1)
                  listingsAsync.when(
                    data: (listings) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: ListingsMapView(listings: listings),
                    ),
                    loading: () => SliverFillRemaining(
                      hasScrollBody: false,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: ErrorState(message: '$e', onRetry: () => ref.invalidate(listingsProvider)),
                    ),
                  )
                else
                  listingsAsync.when(
                    data: (listings) => listings.isEmpty
                        ? SliverFillRemaining(
                            hasScrollBody: false,
                            child: EmptyState(
                              icon: Icons.home_work_outlined,
                              title: context.t('noResultsTitle'),
                              body: context.t('noResultsBody'),
                              action: filter.isActive
                                  ? SecondaryButton(
                                      label: context.t('resetFilters'),
                                      expand: false,
                                      onPressed: () => ref.read(listingFilterProvider.notifier).state = const ListingFilter(),
                                    )
                                  : null,
                            ),
                          )
                        : SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              AppDimens.screenPadding,
                              8,
                              AppDimens.screenPadding,
                              140,
                            ),
                            sliver: SliverList.separated(
                              itemCount: listings.length,
                              separatorBuilder: (context, i) => const SizedBox(height: 16),
                              itemBuilder: (context, i) => ListingCard(listing: listings[i], isAr: isAr),
                            ),
                          ),
                    loading: () => SliverPadding(
                      padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 8, AppDimens.screenPadding, 140),
                      sliver: const SliverToBoxAdapter(child: ListingListSkeleton()),
                    ),
                    error: (e, _) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: ErrorState(message: '$e', onRetry: () => ref.invalidate(listingsProvider)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The owner's Home tab: a management dashboard (listings, pending offers,
/// quick entry into "create a contract") instead of the tenant browse feed —
/// an owner isn't shopping for a home, so landing them on the same search
/// page as a tenant would make no sense.
class _OwnerHomeBody extends ConsumerWidget {
  final bool isAr;
  final AppUser user;
  const _OwnerHomeBody({required this.isAr, required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connected = ref.watch(connectedAccountsEnabledProvider);
    final deal = ref.watch(dealControllerProvider);
    final hasPendingOffer = deal != null &&
        deal.listing.ownerId == user.id &&
        (deal.stage == DealStage.offerSent || deal.stage == DealStage.counterReceived);

    if (connected) {
      final ownedAsync = ref.watch(ownedListingsProvider);
      final openOffers = ref
          .watch(rentalOffersProvider)
          .valueOrNull
          ?.where((offer) => offer.isOpen && offer.lessorId == user.id)
          .length;
      return RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(ownedListingsProvider);
          ref.invalidate(rentalOffersProvider);
        },
        color: AppColors.green,
        backgroundColor: AppColors.card,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(child: _OwnerHeader(isAr: isAr, user: user)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: Icons.home_work_outlined,
                        label: context.t('myListings'),
                        value: ownedAsync.maybeWhen(data: (l) => '${l.length}', orElse: () => '—'),
                        onTap: () => context.push('/my-listings'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.local_offer_outlined,
                        label: context.t('pendingOffersCount'),
                        value: openOffers == null ? '—' : '$openOffers',
                        onTap: () {
                          ref.read(rentalsTabProvider.notifier).state = 1;
                          context.go('/rentals');
                        },
                        highlighted: (openOffers ?? 0) > 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(context.t('yourListingsSection'), style: context.type.sectionHeading),
                    if (ownedAsync.maybeWhen(data: (l) => l.isNotEmpty, orElse: () => false))
                      TextButton(
                        onPressed: () => context.push('/my-listings'),
                        child: Text(context.t('viewAll')),
                      ),
                  ],
                ),
              ),
            ),
            ownedAsync.when(
              data: (listings) {
                if (listings.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.home_work_outlined,
                      title: context.t('addAListingPrompt'),
                      action: SecondaryButton(
                        label: context.t('addAListing'),
                        expand: false,
                        onPressed: () async {
                          final changed = await context.push<bool>('/create-listing');
                          if (changed == true) ref.invalidate(ownedListingsProvider);
                        },
                      ),
                    ),
                  );
                }
                final shown = listings.take(3).toList();
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 140),
                  sliver: SliverList.separated(
                    itemCount: shown.length,
                    separatorBuilder: (context, i) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => _OwnedListingPreviewRow(listing: shown[i], isAr: isAr),
                  ),
                );
              },
              loading: () => SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 140),
                sliver: const SliverToBoxAdapter(child: ListingListSkeleton()),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorState(message: '$e', onRetry: () => ref.invalidate(ownedListingsProvider)),
              ),
            ),
          ],
        ),
      );
    }

    final listingsAsync = ref.watch(myListingsProvider(user.id));

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(myListingsProvider(user.id)),
      color: AppColors.green,
      backgroundColor: AppColors.card,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(child: _OwnerHeader(isAr: isAr, user: user)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      icon: Icons.home_work_outlined,
                      label: context.t('myListings'),
                      value: listingsAsync.maybeWhen(data: (l) => '${l.length}', orElse: () => '—'),
                      onTap: () => context.push('/my-listings'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.local_offer_outlined,
                      label: context.t('pendingOffersCount'),
                      value: hasPendingOffer ? '1' : '0',
                      onTap: hasPendingOffer ? () => context.push('/owner-offer') : null,
                      highlighted: hasPendingOffer,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(context.t('yourListingsSection'), style: context.type.sectionHeading),
                  if (listingsAsync.maybeWhen(data: (l) => l.isNotEmpty, orElse: () => false))
                    TextButton(
                      onPressed: () => context.push('/my-listings'),
                      child: Text(context.t('viewAll')),
                    ),
                ],
              ),
            ),
          ),
          listingsAsync.when(
            data: (listings) {
              if (listings.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.home_work_outlined,
                    title: context.t('addAListingPrompt'),
                    action: SecondaryButton(
                      label: context.t('addAListing'),
                      expand: false,
                      onPressed: () => context.push('/create-listing'),
                    ),
                  ),
                );
              }
              final shown = listings.take(3).toList();
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 140),
                sliver: SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (context, i) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _OwnerListingRow(listing: shown[i], isAr: isAr),
                ),
              );
            },
            loading: () => SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 140),
              sliver: const SliverToBoxAdapter(child: ListingListSkeleton()),
            ),
            error: (e, _) => SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorState(message: '$e', onRetry: () => ref.invalidate(myListingsProvider(user.id))),
            ),
          ),
        ],
      ),
    );
  }
}

class _OwnerHeader extends StatelessWidget {
  final bool isAr;
  final AppUser user;
  const _OwnerHeader({required this.isAr, required this.user});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.card,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 12, bottom: 20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t('ownerWelcomeBack', {'name': user.name.isEmpty ? context.t('roleOwner') : user.name}),
                    style: context.type.sectionHeading,
                  ),
                  const SizedBox(height: 4),
                  Text(context.t('ownerHomeSubtitle'), style: context.type.small.copyWith(color: AppColors.rustText)),
                ],
              ),
            ),
            const _NotificationBell(),
          ],
        ),
      ),
    );
  }
}

/// Bell in both home headers. With a real account it opens the backend inbox
/// and only shows the dot while something is unread; in mock mode it keeps the
/// original behavior.
class _NotificationBell extends ConsumerWidget {
  const _NotificationBell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connected = ref.read(authControllerProvider.notifier).isConnected;
    final showDot = connected ? (ref.watch(inboxHasUnreadProvider).valueOrNull ?? false) : true;
    return Semantics(
      button: true,
      label: context.t('navNotifications'),
      child: GlassCircle(
        tint: AppColors.surfaceMuted,
        tintOpacity: 1,
        onTap: () {
          if (!connected) {
            context.go('/notifications');
            return;
          }
          context.push('/inbox').then((_) => refreshUnread(ref));
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.notifications_none, color: AppColors.textMain),
            if (showDot)
              const Positioned(
                right: -4,
                top: -4,
                child: CircleAvatar(radius: 5, backgroundColor: AppColors.badgeDot),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool highlighted;
  const _StatCard({required this.icon, required this.label, required this.value, this.onTap, this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: highlighted ? AppColors.badgeGreenBg : AppColors.card,
          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
          border: Border.all(color: highlighted ? AppColors.green : AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.green, size: 20),
            const SizedBox(height: 10),
            Text(value, style: context.type.hero.copyWith(fontSize: 22)),
            const SizedBox(height: 2),
            Text(label, style: context.type.small),
          ],
        ),
      ),
    );
  }
}

class _OwnerListingRow extends StatelessWidget {
  final Listing listing;
  final bool isAr;
  const _OwnerListingRow({required this.listing, required this.isAr});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/details/${listing.id}'),
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      child: InfoCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: ListingImagePlaceholder(
                      variant: listing.archVariant,
                      height: 56,
                      photoAsset: listing.photoAsset,
                      photoUrl: listing.photoUrl,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(listing.title(isAr), style: context.type.cardTitleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text('${listing.priceJod} ${isAr ? 'دينار' : 'JOD'} ${context.t('perMonth')}', style: context.type.small.copyWith(color: AppColors.rustText)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: AppColors.green),
                  onPressed: () => context.push('/edit-listing/${listing.id}'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => context.push('/create-contract/${listing.id}'),
                icon: const Icon(Icons.description_outlined, size: 18, color: AppColors.green),
                label: Text(context.t('createAContract'), style: context.type.small.copyWith(color: AppColors.green, fontWeight: FontWeight.w600)),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 0), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OwnedListingPreviewRow extends ConsumerWidget {
  final OwnedListing listing;
  final bool isAr;
  const _OwnedListingPreviewRow({required this.listing, required this.isAr});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (bg, fg) = ownerStatusColors(listing.status);
    final currency = isAr ? 'دينار' : 'JOD';
    String? photoUrl = ref.watch(connectedAccountsEnabledProvider)
        ? listing.publicCoverPhotoUrl(ref.watch(connectedApiProvider))
        : null;
    if (photoUrl == null && listing.status == OwnerListingStatus.available) {
      final publicListings = ref.watch(listingsProvider).value;
      if (publicListings != null) {
        for (final item in publicListings) {
          if (item.id == listing.id && item.photoUrl != null) {
            photoUrl = item.photoUrl;
            break;
          }
        }
      }
    }
    final variant = listing.id.codeUnits.fold<int>(0, (a, b) => a + b);
    return InkWell(
      onTap: () => context.push('/my-listings'),
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      child: InfoCard(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
              child: SizedBox(
                width: 52,
                height: 52,
                child: ListingImagePlaceholder(
                  variant: variant,
                  height: 52,
                  photoUrl: photoUrl,
                  photoAsset: fallbackListingPhotoAsset(listing.id),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(bilingualTitle(listing.title, arabic: isAr), style: context.type.cardTitleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(
                    listing.priceJod == null ? listing.city : '${listing.priceJod} $currency ${context.t('perMonth')}',
                    style: context.type.small.copyWith(color: AppColors.rustText),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppBadge(
              label: ownerStatusLabel(context, listing.status),
              background: bg,
              foreground: fg,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerStatefulWidget {
  final bool isAr;
  const _Header({required this.isAr});

  @override
  ConsumerState<_Header> createState() => _HeaderState();
}

class _HeaderState extends ConsumerState<_Header> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(listingFilterProvider).query);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(listingFilterProvider);
    // Keep the field in step when the filters screen or "reset" changes the query.
    ref.listen(listingFilterProvider, (_, next) {
      if (_search.text != next.query) _search.text = next.query;
    });
    return Container(
      color: AppColors.card,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 12, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, color: AppColors.rustText, size: 16),
                    const SizedBox(width: 4),
                    Text(context.t('locationLabel'), style: context.type.small.copyWith(color: AppColors.rustText, fontWeight: FontWeight.w600)),
                  ],
                ),
                const _NotificationBell(),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: AppDimens.inputHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppDimens.buttonRadiusPill),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: AppColors.textMuted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _search,
                            textInputAction: TextInputAction.search,
                            style: context.type.body,
                            decoration: InputDecoration(
                              hintText: context.t('searchHint'),
                              hintStyle: context.type.body.copyWith(color: AppColors.textMuted),
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                            ),
                            onChanged: (value) => ref.read(listingFilterProvider.notifier).state =
                                ref.read(listingFilterProvider).copyWith(query: value),
                            onSubmitted: (value) => runSmartSearch(context, ref, value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Semantics(
                  button: true,
                  label: context.t('filtersButton'),
                  child: InkWell(
                    onTap: () => context.push('/search-filters'),
                    borderRadius: BorderRadius.circular(AppDimens.iconButtonSize / 2),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: AppDimens.iconButtonSize,
                          height: AppDimens.iconButtonSize,
                          decoration: const BoxDecoration(color: AppColors.green, shape: BoxShape.circle),
                          child: const Icon(Icons.tune, color: Colors.white, size: 18),
                        ),
                        if (filter.isActive)
                          const Positioned(
                            right: -1,
                            top: -1,
                            child: CircleAvatar(radius: 6, backgroundColor: AppColors.badgeDot),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal carousel of featured listings — the industry-standard
/// "top picks" row above the main feed.
class _FeaturedSection extends StatelessWidget {
  final List<Listing> listings;
  final bool isAr;
  const _FeaturedSection({required this.listings, required this.isAr});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
            child: Text(context.t('featuredSectionTitle'), style: context.type.sectionHeading),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 242,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
              itemCount: listings.length,
              separatorBuilder: (context, i) => const SizedBox(width: 14),
              itemBuilder: (context, i) => _FeaturedCard(listing: listings[i], isAr: isAr),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  final Listing listing;
  final bool isAr;
  const _FeaturedCard({required this.listing, required this.isAr});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
      onTap: () => context.push('/details/${listing.id}'),
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: AppColors.card,
        tintOpacity: 0.6,
        blurSigma: 16,
        padding: EdgeInsets.zero,
        child: SizedBox(
          width: 210,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ListingImagePlaceholder(
                    variant: listing.archVariant,
                    height: 128,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppDimens.cardRadiusLarge)),
                    photoAsset: listing.photoAsset,
                    photoUrl: listing.photoUrl,
                  ),
                  PositionedDirectional(
                    top: 10,
                    start: 10,
                    child: AppBadge(label: context.t('featuredBadge'), background: AppColors.rust, foreground: Colors.white),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(listing.title(isAr), style: context.type.cardTitleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    _RatingRow(rating: listing.rating, reviewCount: listing.reviewCount, compact: true),
                    const SizedBox(height: 6),
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(text: '${listing.priceJod} ${isAr ? 'دينار' : 'JOD'} ', style: context.type.cardTitleMedium),
                          TextSpan(text: context.t('perMonth'), style: context.type.small),
                        ],
                      ),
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

/// Star rating + review count, the standard rental-marketplace trust
/// signal (handoff's listings had none of this; added for parity with
/// Airbnb/Zillow-grade listing cards).
class _RatingRow extends StatelessWidget {
  final double rating;
  final int reviewCount;
  final bool compact;
  const _RatingRow({required this.rating, required this.reviewCount, this.compact = false});

  @override
  Widget build(BuildContext context) {
    if (rating <= 0) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, color: AppColors.star, size: 16),
        const SizedBox(width: 3),
        Text(
          !compact && reviewCount > 0
              ? context.t('ratingReviews', {'rating': rating.toStringAsFixed(1), 'count': reviewCount})
              : rating.toStringAsFixed(1),
          style: context.type.small.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class ListingCard extends StatelessWidget {
  final Listing listing;
  final bool isAr;
  const ListingCard({super.key, required this.listing, required this.isAr});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
      onTap: () => context.push('/details/${listing.id}'),
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: AppColors.card,
        tintOpacity: 0.6,
        blurSigma: 16,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ListingImagePlaceholder(
                  variant: listing.archVariant,
                  height: 180,
                  photoAsset: listing.photoAsset,
                  photoUrl: listing.photoUrl,
                ),
                PositionedDirectional(
                  top: 12,
                  start: 12,
                  child: Wrap(
                    spacing: 6,
                    children: [
                      listing.verifiedTitle
                          ? AppBadge.verifiedTitle(context.t('verifiedTitle'))
                          : AppBadge.basicListing(context.t('basicListing')),
                      if (listing.isNew) AppBadge(label: context.t('newBadge'), background: AppColors.badgeBlueBg, foreground: AppColors.badgeBlueText),
                    ],
                  ),
                ),
                PositionedDirectional(
                  top: 12,
                  end: 12,
                  child: FavoriteButton(listingId: listing.id),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(text: '${listing.priceJod} ${isAr ? 'دينار' : 'JOD'} ', style: context.type.priceMedium),
                              TextSpan(text: context.t('perMonth'), style: context.type.small),
                            ],
                          ),
                        ),
                      ),
                      _RatingRow(rating: listing.rating, reviewCount: listing.reviewCount, compact: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(listing.title(isAr), style: context.type.cardTitle),
                  Text(listing.locationLineFor(isAr), style: context.type.body.copyWith(color: AppColors.rustText)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AppBadge.ownerNoCommission(context.t('ownerNoCommission')),
                      AppBadge.digitalContract(context.t('digitalContract')),
                    ],
                  ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1)),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      if (listing.beds > 0) SpecChip(icon: Icons.bed_outlined, label: context.t(listing.beds == 1 ? 'bedOne' : 'bedsCount', {'n': listing.beds})),
                      if (listing.baths > 0) SpecChip(icon: Icons.bathtub_outlined, label: context.t(listing.baths == 1 ? 'bathOne' : 'bathsCount', {'n': listing.baths})),
                      if (listing.areaSqm > 0) SpecChip(icon: Icons.square_foot_outlined, label: context.t('areaUnit', {'n': listing.areaSqm})),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
