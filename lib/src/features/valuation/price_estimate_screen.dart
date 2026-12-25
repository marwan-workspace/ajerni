import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/geo/place_names.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_api.dart';
import 'rent_comparables.dart';

/// Amman apartment price estimates from the backend's `/valuation` endpoints.
/// Needs a real signed-in account, so mock mode shows an explanation instead.
class ValuationScreen extends ConsumerStatefulWidget {
  const ValuationScreen({super.key});

  @override
  ConsumerState<ValuationScreen> createState() => _ValuationScreenState();
}

class _ValuationScreenState extends ConsumerState<ValuationScreen> {
  final _size = TextEditingController();
  List<Map<String, dynamic>> _areas = [];
  String? _mode, _district, _condition;
  int? _beds;
  // Floor, bathrooms and the other optional sale details, as offered by the model.
  final Map<String, String> _extras = {};
  bool _busy = false, _error = false;
  Map<String, dynamic>? _result;

  bool get _connected => ref.read(authControllerProvider.notifier).isConnected;

  @override
  void initState() {
    super.initState();
    if (_connected) Future.microtask(_load);
  }

  @override
  void dispose() {
    _size.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final items = await ref.read(authControllerProvider.notifier).authenticated((account) async {
        final r = await account.sendAuthenticated('GET', ['valuation', 'areas']);
        if (r.statusCode != 200) throw ConnectedApiException(r.statusCode);
        return (jsonDecode(utf8.decode(r.bodyBytes)) as List).cast<Map<String, dynamic>>().toList();
      });
      if (!mounted) return;
      _areas = items;
      _mode = ['sale', 'reference'].where((mode) => items.any((v) => v['mode'] == mode)).firstOrNull ??
          items.firstOrNull?['mode'] as String?;
    } catch (_) {
      if (mounted) _error = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic>? get _areaNow => _areas.where((a) => a['mode'] == _mode && a['name'] == _district).firstOrNull;

  int? get _sqm {
    final digits = _size.text.trim().replaceAllMapped(
      RegExp('[٠-٩]'),
      (m) => (m[0]!.codeUnitAt(0) - 0x660).toString(),
    );
    return int.tryParse(digits);
  }

  Future<void> _estimate() async {
    if (_busy) return;
    setState(() {
      _error = false;
      _result = null;
      _busy = true;
    });
    try {
      final result = await ref.read(authControllerProvider.notifier).authenticated(
        (account) async => readApiObject(
          await account.sendAuthenticated(
            'POST',
            ['valuation', 'estimate'],
            body: {
              'mode': _mode,
              'neighborhood': _district,
              'bedrooms': _beds,
              if (_mode != 'reference') ...{'condition': _condition, 'areaSqm': _sqm},
              if (_mode != 'reference')
                for (final entry in _extras.entries)
                  if (((_areaNow?['extras'] as Map?)?[entry.key] as List?)?.contains(entry.value) ?? false) entry.key: entry.value,
            },
          ),
        ),
      );
      if (!mounted) return;
      final okStatus = ['insufficient_data', _mode == 'reference' ? 'benchmark' : 'estimate'];
      if (result['mode'] != _mode || !okStatus.contains(result['status'])) {
        throw const FormatException();
      }
      // One sale estimate also answers "what would it rent for?".
      final rent = _mode == 'sale' ? await _rentFor() : null;
      if (!mounted) return;
      _result = {...result, 'rent': ?rent};
    } catch (_) {
      if (mounted) _error = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The likely range when the server gives one, rounded so it does not read as
  /// exact. A published median has no range and stays one figure.
  String _headline(Map<String, dynamic> estimate) {
    final low = estimate['typicalLowerJod'] as num?, high = estimate['typicalUpperJod'] as num?;
    if (low == null || high == null) return '${estimate['jod']}';
    final step = high >= 5000 ? 1000 : 10;
    return '${(low / step).round() * step} – ${(high / step).round() * step}';
  }

  Future<Map<String, dynamic>?> _rentFor() async {
    final area = _areas.where((a) => a['mode'] == 'rent' && a['name'] == _district).firstOrNull;
    final condition = _extras['furnished'] == 'yes' ? 'furnished' : 'unfurnished';
    final size = _sqm!;
    if (area == null ||
        !(area['bedrooms'] as List).contains(_beds) ||
        !(area['conditions'] as List).contains(condition) ||
        size < (area['minArea'] as num) ||
        size > (area['maxArea'] as num)) {
      return null;
    }
    // The sale estimate still stands when the rent request fails.
    try {
      final rent = await ref.read(authControllerProvider.notifier).authenticated(
        (account) async => readApiObject(
          await account.sendAuthenticated(
            'POST',
            ['valuation', 'estimate'],
            body: {
              'mode': 'rent',
              'neighborhood': _district,
              'bedrooms': _beds,
              'condition': condition,
              'areaSqm': size,
              if (((area['extras'] as Map?)?['floor'] as List?)?.contains(_extras['floor']) ?? false) 'floor': _extras['floor'],
            },
          ),
        ),
      );
      return rent['status'] == 'estimate' ? {...rent, 'condition': condition} : null;
    } catch (_) {
      return null;
    }
  }

  /// Keeps the neighborhood and bedrooms already chosen when the other price
  /// type covers them too.
  void _switchTo(String mode) {
    final area = _areas.where((a) => a['mode'] == mode && a['name'] == _district).firstOrNull;
    _mode = mode;
    _condition = null;
    _extras.clear();
    _size.clear();
    if (area == null) _district = null;
    if (!((area?['bedrooms'] as List?)?.contains(_beds) ?? false)) _beds = null;
  }

  void _change(VoidCallback action) {
    setState(() {
      _result = null;
      _error = false;
      action();
    });
  }

  Widget _choice<T>(String title, T? selected, List<T> items, String Function(T) label, ValueChanged<T> onPick) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: DropdownButtonFormField<T>(
        key: ValueKey((title, _mode, _district, selected)),
        initialValue: selected,
        isExpanded: true,
        // Keeps long lists clear of the floating navigation bar.
        menuMaxHeight: 320,
        decoration: InputDecoration(labelText: context.t(title)),
        items: [for (final item in items) DropdownMenuItem<T>(value: item, child: Text(label(item)))],
        onChanged: _busy
            ? null
            : (value) {
                if (value != null) _change(() => onPick(value));
              },
      ),
    );
  }

  Widget _note(IconData icon, String text, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: InfoCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color ?? AppColors.green),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: context.type.body)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final header = Text(context.t('marketTitle'), style: context.type.sectionHeading);
    if (!_connected) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 140),
            children: [
              header,
              const SizedBox(height: 28),
              EmptyState(icon: Icons.insights_outlined, title: context.t('marketTitle'), body: context.t('needsConnection')),
            ],
          ),
        ),
      );
    }

    // Rent first, whatever order the areas arrive in.
    final modes = ['sale', 'rent', 'reference'].where((mode) => _areas.any((a) => a['mode'] == mode)).toList();
    final districts = _areas.where((a) => a['mode'] == _mode);
    final area = districts.where((v) => v['name'] == _district).firstOrNull;
    final benchmark = _mode == 'reference';
    final extras = benchmark ? const {} : (area?['extras'] as Map?) ?? const {};
    final valid = area != null &&
        _beds != null &&
        // Facing is often unknown, so it may stay empty.
        extras.keys.every((k) => k == 'facing' || _extras.containsKey(k)) &&
        (benchmark ||
            (_condition != null &&
                _sqm != null &&
                _sqm! >= (area['minArea'] as int) &&
                _sqm! <= (area['maxArea'] as int)));
    final result = _result;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 140),
          children: [
            header,
            const SizedBox(height: 6),
            Text(context.t('marketIntro'), style: context.type.small),
            if (!_busy && !_error && _areas.isNotEmpty && !_areas.any((i) => i['mode'] == 'rent'))
              _note(Icons.info_outline, context.t('marketRentUnavailable')),
            if (_areas.isNotEmpty) ...[
              if (modes.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SegmentedToggle(
                      labels: [for (final mode in modes) context.t('market$mode')],
                      selectedIndex: modes.indexOf(_mode ?? ''),
                      onChanged: (i) {
                        if (!_busy && modes[i] != _mode) _change(() => _switchTo(modes[i]));
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                context.t(benchmark ? 'marketBenchmark' : _mode == 'sale' ? 'marketSaleNote' : 'marketRentNote'),
                style: context.type.small,
              ),
              _choice<String>(
                'marketDistrict',
                _district,
                districts.map((a) => a['name'] as String).toList(),
                (v) => placeName(v, arabic: Localizations.localeOf(context).languageCode == 'ar'),
                (v) {
                  _district = v;
                  _beds = null;
                  _condition = null;
                  _extras.clear();
                  _size.clear();
                },
              ),
              const SizedBox(height: 6),
              Text(context.t('marketUnsupportedAreaHint'), style: context.type.small),
              if (area != null) ...[
                _choice<int>('marketBeds', _beds, (area['bedrooms'] as List).cast<int>(), (v) => v.toString(), (v) => _beds = v),
                if (!benchmark) ...[
                  _choice<String>(
                    _mode == 'sale' ? 'marketAge' : 'marketFurniture',
                    _condition,
                    (area['conditions'] as List).cast<String>(),
                    (v) => context.t('market$v'),
                    (v) => _condition = v,
                  ),
                  // Fixed order: the server does not keep the model's key order.
                  for (final key in const ['floor', 'bathrooms', 'furnished', 'outdoor', 'facing'])
                    if (extras[key] != null)
                    _choice<String>(
                      'marketX_$key',
                      _extras[key],
                      (extras[key] as List).cast<String>(),
                      (v) => context.t('marketX_${key}_$v'),
                      (v) => _extras[key] = v,
                    ),
                  const SizedBox(height: 14),
                  TextField(
                    enabled: !_busy,
                    controller: _size,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _change(() {}),
                    decoration: InputDecoration(
                      labelText: context.t('marketSize'),
                      helperText: "${ltr("${area['minArea']} – ${area['maxArea']}")} ${context.t('unitSqm')}",
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                PrimaryButton(label: context.t('marketAction'), onPressed: !_busy && valid ? _estimate : null),
              ],
            ],
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: LinearProgressIndicator(color: AppColors.green),
              ),
            if (_error) ...[
              _note(Icons.error_outline, context.t('marketError'), color: AppColors.error),
              if (_areas.isEmpty || valid) ...[
                const SizedBox(height: 10),
                SecondaryButton(label: context.t('marketRetry'), onPressed: _busy ? null : (_areas.isEmpty ? _load : _estimate)),
              ],
            ],
            if (!_busy && !_error && (_areas.isEmpty || result?['status'] == 'insufficient_data'))
              _note(Icons.info_outline, context.t('marketNone')),
            if (result != null && result['status'] != 'insufficient_data')
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: InfoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${ltr(_headline(result))} ${context.t(_mode == 'sale' ? 'marketOneOff' : 'marketMonthly')}",
                        style: context.type.priceMedium.copyWith(color: AppColors.green),
                      ),
                      if (!benchmark) ...[
                        const SizedBox(height: 6),
                        if (result['typicalLowerJod'] != null) ...[
                          Text("${context.t('marketLikelyNote')}: ${ltr("${result['typicalCoveragePercent']}%")}", style: context.type.small),
                          const SizedBox(height: 6),
                        ],
                      ],
                      if (!benchmark) ...[
                        const SizedBox(height: 8),
                        Text(context.t(_mode == 'sale' ? 'marketGuideSale' : 'marketGuideRent'), style: context.type.body),
                      ],
                      if (result['early'] == true) _note(Icons.info_outline, context.t('marketEarly')),
                      if (result['rent'] case final Map<String, dynamic> rent) ...[
                        const Divider(height: 22),
                        Text(context.t('marketRentToo_${rent['condition']}'), style: context.type.chip.copyWith(fontWeight: FontWeight.w700)),
                        Text("${ltr(_headline(rent))} ${context.t('marketMonthly')}", style: context.type.priceMedium.copyWith(color: AppColors.green)),
                        Text(context.t('marketGuideRent'), style: context.type.body),
                        if (rent['early'] == true) _note(Icons.info_outline, context.t('marketEarly')),
                        const Divider(height: 22),
                      ] else if (_mode == 'sale')
                        _note(Icons.info_outline, context.t('marketRentNone')),
                      const SizedBox(height: 10),
                      Text("${context.t('marketDate')}: ${ltr('${result['asOf']}')}", style: context.type.body),
                      Text("${context.t(benchmark ? 'marketObservations' : result['early'] == true ? 'marketTrainAll' : 'marketTrain')}: ${ltr('${result['count']}')}", style: context.type.body),
                      if (!benchmark) ...[
                        Text("${context.t('marketInterval')}: ${ltr("${result['lowerJod']} – ${result['upperJod']}")} ${context.t('unitJod')}", style: context.type.body),
                        Text("${context.t('marketValidation')}: ${ltr("${result['tested']}/${result['totalTestRows']}")}", style: context.type.small),
                        Text("${context.t('marketMae')}: ${ltr("${result['maeJod']}")} ${context.t('unitJod')}", style: context.type.small),
                        Text("${context.t('marketCoverage')}: ${ltr("${result['coveragePercent']}%")}", style: context.type.small),
                        if (_mode == 'sale') ...[
                          const SizedBox(height: 8),
                          Text(context.t('marketSaleCredit'), style: context.type.small),
                          const SelectableText(saleDataUrl, textDirection: TextDirection.ltr),
                        ],
                      ] else ...[
                        const SizedBox(height: 8),
                        const SelectableText(
                          'Dawarna Rent Index · CC BY 4.0\nhttps://dawarna.com/market/rent-index/',
                          textDirection: TextDirection.ltr,
                        ),
                        RentComparables(rows: result['comparables']),
                      ],
                      const Divider(height: 22),
                      Text(context.t('marketUncertaintyTitle'), style: context.type.chip.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(context.t('marketUncertaintyNote'), style: context.type.small),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
