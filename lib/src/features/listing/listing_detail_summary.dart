import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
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
    final location = [listing.neighborhood, listing.city].nonNulls.join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            listing.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
        ),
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
        const SizedBox(height: 14),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: DefaultTextStyle(
              style: theme.textTheme.titleLarge!.copyWith(
                color: colors.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
              child: ListingPrices(listing: listing),
            ),
          ),
        ),
        if (listing.description case final String description
            when description.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(description, style: theme.textTheme.bodyLarge),
        ],
        if (listing.amenities.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(context.t('amenities'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final amenity in listing.amenities)
                Chip(label: Text(context.t('mapAmenity_$amenity'))),
            ],
          ),
        ],
      ],
    );
  }
}
