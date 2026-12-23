import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/geo/listing_geo.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/listing_filter.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/amenities.dart';
import '../../data/repositories/public_listings_repository.dart';
import 'listing_area_map.dart';
import 'listing_search_interpreter.dart';

typedef ConnectedFilterResult = ({PublicListingQuery query, String phrase});

/// Awni's full-screen advanced filters experience.
///
/// Use [SearchFiltersScreen.connected] in connected operation so every filter
/// maps cleanly to [PublicListingQuery] (preserving 3-decimal JOD precision,
/// bilingual natural-language interpretation, approximate area radius, and only
/// backend-supported predicates). The default constructor preserves fixture
/// mode for [fixtureRouter].
class SearchFiltersScreen extends ConsumerStatefulWidget {
  const SearchFiltersScreen({super.key})
    : _connected = false,
      initialQuery = const PublicListingQuery(),
      initialPhrase = '';

  const SearchFiltersScreen.connected({
    super.key,
    required this.initialQuery,
    this.initialPhrase = '',
  }) : _connected = true;

  final bool _connected;
  final PublicListingQuery initialQuery;
  final String initialPhrase;

  @override
  ConsumerState<SearchFiltersScreen> createState() =>
      _SearchFiltersScreenState();
}

class _SearchFiltersScreenState extends ConsumerState<SearchFiltersScreen> {
  static const _defaultPrice = RangeValues(200, 800);
  static const _defaultSize = RangeValues(50, 200);
  static const _defaultAreaCenter = ListingMapPoint(3196, 3592); // Amman approx

  // Shared draft state.
  late final TextEditingController _query;
  late final TextEditingController _city;
  late final TextEditingController _neighborhood;
  late final TextEditingController _minPriceCtrl;
  late final TextEditingController _maxPriceCtrl;
  DiscoveryPurpose _purpose = DiscoveryPurpose.all;
  RangeValues? _price;
  RangeValues? _size;
  int? _duration; // fixture mode only
  String? _propertyType;
  int? _minBedrooms;
  int? _minBathrooms;
  late Set<String> _amenities;
  double? _radiusKm;
  (double, double)? _fixtureRadiusCenter;
  ListingMapPoint? _connectedRadiusCenter;
  List<String> _suggestionMessages = const [];
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    if (widget._connected) {
      final q = widget.initialQuery;
      _query = TextEditingController(text: widget.initialPhrase);
      _city = TextEditingController(text: q.city);
      _neighborhood = TextEditingController(text: q.neighborhood);
      _minPriceCtrl = TextEditingController(text: q.min);
      _maxPriceCtrl = TextEditingController(text: q.max);
      _purpose = q.purpose;
      _propertyType = q.propertyType;
      _minBedrooms = q.minBedrooms;
      _minBathrooms = q.minBathrooms;
      _amenities = {...q.amenities};
      _price = _rangeFromStrings(q.min, q.max, 100, 1500);
      if (q.minAreaSqm != null || q.maxAreaSqm != null) {
        final s = (q.minAreaSqm ?? 30).clamp(30, 400).toDouble();
        final e = (q.maxAreaSqm ?? 400).clamp(s.round(), 400).toDouble();
        _size = RangeValues(s, e);
      }
      _radiusKm = q.radius?.km.toDouble();
      _connectedRadiusCenter = q.radius?.center;
    } else {
      final current = ref.read(listingFilterProvider);
      _query = TextEditingController(text: current.query);
      _city = TextEditingController();
      _neighborhood = TextEditingController();
      _minPriceCtrl = TextEditingController();
      _maxPriceCtrl = TextEditingController();
      _price = current.price;
      _size = current.size;
      _duration = current.leaseMonths;
      _propertyType = current.propertyType;
      _minBedrooms = current.minBedrooms;
      _minBathrooms = current.minBathrooms;
      _amenities = {...?current.amenities};
      _radiusKm = current.radiusKm;
      _fixtureRadiusCenter = current.radiusCenter;
    }
  }

  RangeValues? _rangeFromStrings(
    String minStr,
    String maxStr,
    double minBound,
    double maxBound,
  ) {
    final parsedMin = double.tryParse(minStr.trim());
    final parsedMax = double.tryParse(maxStr.trim());
    if (parsedMin == null && parsedMax == null) return null;
    final start = (parsedMin ?? minBound).clamp(minBound, maxBound);
    final end = (parsedMax ?? maxBound).clamp(start, maxBound);
    return RangeValues(start, end);
  }

  Future<void> _enableFixtureRadius(double km) async {
    final center = _fixtureRadiusCenter ?? await currentOrFallbackLocation();
    if (!mounted) return;
    setState(() {
      _radiusKm = km;
      _fixtureRadiusCenter = center;
    });
  }

  Future<void> _chooseConnectedCenter() async {
    final picked = await pickListingArea(
      context,
      initial: _connectedRadiusCenter,
      publicPin: false,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _connectedRadiusCenter = picked;
      _radiusKm ??= 5.0;
    });
  }

  @override
  void dispose() {
    _query.dispose();
    _city.dispose();
    _neighborhood.dispose();
    _minPriceCtrl.dispose();
    _maxPriceCtrl.dispose();
    super.dispose();
  }

  ListingFilter get _fixtureDraft => ListingFilter(
    query: _query.text,
    price: _price,
    size: _size,
    leaseMonths: _duration,
    propertyType: _propertyType,
    minBedrooms: _minBedrooms,
    minBathrooms: _minBathrooms,
    amenities: _amenities.isEmpty ? null : _amenities,
    radiusCenter: _radiusKm == null ? null : _fixtureRadiusCenter,
    radiusKm: _radiusKm,
  );

  PublicListingQuery get _connectedDraft {
    final minText = _minPriceCtrl.text.trim();
    final maxText = _maxPriceCtrl.text.trim();
    final hasPrice = minText.isNotEmpty || maxText.isNotEmpty;
    final effectivePurpose =
        hasPrice && _purpose == DiscoveryPurpose.all
        ? DiscoveryPurpose.rent
        : _purpose;
    return PublicListingQuery(
      purpose: effectivePurpose,
      city: _city.text.trim(),
      neighborhood: _neighborhood.text.trim(),
      min: effectivePurpose == DiscoveryPurpose.all ? '' : minText,
      max: effectivePurpose == DiscoveryPurpose.all ? '' : maxText,
      amenities: Set.unmodifiable(_amenities),
      propertyType: _propertyType,
      minBedrooms: _minBedrooms,
      minBathrooms: _minBathrooms,
      minAreaSqm: _size?.start.round(),
      maxAreaSqm: _size?.end.round(),
      radius: _radiusKm == null
          ? null
          : ListingRadius(
              _connectedRadiusCenter ?? _defaultAreaCenter,
              _radiusKm!.round(),
            ),
    );
  }

  void _suggestConnectedFilters() {
    final suggestion = interpretListingSearch(_query.text);
    final filled = suggestion.fillEmpty(_connectedDraft);
    setState(() {
      _invalid = false;
      _purpose = filled.purpose;
      _city.text = filled.city;
      _neighborhood.text = filled.neighborhood;
      _minPriceCtrl.text = filled.min;
      _maxPriceCtrl.text = filled.max;
      _price = _rangeFromStrings(filled.min, filled.max, 100, 1500);
      _propertyType = filled.propertyType;
      _minBedrooms = filled.minBedrooms;
      _minBathrooms = filled.minBathrooms;
      if (filled.minAreaSqm != null || filled.maxAreaSqm != null) {
        final s = (filled.minAreaSqm ?? 30).clamp(30, 400).toDouble();
        final e = (filled.maxAreaSqm ?? 400).clamp(s.round(), 400).toDouble();
        _size = RangeValues(s, e);
      }
      _amenities
        ..clear()
        ..addAll(filled.amenities);
      _suggestionMessages = [
        for (final issue in suggestion.issues)
          switch (issue) {
            ListingSearchIssue.purpose => 'listingQueryAmbiguousPurpose',
            ListingSearchIssue.city => 'listingQueryAmbiguousCity',
            ListingSearchIssue.neighborhood =>
              'listingQueryAmbiguousNeighborhood',
            ListingSearchIssue.budget => 'listingQueryAmbiguousBudget',
          },
        if (_suggestionMessages.isEmpty &&
            (suggestion.hasFilters || suggestion.hasBudget))
          'listingQueryReady',
      ];
      if (_suggestionMessages.isEmpty) {
        _suggestionMessages = [
          suggestion.hasFilters || suggestion.hasBudget
              ? 'listingQueryReady'
              : 'listingQueryEmpty',
        ];
      }
    });
  }

  void _resetAll() {
    setState(() {
      _query.clear();
      _city.clear();
      _neighborhood.clear();
      _minPriceCtrl.clear();
      _maxPriceCtrl.clear();
      _purpose = DiscoveryPurpose.all;
      _price = null;
      _size = null;
      _duration = null;
      _propertyType = null;
      _minBedrooms = null;
      _minBathrooms = null;
      _amenities = {};
      _radiusKm = null;
      _fixtureRadiusCenter = null;
      _connectedRadiusCenter = null;
      _suggestionMessages = const [];
      _invalid = false;
    });
  }

  void _apply() {
    if (!widget._connected) {
      ref.read(listingFilterProvider.notifier).state = _fixtureDraft;
      context.pop();
      return;
    }
    final query = _connectedDraft;
    if (!query.isValid) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop<ConnectedFilterResult>((
      query: query,
      phrase: _query.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accentText = dark ? colors.primary : AppColors.rustText;
    final matchCount = widget._connected
        ? null
        : ref.watch(listingsProvider).maybeWhen(
            data: (listings) => _fixtureDraft.apply(listings).length,
            orElse: () => null,
          );
    final priceRange = _price ?? _defaultPrice;
    final sizeRange = _size ?? _defaultSize;
    final activeConnectedCount = widget._connected
        ? [
            _purpose != DiscoveryPurpose.all,
            _city.text.trim().isNotEmpty,
            _neighborhood.text.trim().isNotEmpty,
            _minPriceCtrl.text.trim().isNotEmpty ||
                _maxPriceCtrl.text.trim().isNotEmpty,
            _size != null,
            _propertyType != null,
            _minBedrooms != null,
            _minBathrooms != null,
            _amenities.isNotEmpty,
            _radiusKm != null,
          ].where((v) => v).length
        : 0;

    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('filtersTitle')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppDimens.screenPadding),
                children: [
                  Text(
                    context.t(
                      widget._connected ? 'listingQueryTitle' : 'areaFilter',
                    ),
                    style: context.type.cardTitleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: widget._connected
                        ? (_) => _suggestConnectedFilters()
                        : null,
                    decoration: InputDecoration(
                      hintText: context.t(
                        widget._connected ? 'listingQueryText' : 'searchHint',
                      ),
                      prefixIcon: Icon(
                        widget._connected
                            ? Icons.auto_awesome_outlined
                            : Icons.search,
                      ),
                    ),
                  ),
                  if (widget._connected) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton.icon(
                        onPressed: _query.text.trim().isEmpty
                            ? null
                            : _suggestConnectedFilters,
                        icon: const Icon(Icons.auto_awesome, size: 18),
                        label: Text(context.t('listingQuerySuggest')),
                      ),
                    ),
                    for (final msgKey in _suggestionMessages)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          context.t(msgKey),
                          style: context.type.small.copyWith(color: accentText),
                        ),
                      ),
                    const SizedBox(height: 20),
                    Text(
                      context.t('publicPurpose'),
                      style: context.type.cardTitleMedium,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final entry in const [
                          (DiscoveryPurpose.all, 'publicAllPurposes'),
                          (DiscoveryPurpose.rent, 'publicRent'),
                          (DiscoveryPurpose.sale, 'publicSale'),
                        ])
                          _AppChoiceChip(
                            label: context.t(entry.$2),
                            selected: _purpose == entry.$1,
                            onTap: () => setState(() {
                              _purpose = entry.$1;
                              if (_purpose == DiscoveryPurpose.all) {
                                _minPriceCtrl.clear();
                                _maxPriceCtrl.clear();
                                _price = null;
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _city,
                            onChanged: (_) => setState(() => _invalid = false),
                            decoration: InputDecoration(
                              labelText: context.t('publicCity'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _neighborhood,
                            onChanged: (_) => setState(() => _invalid = false),
                            decoration: InputDecoration(
                              labelText: context.t('mapNeighborhood'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        context.t('priceRangeFilter'),
                        style: context.type.cardTitleMedium,
                      ),
                      Text(
                        widget._connected &&
                                (_minPriceCtrl.text.trim().isNotEmpty ||
                                    _maxPriceCtrl.text.trim().isNotEmpty)
                            ? '${ltr('${_minPriceCtrl.text.trim().isEmpty ? '0' : _minPriceCtrl.text.trim()} – ${_maxPriceCtrl.text.trim().isEmpty ? '∞' : _maxPriceCtrl.text.trim()}')} ${context.t('unitJod')}'
                            : '${ltr('${priceRange.start.round()} – ${priceRange.end.round()}')} ${context.t('unitJod')}',
                        style: context.type.cardTitleMedium.copyWith(
                          color: accentText,
                        ),
                      ),
                    ],
                  ),
                  _AppRangeSlider(
                    values: priceRange,
                    min: 100,
                    max: 1500,
                    divisions: 28,
                    onChanged: (v) => setState(() {
                      _invalid = false;
                      _price = v;
                      if (widget._connected) {
                        if (_purpose == DiscoveryPurpose.all) {
                          _purpose = DiscoveryPurpose.rent;
                        }
                        _minPriceCtrl.text = v.start.round().toString();
                        _maxPriceCtrl.text = v.end.round().toString();
                      }
                    }),
                  ),
                  if (widget._connected) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _minPriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (v) => setState(() {
                              _invalid = false;
                              if (v.trim().isNotEmpty &&
                                  _purpose == DiscoveryPurpose.all) {
                                _purpose = DiscoveryPurpose.rent;
                              }
                              _price = _rangeFromStrings(
                                _minPriceCtrl.text,
                                _maxPriceCtrl.text,
                                100,
                                1500,
                              );
                            }),
                            decoration: InputDecoration(
                              labelText: context.t('publicMinPrice'),
                              hintText: '250.000',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _maxPriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (v) => setState(() {
                              _invalid = false;
                              if (v.trim().isNotEmpty &&
                                  _purpose == DiscoveryPurpose.all) {
                                _purpose = DiscoveryPurpose.rent;
                              }
                              _price = _rangeFromStrings(
                                _minPriceCtrl.text,
                                _maxPriceCtrl.text,
                                100,
                                1500,
                              );
                            }),
                            decoration: InputDecoration(
                              labelText: context.t('publicMaxPrice'),
                              hintText: '650.500',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        context.t('sizeFilter'),
                        style: context.type.cardTitleMedium,
                      ),
                      Text(
                        '${ltr('${sizeRange.start.round()} – ${sizeRange.end.round()}')} ${context.t('unitSqm')}',
                        style: context.type.cardTitleMedium.copyWith(
                          color: accentText,
                        ),
                      ),
                    ],
                  ),
                  _AppRangeSlider(
                    values: sizeRange,
                    min: 30,
                    max: 400,
                    divisions: 37,
                    onChanged: (v) => setState(() {
                      _invalid = false;
                      _size = v;
                    }),
                  ),
                  if (!widget._connected) ...[
                    const SizedBox(height: 20),
                    Text(
                      context.t('leaseTermFilter'),
                      style: context.type.cardTitleMedium,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      children: [6, 12, 24].map((m) {
                        final selected = _duration == m;
                        return _AppChoiceChip(
                          label: context.t('monthsUnit', {'n': m}),
                          selected: selected,
                          onTap: () =>
                              setState(() => _duration = selected ? null : m),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    context.t('propertyTypeFilter'),
                    style: context.type.cardTitleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: propertyTypes.map((t) {
                      final selected = _propertyType == t;
                      return _AppChoiceChip(
                        label: isAr
                            ? propertyTypeLabelsAr[t]!
                            : propertyTypeLabelsEn[t]!,
                        selected: selected,
                        onTap: () => setState(
                          () => _propertyType = selected ? null : t,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    context.t('minBedroomsFilter'),
                    style: context.type.cardTitleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    children: [1, 2, 3, 4].map((n) {
                      final selected = _minBedrooms == n;
                      return _AppChoiceChip(
                        label: '$n+',
                        selected: selected,
                        onTap: () => setState(
                          () => _minBedrooms = selected ? null : n,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    context.t('minBathroomsFilter'),
                    style: context.type.cardTitleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    children: [1, 2, 3].map((n) {
                      final selected = _minBathrooms == n;
                      return _AppChoiceChip(
                        label: '$n+',
                        selected: selected,
                        onTap: () => setState(
                          () => _minBathrooms = selected ? null : n,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    context.t('amenitiesFilter'),
                    style: context.type.cardTitleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: filterableAmenityKeys.map((key) {
                      final selected = _amenities.contains(key);
                      return _AppChoiceChip(
                        label: isAr
                            ? amenityLabelsAr[key]!
                            : amenityLabelsEn[key]!,
                        selected: selected,
                        onTap: () => setState(() {
                          selected
                              ? _amenities.remove(key)
                              : _amenities.add(key);
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    context.t('radiusFilter'),
                    style: context.type.cardTitleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _AppChoiceChip(
                        label: context.t('radiusAny'),
                        selected: _radiusKm == null,
                        onTap: () => setState(() {
                          _radiusKm = null;
                          _fixtureRadiusCenter = null;
                          _connectedRadiusCenter = null;
                        }),
                      ),
                      ...[1.0, 3.0, 5.0, 10.0].map((km) {
                        final selected = _radiusKm == km;
                        return _AppChoiceChip(
                          label: context.t('radiusKm', {'n': km.round()}),
                          selected: selected,
                          onTap: () {
                            if (selected) {
                              setState(() => _radiusKm = null);
                            } else if (widget._connected) {
                              setState(() {
                                _radiusKm = km;
                                _connectedRadiusCenter ??= _defaultAreaCenter;
                              });
                            } else {
                              _enableFixtureRadius(km);
                            }
                          },
                        );
                      }),
                    ],
                  ),
                  if (widget._connected) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton.icon(
                        onPressed: _chooseConnectedCenter,
                        icon: const Icon(Icons.my_location_outlined, size: 18),
                        label: Text(context.t('mapChooseRadiusCenter')),
                      ),
                    ),
                  ],
                  if (_invalid) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        context.t('mapInvalidFilters'),
                        style: context.type.small.copyWith(color: colors.error),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenPadding,
                14,
                AppDimens.screenPadding,
                20,
              ),
              decoration: BoxDecoration(
                color: dark ? context.surfaces.card : AppColors.card,
                border: Border(
                  top: BorderSide(
                    color: dark
                        ? context.surfaces.borderSubtle
                        : AppColors.divider,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget._connected)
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
                    )
                  else if (activeConnectedCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        '${context.t('marketplaceFilters')}: $activeConnectedCount',
                        style: context.type.small,
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: context.t('resetFilters'),
                          onPressed: _resetAll,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(
                          label: context.t('applyFilters'),
                          onPressed: _apply,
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

/// A restyled [RangeSlider]: thicker track, larger thumbs, no tick dots —
/// the default Material look is explicitly called out as unfinished by the
/// Ajerni UI quality rules.
class _AppRangeSlider extends StatelessWidget {
  final RangeValues values;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<RangeValues> onChanged;

  const _AppRangeSlider({
    required this.values,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final activeTrack = dark ? colors.primary : AppColors.rust;
    final inactiveTrack = dark ? context.surfaces.raised : AppColors.segmentBg;
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: activeTrack,
        inactiveTrackColor: inactiveTrack,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 12,
          elevation: 2,
        ),
        thumbColor: Colors.white,
        overlayColor: activeTrack.withValues(alpha: 0.15),
        rangeTickMarkShape: const RoundRangeSliderTickMarkShape(
          tickMarkRadius: 0,
        ),
        valueIndicatorColor: dark ? colors.primary : AppColors.green,
        valueIndicatorTextStyle: context.type.chip.copyWith(
          color: dark ? colors.onPrimary : Colors.white,
        ),
        rangeThumbShape: const RoundRangeSliderThumbShape(
          enabledThumbRadius: 12,
          elevation: 2,
        ),
      ),
      child: RangeSlider(
        values: values,
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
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

  const _AppChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final selectedBg = dark ? colors.primary : AppColors.green;
    final selectedFg = dark ? colors.onPrimary : Colors.white;
    final idleBg = dark ? context.surfaces.card : AppColors.card;
    final idleBorder = dark ? context.surfaces.borderSubtle : AppColors.border;
    final idleFg = dark ? colors.onSurface : AppColors.textMain;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? selectedBg : idleBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: selected ? selectedBg : idleBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(Icons.check, size: 16, color: selectedFg),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: context.type.chip.copyWith(
                    fontSize: 14,
                    color: selected ? selectedFg : idleFg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
