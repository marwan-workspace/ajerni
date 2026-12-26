import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/geo/place_names.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/listing_filter.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/amenities.dart';
import 'listing_search_interpreter.dart';

/// Turns what the rules understood into Home's filter. Nothing uncertain is
/// applied.
ListingFilter filterFromSearch(ListingSearchSuggestion found, {ListingFilter current = const ListingFilter()}) {
  RangeValues? range(num? min, num? max) =>
      min == null && max == null ? null : RangeValues((min ?? 0).toDouble(), (max?.toDouble() ?? double.infinity));
  final uncertain = found.issues.isNotEmpty;
  final base = uncertain ? current : const ListingFilter();
  return base.copyWith(
    query: found.neighborhood ?? found.city ?? '',
    price: found.purpose == DiscoveryPurpose.sale || found.issues.contains(ListingSearchIssue.purpose)
        ? null
        : range(num.tryParse(found.min), num.tryParse(found.max)),
    size: range(found.minAreaSqm, found.maxAreaSqm),
    propertyType: found.propertyType,
    minBedrooms: found.minBedrooms,
    minBathrooms: found.minBathrooms,
    amenities: found.amenities.isEmpty ? null : {...?base.amenities, ...found.amenities},
  );
}

/// Reads a typed sentence such as "furnished two bedrooms in Khalda under 450"
/// and lets the person check it before anything is filtered. A plain place
/// name just searches as before.
Future<void> runSmartSearch(BuildContext context, WidgetRef ref, String text) async {
  final found = interpretListingSearch(text);
  final onlyPlace =
      found.issues.isEmpty &&
      !found.hasBudget &&
      found.purpose == null &&
      found.amenities.isEmpty &&
      found.propertyType == null &&
      found.minBedrooms == null &&
      found.minBathrooms == null &&
      found.minAreaSqm == null &&
      found.maxAreaSqm == null;
  if (onlyPlace) return;
  final apply = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _SearchSheet(found: found),
  );
  if (apply == true && context.mounted) {
    ref.read(listingFilterProvider.notifier).state = filterFromSearch(found, current: ref.read(listingFilterProvider));
  }
}

class _SearchSheet extends StatelessWidget {
  final ListingSearchSuggestion found;
  const _SearchSheet({required this.found});

  @override
  Widget build(BuildContext context) {
    final isAr = context.l10n.locale.languageCode == 'ar';
    String range(String min, String max, String unit) => ltr(switch ((min.isEmpty, max.isEmpty)) {
      (false, false) => '$min – $max $unit',
      (true, _) => '≤ $max $unit',
      _ => '≥ $min $unit',
    });
    final place = found.neighborhood ?? found.city;
    final rows = <(String, String)>[
      if (place != null) ('areaFilter', isAr ? placeNamesAr[place] ?? place : place),
      if (found.propertyType case final String type)
        ('propertyTypeFilter', (isAr ? propertyTypeLabelsAr : propertyTypeLabelsEn)[type] ?? type),
      if (found.minBedrooms != null) ('minBedroomsFilter', '${found.minBedrooms}'),
      if (found.minBathrooms != null) ('minBathroomsFilter', '${found.minBathrooms}'),
      if (found.hasBudget && found.purpose != DiscoveryPurpose.sale)
        ('monthlyRent', range(found.min, found.max, 'JOD')),
      if (found.minAreaSqm != null || found.maxAreaSqm != null)
        ('sizeFilter', range('${found.minAreaSqm ?? ''}', '${found.maxAreaSqm ?? ''}', 'm²')),
      if (found.amenities.isNotEmpty)
        (
          'amenitiesFilter',
          found.amenities.map((key) => (isAr ? amenityLabelsAr : amenityLabelsEn)[key] ?? key).join(isAr ? '، ' : ', '),
        ),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 22, AppDimens.screenPadding, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('smartSearchTitle'), style: context.type.sectionHeading),
          const SizedBox(height: 6),
          Text(context.t('smartSearchHint'), style: context.type.small),
          const SizedBox(height: 12),
          for (final (index, row) in rows.indexed)
            KeyValueRow(label: context.t(row.$1), value: row.$2, showDivider: index < rows.length - 1),
          for (final issue in found.issues)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: NoteRow(context.t('smartSearchIssue_${issue.name}'), icon: Icons.help_outline),
            ),
          if (found.purpose == DiscoveryPurpose.sale)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: NoteRow(context.t('smartSearchRentOnly')),
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: context.t('cancel'),
                  onPressed: () => Navigator.pop(context, false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  label: context.t('applyFilters'),
                  onPressed: rows.isEmpty ? null : () => Navigator.pop(context, true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
