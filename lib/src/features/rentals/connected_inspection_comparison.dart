import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/tenancy_repository.dart';
import '../auth/connected_account_screen.dart';

enum FindingChange { unchanged, changed, checkInOnly, checkOutOnly, ambiguous }

class FindingComparison {
  FindingComparison(this.before, this.after);

  final List<InspectionFinding> before;
  final List<InspectionFinding> after;

  InspectionFinding get label => before.isEmpty ? after.first : before.first;

  FindingChange get change {
    if (before.length > 1 || after.length > 1) return FindingChange.ambiguous;
    if (after.isEmpty) return FindingChange.checkInOnly;
    if (before.isEmpty) return FindingChange.checkOutOnly;
    return before.single.condition == after.single.condition
        ? FindingChange.unchanged
        : FindingChange.changed;
  }
}

String _normalized(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

List<FindingComparison> compareInspectionFindings(
  List<InspectionFinding> checkIn,
  List<InspectionFinding> checkOut,
) {
  Map<(String, String), List<InspectionFinding>> group(
    List<InspectionFinding> items,
  ) {
    final groups = <(String, String), List<InspectionFinding>>{};
    for (final item in items) {
      final key = (_normalized(item.room), _normalized(item.item));
      groups.putIfAbsent(key, () => []).add(item);
    }
    return groups;
  }

  final before = group(checkIn);
  final after = group(checkOut);
  return [
    for (final key in {...before.keys, ...after.keys})
      FindingComparison(
        List.unmodifiable(before[key] ?? const []),
        List.unmodifiable(after[key] ?? const []),
      ),
  ];
}

class ConnectedInspectionComparison extends ConsumerStatefulWidget {
  const ConnectedInspectionComparison({
    super.key,
    required this.contractId,
    required this.actor,
    required this.reports,
  });

  final String contractId;
  final String actor;
  final List<TenancyItem> reports;

  @override
  ConsumerState<ConnectedInspectionComparison> createState() =>
      _ConnectedInspectionComparisonState();
}

class _ConnectedInspectionComparisonState
    extends ConsumerState<ConnectedInspectionComparison> {
  String? _checkIn;
  String? _checkOut;
  Future<List<FindingComparison>>? _comparison;

  Iterable<TenancyItem> _options(String type) => widget.reports.where(
    (item) =>
        item.contractId == widget.contractId &&
        item.status == type &&
        item.submittedAt != null,
  );

  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;

  Future<List<FindingComparison>> _load(
    TenancyItem start,
    TenancyItem end,
  ) async {
    final repository = ref.read(tenancyRepositoryProvider);
    final results = await ref
        .read(connectedAccountProvider.notifier)
        .runAuthenticated(
          () => Future.wait([
            repository.get(TenancyArea.inspections, start.id),
            repository.get(TenancyArea.inspections, end.id),
          ]),
        );
    final [before, after] = results;
    if (!mounted ||
        !_sameActor ||
        before.id != start.id ||
        after.id != end.id ||
        before.contractId != widget.contractId ||
        after.contractId != widget.contractId ||
        before.status != 'check_in' ||
        after.status != 'check_out') {
      throw const ConnectedApiException(404);
    }
    return compareInspectionFindings(before.findings, after.findings);
  }

  void _select(String side, String? id) {
    setState(() {
      if (side == 'check_in') {
        _checkIn = id;
      } else {
        _checkOut = id;
      }
      _comparison = null;
    });
  }

  Widget _selector(String type, String? selected) {
    final options = _options(type);
    return DropdownButton<String>(
      isExpanded: true,
      hint: Text(context.t('tenancyStatus_$type')),
      value: options.any((item) => item.id == selected) ? selected : null,
      items: [
        for (final item in options)
          DropdownMenuItem(
            value: item.id,
            child: Text(
              '${context.t('tenancyStatus_$type')} · '
              '${formatConnectedLocalTime(context, item.submittedAt!)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) => _select(type, value),
    );
  }

  Widget _side(String type, List<InspectionFinding> findings) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        context.t('tenancyStatus_$type'),
        style: Theme.of(context).textTheme.labelLarge,
      ),
      if (findings.isEmpty) Text(context.t('inspectionCompareMissing')),
      for (final finding in findings)
        Text(
          [
            context.t('tenancyStatus_${finding.condition}'),
            if (finding.note case final String note) note,
          ].join('\n'),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return const SizedBox.shrink();
    }
    final start = _options(
      'check_in',
    ).where((item) => item.id == _checkIn).firstOrNull;
    final end = _options(
      'check_out',
    ).where((item) => item.id == _checkOut).firstOrNull;
    final wrongOrder =
        start != null &&
        end != null &&
        start.submittedAt!.isAfter(end.submittedAt!);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(context.t('inspectionCompareTitle')),
      children: [
        if (_options('check_in').isEmpty || _options('check_out').isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(context.t('inspectionCompareNeedBoth')),
          )
        else ...[
          _selector('check_in', _checkIn),
          _selector('check_out', _checkOut),
          if (wrongOrder) Text(context.t('inspectionCompareOrder')),
          OutlinedButton(
            onPressed: start == null || end == null || wrongOrder
                ? null
                : () {
                    final pending = _load(start, end);
                    setState(() {
                      _comparison = pending;
                    });
                  },
            child: Text(context.t('inspectionCompareAction')),
          ),
          if (_comparison != null)
            FutureBuilder<List<FindingComparison>>(
              future: _comparison,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError) {
                  return Text(context.t('inspectionCompareUnavailable'));
                }
                return Column(
                  children: [
                    for (final row in snapshot.requireData)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${row.label.room} · ${row.label.item}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                context.t(
                                  'inspectionChange_${row.change.name}',
                                ),
                              ),
                              const SizedBox(height: 8),
                              _side('check_in', row.before),
                              const SizedBox(height: 8),
                              _side('check_out', row.after),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ],
    );
  }
}
