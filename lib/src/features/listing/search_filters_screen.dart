import 'package:flutter/material.dart';
import '../../core/l10n/localized_numbers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/geo/listing_geo.dart';
import '../../core/providers/listing_filter.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/amenities.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. Map search is a placeholder (map provider
/// undecided — handoff section 3).
class SearchFiltersScreen extends ConsumerStatefulWidget {
  const SearchFiltersScreen({super.key});

  @override
  ConsumerState<SearchFiltersScreen> createState() => _SearchFiltersScreenState();
}

class _SearchFiltersScreenState extends ConsumerState<SearchFiltersScreen> {
  // A draft of the filter: nothing is hidden until a control is touched, and
  // nothing reaches Home until Apply.
  late final TextEditingController _query;
  final _priceMin = TextEditingController(), _priceMax = TextEditingController();
  final _sizeMin = TextEditingController(), _sizeMax = TextEditingController();
  late final bool _forSale;
  int? _duration;
  String? _propertyType;
  int? _minBedrooms;
  int? _minBathrooms;
  late Set<String> _amenities;
  double? _radiusKm;
  (double, double)? _radiusCenter;
  MapArea? _mapArea;

  @override
  void initState() {
    super.initState();
    final current = ref.read(listingFilterProvider);
    _query = TextEditingController(text: current.query);
    _forSale = current.forSale;
    _fill(current.price, _priceMin, _priceMax);
    _fill(current.size, _sizeMin, _sizeMax);
    _duration = current.leaseMonths;
    _propertyType = current.propertyType;
    _minBedrooms = current.minBedrooms;
    _minBathrooms = current.minBathrooms;
    _amenities = {...?current.amenities};
    _radiusKm = current.radiusKm;
    _radiusCenter = current.radiusCenter;
    _mapArea = current.mapArea;
  }

  static void _fill(RangeValues? range, TextEditingController min, TextEditingController max) {
    if (range == null) return;
    if (range.start > 0) min.text = '${range.start.round()}';
    if (range.end.isFinite) max.text = '${range.end.round()}';
  }

  static double? _number(TextEditingController field) => double.tryParse(normalizeDecimalInput(field.text));

  /// Null when both boxes are empty; one empty box leaves that side open.
  static RangeValues? _range(TextEditingController min, TextEditingController max) {
    final low = _number(min), high = _number(max);
    return low == null && high == null ? null : RangeValues(low ?? 0, high ?? double.infinity);
  }

  Widget _minMax(TextEditingController min, TextEditingController max, String unit) {
    final low = _number(min), high = _number(max);
    Widget box(TextEditingController field, String key) => Expanded(
      child: TextField(
        key: Key('$unit-$key'),
        controller: field,
        keyboardType: TextInputType.number,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: context.t(key), suffixText: unit),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [box(min, 'minLabel'), const SizedBox(width: 12), box(max, 'maxLabel')]),
        if (low != null && high != null && low > high)
          Text(context.t('minAboveMax'), style: context.type.small.copyWith(color: AppColors.error)),
      ],
    );
  }

  Future<void> _enableRadius(double km) async {
    final center = _radiusCenter ?? await currentOrFallbackLocation();
    if (!mounted) return;
    setState(() {
      _radiusKm = km;
      _radiusCenter = center;
      _mapArea = null;
    });
  }

  @override
  void dispose() {
    for (final field in [_query, _priceMin, _priceMax, _sizeMin, _sizeMax]) {
      field.dispose();
    }
    super.dispose();
  }

  ListingFilter get _draft => ListingFilter(
    query: _query.text,
    forSale: _forSale,
    price: _range(_priceMin, _priceMax),
    size: _range(_sizeMin, _sizeMax),
    leaseMonths: _duration,
    propertyType: _propertyType,
    minBedrooms: _minBedrooms,
    minBathrooms: _minBathrooms,
    amenities: _amenities.isEmpty ? null : _amenities,
    radiusCenter: _radiusKm == null ? null : _radiusCenter,
    radiusKm: _radiusKm,
    mapArea: _mapArea,
  );

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final listingsAsync = ref.watch(listingsProvider);
    final matchCount = listingsAsync.maybeWhen(
      data: (listings) => _draft.apply(listings).length,
      orElse: () => null,
    );
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('filtersTitle')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppDimens.screenPadding),
                children: [
                  Text(context.t('areaFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: context.t('searchHint'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(context.t('priceRangeFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  _minMax(_priceMin, _priceMax, 'JOD'),
                  const SizedBox(height: 18),
                  Text(context.t('sizeFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  _minMax(_sizeMin, _sizeMax, 'm²'),
                  if (!_forSale && (listingsAsync.valueOrNull?.any((l) => l.statesLeaseTerms) ?? false)) ...[
                    const SizedBox(height: 20),
                    Text(context.t('leaseTermFilter'), style: context.type.cardTitleMedium),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [6, 12, 24].map((m) {
                        final selected = _duration == m;
                        return _AppChoiceChip(
                          label: context.count('months', m),
                          selected: selected,
                          onTap: () => setState(() => _duration = selected ? null : m),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(context.t('propertyTypeFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: propertyTypes.map((t) {
                      final selected = _propertyType == t;
                      return _AppChoiceChip(
                        label: isAr ? propertyTypeLabelsAr[t]! : propertyTypeLabelsEn[t]!,
                        selected: selected,
                        onTap: () => setState(() => _propertyType = selected ? null : t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(context.t('minBedroomsFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [1, 2, 3, 4].map((n) {
                      final selected = _minBedrooms == n;
                      return _AppChoiceChip(
                        label: '$n+',
                        selected: selected,
                        onTap: () => setState(() => _minBedrooms = selected ? null : n),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(context.t('minBathroomsFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [1, 2, 3].map((n) {
                      final selected = _minBathrooms == n;
                      return _AppChoiceChip(
                        label: '$n+',
                        selected: selected,
                        onTap: () => setState(() => _minBathrooms = selected ? null : n),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(context.t('amenitiesFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: filterableAmenityKeys.map((key) {
                      final selected = _amenities.contains(key);
                      return _AppChoiceChip(
                        label: isAr ? amenityLabelsAr[key]! : amenityLabelsEn[key]!,
                        selected: selected,
                        onTap: () => setState(() {
                          selected ? _amenities.remove(key) : _amenities.add(key);
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(context.t('radiusFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _AppChoiceChip(
                        label: context.t('radiusAny'),
                        selected: _radiusKm == null && _mapArea == null,
                        onTap: () => setState(() {
                          _radiusKm = null;
                          _radiusCenter = null;
                          _mapArea = null;
                        }),
                      ),
                      if (_mapArea != null)
                        _AppChoiceChip(
                          label: context.t('mapArea'),
                          selected: true,
                          onTap: () => setState(() => _mapArea = null),
                        ),
                      ...[1.0, 3.0, 5.0, 10.0].map((km) {
                        final selected = _radiusKm == km;
                        return _AppChoiceChip(
                          label: context.t('radiusKm', {'n': km.round()}),
                          selected: selected,
                          onTap: () => selected ? setState(() => _radiusKm = null) : _enableRadius(km),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 14, AppDimens.screenPadding, 20),
              decoration: BoxDecoration(
                color: AppColors.card,
                border: const Border(top: BorderSide(color: AppColors.divider)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      matchCount == null
                          ? context.t('loadingResults')
                          : matchCount == 0
                              ? context.t('showNoHomes')
                              : matchCount == 1
                                  ? context.t('showOneHome')
                                  : context.t('showNHomes', {'n': matchCount}),
                      style: context.type.small,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: context.t('resetFilters'),
                          onPressed: () => setState(() {
                            _query.clear();
                            for (final field in [_priceMin, _priceMax, _sizeMin, _sizeMax]) {
                              field.clear();
                            }
                            _duration = null;
                            _propertyType = null;
                            _minBedrooms = null;
                            _minBathrooms = null;
                            _amenities = {};
                            _radiusKm = null;
                            _radiusCenter = null;
                            _mapArea = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(
                          label: context.t('applyFilters'),
                          onPressed: () {
                            ref.read(listingFilterProvider.notifier).state = _draft;
                            context.pop();
                          },
                        ),
                      ),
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

/// A restyled choice chip: filled brand background + check icon when
/// selected, pill shape, animated — replaces the stock [ChoiceChip].
class _AppChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AppChoiceChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.green : AppColors.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? AppColors.green : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check, size: 16, color: Colors.white),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: context.type.chip.copyWith(
                  fontSize: 14,
                  color: selected ? Colors.white : AppColors.textMain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
