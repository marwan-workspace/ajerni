import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. Map search is a placeholder (map provider
/// undecided — handoff section 3).
class SearchFiltersScreen extends ConsumerStatefulWidget {
  const SearchFiltersScreen({super.key});

  @override
  ConsumerState<SearchFiltersScreen> createState() => _SearchFiltersScreenState();
}

class _SearchFiltersScreenState extends ConsumerState<SearchFiltersScreen> {
  RangeValues _priceRange = const RangeValues(200, 800);
  RangeValues _sizeRange = const RangeValues(50, 200);
  int _duration = 12;

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(listingsProvider);
    final matchCount = listingsAsync.maybeWhen(
      data: (listings) => listings.where((l) {
        final priceOk = l.priceJod >= _priceRange.start && l.priceJod <= _priceRange.end;
        final sizeOk = l.areaSqm >= _sizeRange.start && l.areaSqm <= _sizeRange.end;
        final durationOk = l.leaseDurationMonths == _duration;
        return priceOk && sizeOk && durationOk;
      }).length,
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
                    decoration: InputDecoration(
                      hintText: context.t('searchHint'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(context.t('priceRangeFilter'), style: context.type.cardTitleMedium),
                      LtrText(
                        '${_priceRange.start.round()} – ${_priceRange.end.round()} JOD',
                        style: context.type.cardTitleMedium.copyWith(color: AppColors.rustText),
                      ),
                    ],
                  ),
                  _AppRangeSlider(
                    values: _priceRange,
                    min: 100,
                    max: 1500,
                    divisions: 28,
                    onChanged: (v) => setState(() => _priceRange = v),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(context.t('sizeFilter'), style: context.type.cardTitleMedium),
                      LtrText(
                        '${_sizeRange.start.round()} – ${_sizeRange.end.round()} m²',
                        style: context.type.cardTitleMedium.copyWith(color: AppColors.rustText),
                      ),
                    ],
                  ),
                  _AppRangeSlider(
                    values: _sizeRange,
                    min: 30,
                    max: 400,
                    divisions: 37,
                    onChanged: (v) => setState(() => _sizeRange = v),
                  ),
                  const SizedBox(height: 20),
                  Text(context.t('leaseTermFilter'), style: context.type.cardTitleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    children: [6, 12, 24].map((m) {
                      final selected = _duration == m;
                      return _AppChoiceChip(
                        label: context.t('monthsUnit', {'n': m}),
                        selected: selected,
                        onTap: () => setState(() => _duration = m),
                      );
                    }).toList(),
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
                            _priceRange = const RangeValues(200, 800);
                            _sizeRange = const RangeValues(50, 200);
                            _duration = 12;
                          }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(label: context.t('applyFilters'), onPressed: () => context.pop()),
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
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: AppColors.rust,
        inactiveTrackColor: AppColors.segmentBg,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12, elevation: 2),
        thumbColor: Colors.white,
        overlayColor: AppColors.rust.withValues(alpha: 0.15),
        rangeTickMarkShape: const RoundRangeSliderTickMarkShape(tickMarkRadius: 0),
        valueIndicatorColor: AppColors.green,
        valueIndicatorTextStyle: context.type.chip.copyWith(color: Colors.white),
        rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 12, elevation: 2),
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
