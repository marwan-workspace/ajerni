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
import '../../core/widgets/journey_widgets.dart';
import '../../data/repositories/connected_api.dart';

/// Credit link required by the licence of the sale data; the wording around it is `marketSaleCredit`.
const saleDataUrl = 'https://doi.org/10.17632/jc37zs34f5.2';

/// Credit for the published area rents, also required by their licence.
const rentIndexCredit = 'Dawarna Rent Index · CC BY 4.0\nhttps://dawarna.com/market/rent-index/';

/// Amman apartment price estimates from the backend's `/valuation` endpoints.
/// Needs a real signed-in account, so mock mode shows an explanation instead.
class ValuationScreen extends ConsumerStatefulWidget {
  const ValuationScreen({super.key});

  @override
  ConsumerState<ValuationScreen> createState() => _ValuationScreenState();
}

class _ValuationScreenState extends ConsumerState<ValuationScreen> {
  final _size = TextEditingController();
  final _submitKey = GlobalKey();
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
      _mode =
          ['reference', 'sale'].where((mode) => items.any((v) => v['mode'] == mode)).firstOrNull ??
          items.firstOrNull?['mode'] as String?;
    } catch (_) {
      if (mounted) _error = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic>? get _areaNow => _areas.where((a) => a['mode'] == _mode && a['name'] == _district).firstOrNull;

  int? get _sqm {
    final digits = _size.text.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => (m[0]!.codeUnitAt(0) - 0x660).toString());
    return int.tryParse(digits);
  }

  Future<void> _estimate() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _error = false;
      _result = null;
      _busy = true;
    });
    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .authenticated(
            (account) async => readApiObject(
              await account.sendAuthenticated(
                'POST',
                ['valuation', 'estimate'],
                body: {
                  'mode': _mode,
                  'neighborhood': _district,
                  'bedrooms': _beds,
                  'condition': ?_condition,
                  'areaSqm': ?_sqm,
                  for (final entry in _extras.entries)
                    if (((_areaNow?['extras'] as Map?)?[entry.key] as List?)?.contains(entry.value) ?? false)
                      entry.key: entry.value,
                },
              ),
            ),
          );
      if (!mounted) return;
      final okStatus = ['insufficient_data', _mode == 'reference' ? 'benchmark' : 'estimate'];
      if (result['mode'] != _mode || !okStatus.contains(result['status'])) {
        throw const FormatException();
      }
      // A sale estimate also shows the usual rent in the same area.
      final rent = _mode == 'sale' ? await _rentFor() : null;
      if (!mounted) return;
      _result = {...result, 'rent': ?rent};
    } catch (_) {
      if (mounted) _error = true;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        // The answer can start below the viewport. Its preceding button is already laid out.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final button = _submitKey.currentContext;
          if (!mounted || button == null || _busy || (!_error && _result == null)) return;
          Scrollable.ensureVisible(
            button,
            alignment: 0.05,
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 240),
            curve: Curves.easeOut,
          );
        });
      }
    }
  }

  /// Sale prices to the nearest thousand, rents to the dinar, with commas.
  String _money(num jod) {
    final step = jod >= 5000 ? 1000 : 1;
    return groupDigits('${(jod / step).round() * step}');
  }

  List<Widget> _answer(Map<String, dynamic> result, bool benchmark) {
    final similar = result['similarCount'] as int?;
    final sale = _mode == 'sale';
    final big = context.type.priceMedium.copyWith(color: AppColors.green, fontSize: 30);
    final unit = context.t(sale ? 'unitJod' : 'marketMonthly');
    final place = placeName(_district ?? '', arabic: Localizations.localeOf(context).languageCode == 'ar');
    // Ads behind the figure for this neighborhood; under 30 is thin.
    final ads = result['count'] as int?;
    String money(String key) => ltr(_money(result[key] as num));
    return [
      Text(context.t(sale
            ? 'marketEstimatedPrice'
            : result['areaJod'] == null
            ? 'marketTypicalRent'
            : 'marketRoughRent'), style: context.type.small),
      Text('${money('jod')} $unit', style: big),
      if (result['typicalLowerJod'] != null && result['typicalUpperJod'] != null) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (label, key) in const [
              ('marketLowest', 'typicalLowerJod'),
              ('marketHighest', 'typicalUpperJod'),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: StatTile(label: context.t(label), value: '${money(key)} ${context.t('unitJod')}'),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(context.t('marketRangeNote'), style: context.type.small),
      ],
      if (similar != null) ...[
        const SizedBox(height: 10),
        Text(
          context
              .t('marketSimilar_${result['similarScope']}')
              .replaceFirst('{count}', ltr('$similar'))
              .replaceFirst('{area}', place)
              .replaceFirst('{low}', money('similarLowerJod'))
              .replaceFirst('{high}', money('similarUpperJod')),
          style: context.type.body,
        ),
        // Better said out loud than left for the reader to spot.
        if ((result['jod'] as num) < (result['similarLowerJod'] as num) ||
            (result['jod'] as num) > (result['similarUpperJod'] as num))
          Text(context.t('marketDisagrees'), style: context.type.body),
      ],
      if (benchmark) ...[
        Text(
          result['areaJod'] == null
              ? context.t('marketAreaNote')
              : context.t('marketRoughNote').replaceFirst('{rent}', money('areaJod')),
          style: context.type.body,
        ),
        Text("${context.t('marketObservations')}: ${ltr('$ads')}", style: context.type.small),
      ],
      if (ads != null && ads < 30) Text(context.t('marketFewAds'), style: context.type.body),
      if (result['rent'] case final Map<String, dynamic> rent) ...[
        const Divider(height: 22),
        Text(context.t('marketAreaRent'), style: context.type.small),
        Text(
          "${ltr(_money(rent['jod'] as num))} ${context.t('marketMonthly')}",
          style: context.type.priceMedium.copyWith(color: AppColors.green),
        ),
      ],
      const Divider(height: 22),
      // Both data licences require the credit.
      if (sale || result['areaJod'] != null) ...[
        Text(context.t('marketSaleCredit'), style: context.type.small),
        SelectableText(saleDataUrl, style: context.type.small, textDirection: TextDirection.ltr),
      ],
      if (benchmark || result['rent'] != null)
        SelectableText(rentIndexCredit, style: context.type.small, textDirection: TextDirection.ltr),
    ];
  }

  /// The published area median, not an estimate for this particular home.
  Future<Map<String, dynamic>?> _rentFor() async {
    final covered = _areas.any(
      (a) => a['mode'] == 'reference' && a['name'] == _district && (a['bedrooms'] as List).contains(_beds),
    );
    if (!covered) return null;
    // The sale estimate still stands when the rent request fails.
    try {
      final rent = await ref
          .read(authControllerProvider.notifier)
          .authenticated(
            (account) async => readApiObject(
              await account.sendAuthenticated(
                'POST',
                ['valuation', 'estimate'],
                body: {'mode': 'reference', 'neighborhood': _district, 'bedrooms': _beds},
              ),
            ),
          );
      return rent['status'] == 'benchmark' ? rent : null;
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
            padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 188),
            children: [
              header,
              const SizedBox(height: 28),
              EmptyState(
                icon: Icons.insights_outlined,
                title: context.t('marketTitle'),
                body: context.t('needsConnection'),
              ),
            ],
          ),
        ),
      );
    }

    // Monthly rent first, whatever order the areas arrive in.
    final modes = ['reference', 'rent', 'sale'].where((mode) => _areas.any((a) => a['mode'] == mode)).toList();
    final districts = _areas.where((a) => a['mode'] == _mode);
    final area = districts.where((v) => v['name'] == _district).firstOrNull;
    final benchmark = _mode == 'reference';
    final extras = (area?['extras'] as Map?) ?? const {};
    // Rent works from the bedrooms alone; its other details are optional.
    final detailed = !benchmark || area?['minArea'] != null;
    final sizeFits =
        area?['minArea'] != null &&
        _sqm != null &&
        _sqm! >= (area!['minArea'] as int) &&
        _sqm! <= (area['maxArea'] as int);
    final valid =
        area != null &&
        _beds != null &&
        (benchmark ? _size.text.trim().isEmpty || sizeFits : _condition != null && sizeFits);
    final result = _result;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 188),
          children: [
            header,
            const SizedBox(height: 6),
            Text(context.t('marketIntro'), style: context.type.small),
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
                context.t(
                  benchmark
                      ? 'marketBenchmark'
                      : _mode == 'sale'
                      ? 'marketSaleNote'
                      : 'marketRentNote',
                ),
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
                // Every common size is offered; rent says so when it has no figure.
                _choice<int>(
                  'marketBeds',
                  _beds,
                  benchmark ? const [1, 2, 3, 4] : (area['bedrooms'] as List).cast<int>(),
                  (v) => v.toString(),
                  (v) => _beds = v,
                ),
                if (detailed) ...[
                  if (benchmark) ...[
                    const SizedBox(height: 14),
                    Text(context.t('marketOptional'), style: context.type.small),
                  ],
                  _choice<String>(
                    _mode == 'rent' ? 'marketFurniture' : 'marketAge',
                    _condition,
                    (area['conditions'] as List).cast<String>(),
                    (v) => context.t('market$v'),
                    (v) => _condition = v,
                  ),
                  if (!benchmark && extras.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(context.t('marketOptional'), style: context.type.small),
                  ],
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
                PrimaryButton(
                  key: _submitKey,
                  label: context.t('marketAction'),
                  onPressed: !_busy && valid ? _estimate : null,
                ),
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
                SecondaryButton(
                  label: context.t('marketRetry'),
                  onPressed: _busy ? null : (_areas.isEmpty ? _load : _estimate),
                ),
              ],
            ],
            if (!_busy && !_error && (_areas.isEmpty || result?['status'] == 'insufficient_data'))
              _note(Icons.info_outline, context.t('marketNone')),
            if (result != null && result['status'] != 'insufficient_data')
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: InfoCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _answer(result, benchmark)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
