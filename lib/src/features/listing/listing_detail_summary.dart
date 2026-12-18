import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ajerni_primitives.dart';
import '../../data/repositories/public_listings_repository.dart';
import 'listing_prices.dart';

/// Title, location, price and description block for the public listing
/// details screen. Uses only fields already present on [PublicListing].
class ListingDetailSummary extends StatelessWidget {
  const ListingDetailSummary({super.key, required this.listing});
  final PublicListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final locale = Localizations.localeOf(context);
    final split = splitBilingualTitle(listing.title, locale);
    final location = [listing.neighborhood, listing.city].nonNulls.join(' · ');
    final purposeLabel = switch (listing.purpose) {
      PublicListingPurpose.rent => context.t('publicRent'),
      PublicListingPurpose.sale => context.t('publicSale'),
      PublicListingPurpose.both =>
        '${context.t('publicRent')} · ${context.t('publicSale')}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  purposeLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (listing.hasPublicPin)
              AreaBadge(label: context.t('marketplaceArea')),
          ],
        ),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text(
            split.primary,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
        ),
        if (split.secondary case final String altTitle) ...[
          const SizedBox(height: 4),
          Text(
            altTitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ],
        if (location.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  location,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        DecoratedBox(
          decoration: BoxDecoration(
            color: surfaces.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle(
              style: theme.textTheme.headlineSmall!.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
              child: ListingPrices(listing: listing),
            ),
          ),
        ),
        if (listing.description case final String description
            when description.isNotEmpty) ...[
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: surfaces.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: surfaces.borderSubtle),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                description,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
              ),
            ),
          ),
        ],
        if (listing.amenities.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            context.t('amenities'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final amenity in listing.amenities)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: surfaces.card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: surfaces.borderSubtle),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          amenityIcon(amenity),
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.t('mapAmenity_$amenity'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
