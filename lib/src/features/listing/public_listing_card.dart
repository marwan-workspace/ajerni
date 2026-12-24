import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/widgets/glass_surface.dart';
import '../auth/connected_account_screen.dart';
import '../../core/widgets/ajerni_primitives.dart';
import '../../data/repositories/public_listings_repository.dart';
import 'connected_listing_gallery.dart';
import 'listing_comparison_screen.dart';
import 'listing_prices.dart';

const _maxVisibleFacts = 3;

class PublicListingCard extends StatelessWidget {
  const PublicListingCard({super.key, required this.listing});
  final PublicListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final dark = theme.brightness == Brightness.dark;
    final locale = Localizations.localeOf(context);
    final title = splitBilingualTitle(listing.title, locale).primary;
    final location = [listing.neighborhood, listing.city].nonNulls.join(' · ');
    void open() => context.push('/browse/${Uri.encodeComponent(listing.id)}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: surfaces.card,
        tintOpacity: dark ? 0.95 : 0.6,
        borderColor: surfaces.borderSubtle,
        blurSigma: 16,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: surfaces.borderSubtle),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: open,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Stack(
                      children: [
                        ListingCardCover(listing: listing),
                        PositionedDirectional(
                          end: 10,
                          top: 10,
                          child: ListingSaveAction(listingId: listing.id),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DefaultTextStyle(
                            style: theme.textTheme.titleLarge!.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                            child: ListingPrices(
                              listing: listing,
                              emphasizeAmount: true,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          if (location.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 17,
                                  color: dark
                                      ? colors.onSurfaceVariant
                                      : AppColors.rustText,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    location,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: dark
                                          ? colors.onSurfaceVariant
                                          : AppColors.rustText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (listing.propertyType != null ||
                              listing.bedrooms != null ||
                              listing.bathrooms != null ||
                              listing.areaSqm != null) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            Wrap(
                              spacing: 10,
                              runSpacing: 4,
                              children: [
                                if (listing.propertyType case final String type)
                                  Text(
                                    context.t('mapPropertyType_$type'),
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                if (listing.bedrooms case final int beds)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.bed_outlined,
                                        size: 16,
                                        color: colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          beds == 0
                                              ? context.t('specStudio')
                                              : context.t('specBedroomsCount', {
                                                  'count': beds,
                                                }),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (listing.bathrooms case final int baths)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.bathtub_outlined,
                                        size: 16,
                                        color: colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          context.t('specBathroomsCount', {
                                            'count': baths,
                                          }),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (listing.areaSqm case final int sqm)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.square_foot_outlined,
                                        size: 16,
                                        color: colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          context.t('specAreaSqmValue', {
                                            'area': sqm,
                                          }),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                          if (listing.amenities.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            ListingFacts(amenities: listing.amenities),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: ListingComparisonChip(listingId: listing.id),
                      ),
                    ),
                    IconButton(
                      tooltip: context.t('detailsTitle'),
                      onPressed: open,
                      icon: Icon(Icons.arrow_forward, color: colors.primary),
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

class ListingSaveAction extends ConsumerWidget {
  const ListingSaveAction({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(connectedAccountProvider)?.profile == null) {
      return const SizedBox.shrink();
    }
    final saved = ref.watch(listingConfirmedSavedProvider(listingId));
    return IconButton.filledTonal(
      tooltip: context.t(saved ? 'connectedSaved' : 'connectedSaveListing'),
      icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConnectedSaveListingButton(listingId: listingId),
          ),
        ),
      ),
    );
  }
}

/// Compact horizontal showcase card used in Home's featured carousel.
class FeaturedListingCard extends StatelessWidget {
  const FeaturedListingCard({super.key, required this.listing});
  final PublicListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final dark = theme.brightness == Brightness.dark;
    final locale = Localizations.localeOf(context);
    final title = splitBilingualTitle(listing.title, locale).primary;
    final location = [listing.neighborhood, listing.city].nonNulls.join(' · ');
    return InkWell(
      borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
      onTap: () => context.push('/browse/${Uri.encodeComponent(listing.id)}'),
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: surfaces.card,
        tintOpacity: dark ? .95 : .6,
        blurSigma: 16,
        padding: EdgeInsets.zero,
        child: SizedBox(
          width: 210,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 128,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (listing.coverPhotoId case final photo?)
                      ListingCover(listingId: listing.id, photoId: photo)
                    else
                      ArchitecturalPatternBand(
                        minHeight: 128,
                        child: Center(
                          child: Icon(
                            Icons.apartment_outlined,
                            color: colors.primary,
                            size: 32,
                          ),
                        ),
                      ),
                    PositionedDirectional(
                      top: 10,
                      start: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.rust,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            context.t('featuredBadge'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(text: title),
                        style: context.type.cardTitleMedium.copyWith(
                          color: colors.onSurface,
                          height: 1.15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.small.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: DefaultTextStyle(
                              style: context.type.cardTitleMedium.copyWith(
                                color: colors.onSurface,
                                height: 1.1,
                              ),
                              child: ListingPrices(
                                listing: listing,
                                emphasizeAmount: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cropped cover photo, or an architectural Amman-stone pattern band when no
/// owner cover exists (never substitutes stock photos for listing media).
class ListingCardCover extends StatelessWidget {
  const ListingCardCover({
    super.key,
    required this.listing,
    this.compact = false,
  });
  final PublicListing listing;
  final bool compact;

  String _purposeLabel(BuildContext context) => switch (listing.purpose) {
    PublicListingPurpose.rent => context.t('publicRent'),
    PublicListingPurpose.sale => context.t('publicSale'),
    PublicListingPurpose.both =>
      '${context.t('publicRent')} · ${context.t('publicSale')}',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final photoId = listing.coverPhotoId;
    final purposeLabel = _purposeLabel(context);
    if (photoId != null) {
      return SizedBox(
        height: compact ? 128 : 180,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ListingCover(listingId: listing.id, photoId: photoId),
            PositionedDirectional(
              top: 10,
              start: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    purposeLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final neighborhood = listing.neighborhood;
    return ExcludeSemantics(
      child: ArchitecturalPatternBand(
        minHeight: compact ? 84 : 96,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            compact ? 14 : 16,
            compact ? 12 : 14,
            compact ? 14 : 58,
            compact ? 12 : 14,
          ),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: surfaces.card.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: surfaces.borderSubtle),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(
                    Icons.apartment_outlined,
                    size: compact ? 20 : 22,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      neighborhood ?? purposeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    if (neighborhood != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        purposeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (listing.hasPublicPin && !compact) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AreaBadge(label: context.t('marketplaceArea')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon-paired amenity facts from the public listing, capped for clean rhythm.
class ListingFacts extends StatelessWidget {
  const ListingFacts({super.key, required this.amenities});
  final List<String> amenities;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final shown = amenities.take(_maxVisibleFacts).toList();
    final extra = amenities.length - shown.length;
    Widget fact(String label, {IconData? icon}) => DecoratedBox(
      decoration: BoxDecoration(
        color: surfaces.raised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: surfaces.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: colors.primary),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final item in shown)
          fact(context.t('mapAmenity_$item'), icon: amenityIcon(item)),
        if (extra > 0) fact('+$extra'),
      ],
    );
  }
}
