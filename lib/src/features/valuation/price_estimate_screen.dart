import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../auth/connected_account_screen.dart';
import 'rent_comparables.dart';

/// Awni's Prices tab UI backed by the validated `/valuation` endpoints.
/// Preserves sale estimates, neighborhood rental references, honest
/// insufficient-data abstention, actor isolation, LTR isolation, and dark mode.
class ValuationScreen extends ConsumerStatefulWidget {
  const ValuationScreen({super.key, this.actor});
  final String? actor;

  @override
  ConsumerState<ValuationScreen> createState() => _ValuationScreenState();
}

class _ValuationScreenState extends ConsumerState<ValuationScreen> {
  final _size = TextEditingController();
  List<Map<String, dynamic>> _areas = [];
  String? _mode, _district, _condition;
  int? _beds;
  bool _busy = false, _error = false;
  Map<String, dynamic>? _result;

  bool get _connected =>
      widget.actor != null ||
      ref.read(authControllerProvider.notifier).isConnected;

  bool get _sameActor =>
      mounted &&
      (widget.actor == null ||
          ref.read(connectedAccountProvider)?.profile?.id == widget.actor);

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
    if (!_sameActor) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final items = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() async {
            final r = await ref
                .read(connectedAccountRepositoryProvider)
                .sendAuthenticated('GET', ['valuation', 'areas']);
            if (r.statusCode != 200) throw ConnectedApiException(r.statusCode);
            return (jsonDecode(utf8.decode(r.bodyBytes)) as List)
                .cast<Map<String, dynamic>>()
                .toList();
          });
      if (!_sameActor) return;
      _areas = items;
      _mode = items.any((v) => v['mode'] == 'reference')
          ? 'reference'
          : items.firstOrNull?['mode'] as String?;
    } catch (_) {
      if (_sameActor) _error = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int? get _sqm {
    final digits = _size.text.trim().replaceAllMapped(
      RegExp('[٠-٩]'),
      (m) => (m[0]!.codeUnitAt(0) - 0x660).toString(),
    );
    return int.tryParse(digits);
  }

  Future<void> _estimate() async {
    if (_busy || !_sameActor) return;
    setState(() {
      _error = false;
      _result = null;
      _busy = true;
    });
    try {
      final result = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () async => readApiObject(
              await ref
                  .read(connectedAccountRepositoryProvider)
                  .sendAuthenticated(
                    'POST',
                    ['valuation', 'estimate'],
                    body: {
                      'mode': _mode,
                      'neighborhood': _district,
                      'bedrooms': _beds,
                      if (_mode != 'reference') ...{
                        'condition': _condition,
                        'areaSqm': _sqm,
                      },
                    },
                  ),
            ),
          );
      if (!_sameActor) return;
      final okStatus = [
        'insufficient_data',
        _mode == 'reference' ? 'benchmark' : 'estimate',
      ];
      if (result['mode'] != _mode || !okStatus.contains(result['status'])) {
        throw const FormatException();
      }
      _result = result;
    } catch (_) {
      if (_sameActor) _error = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _change(VoidCallback action) {
    setState(() {
      _result = null;
      _error = false;
      action();
    });
  }

  Widget _choice<T>(
    String title,
    T? selected,
    List<T> items,
    String Function(T) label,
    ValueChanged<T> onPick,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: DropdownButtonFormField<T>(
        key: ValueKey((title, _mode, _district, selected)),
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: context.t(title)),
        items: [
          for (final item in items)
            DropdownMenuItem<T>(value: item, child: Text(label(item))),
        ],
        onChanged: _busy
            ? null
            : (value) {
                if (value != null) _change(() => onPick(value));
              },
      ),
    );
  }

  Widget _note(IconData icon, String text, {Color? color}) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: InfoCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color ?? (dark ? colors.primary : AppColors.green)),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: context.type.body)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accent = dark ? colors.primary : AppColors.green;
    final pageBg = dark ? context.surfaces.page : AppColors.sand;
    final header = Text(
      context.t('marketTitle'),
      style: context.type.sectionHeading,
    );
    if (widget.actor != null &&
        ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return Scaffold(
        backgroundColor: pageBg,
        body: Center(child: Text(context.t('connectedSignIn'))),
      );
    }
    if (!_connected) {
      return Scaffold(
        backgroundColor: pageBg,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenPadding,
              24,
              AppDimens.screenPadding,
              140,
            ),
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

    final districts = _areas.where((a) => a['mode'] == _mode);
    final area = districts.where((v) => v['name'] == _district).firstOrNull;
    final benchmark = _mode == 'reference';
    final valid =
        area != null &&
        _beds != null &&
        (benchmark ||
            (_condition != null &&
                _sqm != null &&
                _sqm! >= (area['minArea'] as int) &&
                _sqm! <= (area['maxArea'] as int)));
    final result = _result;

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.screenPadding,
            24,
            AppDimens.screenPadding,
            140,
          ),
          children: [
            header,
            const SizedBox(height: 6),
            Text(context.t('marketIntro'), style: context.type.small),
            if (!_busy &&
                !_error &&
                _areas.isNotEmpty &&
                !_areas.any((i) => i['mode'] == 'rent'))
              _note(Icons.info_outline, context.t('marketRentUnavailable')),
            if (_areas.isNotEmpty) ...[
              _choice<String>(
                'marketType',
                _mode,
                _areas.map((a) => a['mode'] as String).toSet().toList(),
                (v) => context.t('market$v'),
                (v) {
                  _mode = v;
                  _district = null;
                  _beds = null;
                  _condition = null;
                  _size.clear();
                },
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
                (v) => v,
                (v) {
                  _district = v;
                  _beds = null;
                  _condition = null;
                  _size.clear();
                },
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  context.t('marketUnsupportedAreaHint'),
                  style: context.type.small,
                ),
              ),
              if (area != null) ...[
                _choice<int>(
                  'marketBeds',
                  _beds,
                  (area['bedrooms'] as List).cast<int>(),
                  (v) => v.toString(),
                  (v) => _beds = v,
                ),
                if (!benchmark) ...[
                  _choice<String>(
                    _mode == 'sale' ? 'marketAge' : 'marketFurniture',
                    _condition,
                    (area['conditions'] as List).cast<String>(),
                    (v) => context.t('market$v'),
                    (v) => _condition = v,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    enabled: !_busy,
                    controller: _size,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _change(() {}),
                    decoration: InputDecoration(
                      labelText: context.t('marketSize'),
                      helperText:
                          "${ltr("${area['minArea']} – ${area['maxArea']}")} ${context.t('unitSqm')}",
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                PrimaryButton(
                  label: context.t('marketAction'),
                  onPressed: !_busy && valid ? _estimate : null,
                ),
              ],
            ],
            if (_busy)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: LinearProgressIndicator(color: accent),
              ),
            if (_error) ...[
              _note(
                Icons.error_outline,
                context.t('marketError'),
                color: colors.error,
              ),
              if (_areas.isEmpty || valid) ...[
                const SizedBox(height: 10),
                SecondaryButton(
                  label: context.t('marketRetry'),
                  onPressed: _busy ? null : (_areas.isEmpty ? _load : _estimate),
                ),
              ],
            ],
            if (!_busy &&
                !_error &&
                (_areas.isEmpty || result?['status'] == 'insufficient_data'))
              _note(Icons.info_outline, context.t('marketNone')),
            if (result != null && result['status'] != 'insufficient_data')
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: InfoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${ltr('${result['jod']}')} ${context.t(_mode == 'sale' ? 'marketOneOff' : 'marketMonthly')}",
                        style: context.type.priceMedium.copyWith(color: accent),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "${context.t('marketDate')}: ${ltr('${result['asOf']}')}",
                        style: context.type.body,
                      ),
                      Text(
                        "${context.t(benchmark ? 'marketObservations' : 'marketTrain')}: ${ltr('${result['count']}')}",
                        style: context.type.body,
                      ),
                      if (!benchmark) ...[
                        const SizedBox(height: 6),
                        Text(
                          "${context.t('marketInterval')}: ${ltr("${result['lowerJod']} – ${result['upperJod']}")} ${context.t('unitJod')}",
                          style: context.type.body,
                        ),
                        Text(
                          "${context.t('marketValidation')}: ${ltr("${result['tested']}/${result['totalTestRows']}")}",
                          style: context.type.small,
                        ),
                        Text(
                          "${context.t('marketMae')}: ${ltr("${result['maeJod']}")} ${context.t('unitJod')}",
                          style: context.type.small,
                        ),
                        Text(
                          "${context.t('marketCoverage')}: ${ltr("${result['coveragePercent']}%")}",
                          style: context.type.small,
                        ),
                        if (_mode == 'sale') ...[
                          const SizedBox(height: 8),
                          const SelectableText(
                            saleDataCredit,
                            textDirection: TextDirection.ltr,
                          ),
                        ],
                      ] else ...[
                        const SizedBox(height: 8),
                        const SelectableText(
                          'Dawarna Rent Index · CC BY 4.0\nhttps://dawarna.com/market/rent-index/',
                          textDirection: TextDirection.ltr,
                        ),
                        RentComparables(rows: result['comparables']),
                      ],
                      if (result['disclaimer'] case final String note
                          when note.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(note.trim(), style: context.type.small),
                      ],
                      const Divider(height: 22),
                      Text(
                        context.t('marketUncertaintyTitle'),
                        style: context.type.chip.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.t('marketUncertaintyNote'),
                        style: context.type.small,
                      ),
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
