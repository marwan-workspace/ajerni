import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/tenancy_repository.dart';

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
    return before.single.condition == after.single.condition ? FindingChange.unchanged : FindingChange.changed;
  }
}

/// Matches findings by room and item name; nothing is guessed.
List<FindingComparison> compareInspectionFindings(List<InspectionFinding> checkIn, List<InspectionFinding> checkOut) {
  String plain(String value) => value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  Map<(String, String), List<InspectionFinding>> group(List<InspectionFinding> items) {
    final groups = <(String, String), List<InspectionFinding>>{};
    for (final item in items) {
      groups.putIfAbsent((plain(item.room), plain(item.item)), () => []).add(item);
    }
    return groups;
  }

  final before = group(checkIn);
  final after = group(checkOut);
  return [
    for (final key in {...before.keys, ...after.keys})
      FindingComparison(List.unmodifiable(before[key] ?? const []), List.unmodifiable(after[key] ?? const [])),
  ];
}

/// Puts a move-in and a move-out report side by side.
class InspectionComparisonCard extends ConsumerStatefulWidget {
  final String contractId;
  final List<TenancyItem> reports;
  const InspectionComparisonCard({super.key, required this.contractId, required this.reports});

  @override
  ConsumerState<InspectionComparisonCard> createState() => _InspectionComparisonCardState();
}

class _InspectionComparisonCardState extends ConsumerState<InspectionComparisonCard> {
  String? _checkIn;
  String? _checkOut;
  List<FindingComparison>? _result;
  bool _busy = false;
  bool _failed = false;

  List<TenancyItem> _options(String type) =>
      widget.reports.where((item) => item.status == type && item.submittedAt != null).toList();

  Future<void> _compare(TenancyItem start, TenancyItem end) async {
    setState(() {
      _busy = true;
      _failed = false;
      _result = null;
    });
    try {
      final repository = ref.read(tenancyRepositoryProvider);
      final [before, after] = await ref.connected(
        () => Future.wait([
          repository.get(TenancyArea.inspections, start.id),
          repository.get(TenancyArea.inspections, end.id),
        ]),
      );
      if (before.contractId != widget.contractId || after.contractId != widget.contractId) {
        throw const ConnectedApiException(404);
      }
      if (mounted) setState(() => _result = compareInspectionFindings(before.findings, after.findings));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _picker(String type, String? selected, ValueChanged<String?> onChanged) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: DropdownButtonFormField<String>(
      initialValue: selected,
      isExpanded: true,
      hint: Text(context.t('tenancyStatus_$type')),
      items: [
        for (final item in _options(type))
          DropdownMenuItem(
            value: item.id,
            child: Text(
              '${context.t('tenancyStatus_$type')} · ${formatDay(context, item.submittedAt!.toLocal())}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) => setState(() {
        onChanged(value);
        _result = null;
      }),
    ),
  );

  Widget _side(String type, List<InspectionFinding> findings) => Text(
    '${context.t('tenancyStatus_$type')}: ${findings.isEmpty ? context.t('inspectionCompareMissing') : findings.map((f) => [context.t('tenancyStatus_${f.condition}'), ?f.note].join(' · ')).join('\n')}',
    style: context.type.small,
  );

  @override
  Widget build(BuildContext context) {
    final starts = _options('check_in');
    final ends = _options('check_out');
    final start = starts.where((item) => item.id == _checkIn).firstOrNull;
    final end = ends.where((item) => item.id == _checkOut).firstOrNull;
    final wrongOrder = start != null && end != null && start.submittedAt!.isAfter(end.submittedAt!);
    return ExpandableCard(
      icon: Icons.compare_arrows,
      title: context.t('inspectionCompareTitle'),
      children: [
        if (starts.isEmpty || ends.isEmpty)
          Text(context.t('inspectionCompareNeedBoth'), style: context.type.small)
        else ...[
          _picker('check_in', start?.id, (value) => _checkIn = value),
          _picker('check_out', end?.id, (value) => _checkOut = value),
          if (wrongOrder) const ErrorNote('inspectionCompareOrder'),
          SecondaryButton(
            label: context.t('inspectionCompareAction'),
            onPressed: _busy || start == null || end == null || wrongOrder ? null : () => _compare(start, end),
          ),
          if (_busy) const BusyBar(),
          if (_failed) const ErrorNote('inspectionCompareUnavailable'),
          for (final row in _result ?? const <FindingComparison>[])
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${row.label.room} · ${row.label.item}', style: context.type.cardTitleMedium),
                  const SizedBox(height: 4),
                  StatusBadge(
                    context.t('inspectionChange_${row.change.name}'),
                    tone: switch (row.change) {
                      FindingChange.unchanged => StatusTone.good,
                      FindingChange.changed => StatusTone.bad,
                      _ => StatusTone.waiting,
                    },
                  ),
                  const SizedBox(height: 4),
                  _side('check_in', row.before),
                  _side('check_out', row.after),
                ],
              ),
            ),
        ],
      ],
    );
  }
}
