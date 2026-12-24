import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../auth/connected_account_screen.dart';
import 'rent_comparables.dart';

class ValuationScreen extends ConsumerStatefulWidget {
  const ValuationScreen({super.key, required this.actor});
  final String actor;
  @override
  ConsumerState<ValuationScreen> createState() => _MarketState();
}

class _MarketState extends ConsumerState<ValuationScreen> {
  final _size = TextEditingController();
  List<Map<String, dynamic>> _areas = [];
  String? _mode, _district, _condition;
  int? _beds;
  bool _busy = true, _error = false;
  Map<String, dynamic>? _result;
  bool get _active =>
      mounted &&
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;
  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _size.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!_active) return;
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
      if (_active) {
        _areas = items;
        _mode = items.any((v) => v['mode'] == 'reference')
            ? 'reference'
            : items.firstOrNull?['mode'] as String?;
      }
    } catch (_) {
      if (_active) _error = true;
    } finally {
      if (_active) setState(() => _busy = false);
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
    if (!_active || _busy) return;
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
      if (!_active) return;
      if (result['mode'] != _mode ||
          ![
            'insufficient_data',
            _mode == 'reference' ? 'benchmark' : 'estimate',
          ].contains(result['status'])) {
        throw const FormatException();
      }
      _result = result;
    } catch (_) {
      if (_active) _error = true;
    } finally {
      if (_active) setState(() => _busy = false);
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
        itemHeight: null,
        decoration: InputDecoration(
          labelText: context.t(title),
          border: const OutlineInputBorder(),
        ),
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

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.t('connectedSignIn'))),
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
      appBar: AppBar(title: Text(context.t('marketTitle'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Text(context.t('marketIntro')),
              if (!_busy &&
                  !_error &&
                  _areas.isNotEmpty &&
                  !_areas.any((item) => item['mode'] == 'rent')) ...[
                const SizedBox(height: 16),
                Semantics(
                  container: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(context.t('marketRentUnavailable')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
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
                            "${area['minArea']} – ${area['maxArea']} m²",
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: !_busy && valid ? _estimate : null,
                    child: Text(context.t('marketAction')),
                  ),
                ],
              ],
              if (_busy) const LinearProgressIndicator(),
              if (_error) ...[
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Theme.of(
                              context,
                            ).colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.t('marketError'),
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_areas.isEmpty || valid) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _busy
                        ? null
                        : _areas.isEmpty
                        ? _load
                        : _estimate,
                    icon: const Icon(Icons.refresh),
                    label: Text(context.t('marketRetry')),
                  ),
                ],
              ],
              if (!_busy &&
                  !_error &&
                  (_areas.isEmpty ||
                      result?['status'] == 'insufficient_data')) ...[
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(context.t('marketNone'))),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              if (result != null && result['status'] != 'insufficient_data')
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Card(
                    // Keep the amount accessible beside the selectable attribution.
                    semanticContainer: false,
                    elevation: 0,
                    color: Theme.of(context).colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${result['jod']} ${context.t(_mode == 'sale' ? 'marketOneOff' : 'marketMonthly')}",
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text("${context.t('marketDate')} ${result['asOf']}"),
                          Text(
                            "${context.t(benchmark ? 'marketObservations' : 'marketTrain')} ${result['count']}",
                          ),
                          if (!benchmark) ...[
                            const SizedBox(height: 6),
                            Text(
                              "${context.t('marketInterval')} ${result['lowerJod']} – ${result['upperJod']} JOD",
                            ),
                            Text(
                              "${context.t('marketValidation')} ${result['tested']}/${result['totalTestRows']}",
                            ),
                            Text(
                              "${context.t('marketMae')} ${result['maeJod']} JOD",
                            ),
                            Text(
                              "${context.t('marketCoverage')} ${result['coveragePercent']}%",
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
                            ),
                            RentComparables(rows: result['comparables']),
                          ],
                        ],
                      ),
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
