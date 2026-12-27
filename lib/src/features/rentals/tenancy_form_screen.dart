import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/rental_offers_repository.dart' show RentalOfferTerms;
import '../../data/repositories/tenancy_repository.dart';

String tenancyErrorKey(Object error) => switch (error) {
  ConnectedApiException(status: 403) || ConnectedApiException(status: 404) => 'tenancyUnavailable',
  ConnectedApiException(status: 409) => 'tenancyConflict',
  ConnectedApiException(status: 400) || FormatException() => 'tenancyInvalid',
  _ => 'inboxLoadFailed',
};

/// Creates a rent charge, repair request or inspection, or (with [item] and
/// [action]) moves an existing one to its next step.
class TenancyFormScreen extends ConsumerStatefulWidget {
  final TenancyArea area;
  final String contractId;
  final TenancyItem? item;
  final String? action;

  /// The lease a new rent charge belongs to; its due date must fall inside.
  final ({DateTime start, DateTime? end})? lease;
  const TenancyFormScreen({
    super.key,
    required this.area,
    required this.contractId,
    this.item,
    this.action,
    this.lease,
  });

  @override
  ConsumerState<TenancyFormScreen> createState() => _TenancyFormScreenState();
}

class _TenancyFormScreenState extends ConsumerState<TenancyFormScreen> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  final _findings = <InspectionFinding>[];
  DateTime? _date;
  String _priority = 'routine';
  String _type = 'check_in';
  bool _busy = false;
  TenancyCommand? _pending;
  String? _error;

  bool get _schedules => widget.action == 'scheduled';
  bool get _isNew => widget.action == null;
  bool get _locked => _busy || _pending != null;
  String get _label => _isNew ? 'tenancyCreate_${widget.area.name}' : 'tenancyAction_${widget.action}';

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final first = _schedules ? now : (widget.lease?.start ?? DateTime(now.year - 1));
    final later = DateTime(now.year + 5, 12, 31);
    final last = _schedules ? later : (widget.lease?.end ?? (later.isAfter(first) ? later : first));
    var initial = _date ?? now;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final day = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last);
    if (day == null || !mounted) return;
    if (!_schedules) {
      setState(() => _date = day);
      return;
    }
    final clock = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date ?? now));
    if (clock == null || !mounted) return;
    final moment = DateTime(day.year, day.month, day.day, clock.hour, clock.minute);
    setState(() {
      _date = moment.isAfter(DateTime.now()) ? moment : null;
      _error = _date == null ? 'tenancyInvalid' : null;
    });
  }

  Future<void> _editFinding([int? index]) async {
    final result = await showDialog<InspectionFinding>(
      context: context,
      builder: (_) => _FindingDialog(existing: index == null ? null : _findings[index]),
    );
    if (result == null || !mounted) return;
    setState(() => index == null ? _findings.add(result) : _findings[index] = result);
  }

  TenancyCommand _command() {
    final note = _text.text.trim().isEmpty ? null : _text.text.trim();
    final item = widget.item;
    if (item != null) {
      if (_schedules && (_date == null || !_date!.isAfter(DateTime.now()))) {
        throw const FormatException('A future visit time is required');
      }
      final repairs = widget.area == TenancyArea.maintenance;
      return TenancyCommand(
        widget.area,
        id: item.id,
        action: repairs ? 'status' : widget.action,
        body: repairs
            ? {'status': widget.action, 'note': note, 'scheduledFor': _date?.toUtc().toIso8601String()}
            : null,
      );
    }
    return TenancyCommand(
      widget.area,
      body: {
        'contractId': widget.contractId,
        ...switch (widget.area) {
          TenancyArea.rent => {
            'dueOn': RentalOfferTerms.calendarDate(_date ?? (throw const FormatException('Due date required'))),
          },
          TenancyArea.maintenance =>
            _title.text.trim().isEmpty || note == null
                ? throw const FormatException('Title and description required')
                : {'title': _title.text.trim(), 'priority': _priority, 'description': note},
          TenancyArea.inspections =>
            _findings.isEmpty
                ? throw const FormatException('At least one finding required')
                : {
                    'type': _type,
                    'summaryNotes': note,
                    'findings': [for (final finding in _findings) finding.toJson()],
                  },
        },
      },
    );
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final command = _pending ??= _command();
      final saved = await ref.connected(() => ref.read(tenancyRepositoryProvider).send(command));
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      final settled = error is FormatException || (error is ConnectedApiException && error.status < 500);
      if (settled) _pending = null;
      if (mounted) setState(() => _error = settled ? tenancyErrorKey(error) : 'tenancyRetry');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section(String key) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(context.t(key), style: context.type.cardTitleMedium),
  );

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final needsDate = _schedules || (_isNew && widget.area == TenancyArea.rent);
    final needsText = widget.area != TenancyArea.rent;
    return JourneyPage(
      header: JourneyHeader(
        title: context.t('tenancy_${widget.area.name}'),
        heroTitle: context.t(_label),
        subtitle: context.t(widget.area == TenancyArea.rent ? 'tenancySimulation' : 'tenancyHint_${widget.area.name}'),
      ),
      action: PrimaryButton(
        label: context.t(_pending != null && !_busy ? 'offerRetryAction' : _label),
        onPressed: _busy ? null : _submit,
      ),
      children: [
        if (needsDate) ...[
          _section(_schedules ? 'viewingChooseTime' : 'tenancySelectDue'),
          PickerField(
            icon: Icons.event_outlined,
            value: date == null ? null : (_schedules ? formatMoment(context, date) : formatDay(context, date)),
            hint: context.t(_schedules ? 'viewingChooseTime' : 'tenancySelectDue'),
            onTap: _locked ? null : _pick,
          ),
          const SizedBox(height: 18),
        ],
        if (_isNew && widget.area == TenancyArea.maintenance) ...[
          _section('tenancyReportTitle'),
          TextField(
            controller: _title,
            enabled: !_locked,
            maxLength: 120,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.build_outlined)),
          ),
          const SizedBox(height: 6),
          _section('tenancyPriority'),
          SegmentedToggle(
            labels: [context.t('tenancyStatus_routine'), context.t('tenancyStatus_urgent')],
            selectedIndex: _priority == 'urgent' ? 1 : 0,
            onChanged: (i) {
              if (!_locked) setState(() => _priority = i == 1 ? 'urgent' : 'routine');
            },
          ),
          const SizedBox(height: 18),
        ],
        if (_isNew && widget.area == TenancyArea.inspections) ...[
          _section('tenancyInspectionType'),
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.fact_check_outlined)),
            items: [
              for (final value in ['check_in', 'routine', 'check_out'])
                DropdownMenuItem(value: value, child: Text(context.t('tenancyStatus_$value'))),
            ],
            onChanged: _locked ? null : (value) => setState(() => _type = value ?? _type),
          ),
          const SizedBox(height: 18),
          for (final (index, finding) in _findings.indexed)
            LinkCard(
              icon: Icons.meeting_room_outlined,
              title: '${finding.room} · ${finding.item}',
              subtitle: context.t('tenancyStatus_${finding.condition}'),
              onTap: _locked ? null : () => _editFinding(index),
              trailing: IconButton(
                tooltip: context.t('tenancyRemoveFinding'),
                onPressed: _locked ? null : () => setState(() => _findings.removeAt(index)),
                icon: const Icon(Icons.delete_outline, color: AppColors.textMuted),
              ),
            ),
          SecondaryButton(
            label: context.t('tenancyAddFinding'),
            onPressed: _locked || _findings.length >= 50 ? null : _editFinding,
          ),
          const SizedBox(height: 18),
        ],
        if (needsText) ...[
          _section(_isNew && widget.area == TenancyArea.maintenance ? 'descriptionLabel' : 'tenancyOptionalNote'),
          TextField(controller: _text, enabled: !_locked, maxLength: _isNew ? 2000 : 1000, maxLines: 4),
        ],
        if (_error != null) ...[const SizedBox(height: 12), ErrorNote(_error!)],
        if (_busy) const BusyBar(),
      ],
    );
  }
}

class _FindingDialog extends StatefulWidget {
  final InspectionFinding? existing;
  const _FindingDialog({this.existing});

  @override
  State<_FindingDialog> createState() => _FindingDialogState();
}

class _FindingDialogState extends State<_FindingDialog> {
  late final _room = TextEditingController(text: widget.existing?.room);
  late final _item = TextEditingController(text: widget.existing?.item);
  late final _note = TextEditingController(text: widget.existing?.note);
  late String _condition = widget.existing?.condition ?? 'good';

  @override
  void dispose() {
    _room.dispose();
    _item.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t('tenancyFinding')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _room,
          maxLength: 80,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.t('tenancyRoom')),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _item,
          maxLength: 120,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.t('tenancyItem')),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _condition,
          decoration: InputDecoration(labelText: context.t('tenancyCondition')),
          items: [
            for (final value in ['good', 'wear', 'damage', 'not_checked'])
              DropdownMenuItem(value: value, child: Text(context.t('tenancyStatus_$value'))),
          ],
          onChanged: (value) => _condition = value ?? _condition,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _note,
          maxLength: 1000,
          decoration: InputDecoration(labelText: context.t('tenancyOptionalNote')),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
      FilledButton(
        onPressed: _room.text.trim().isEmpty || _item.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                InspectionFinding(
                  _room.text.trim(),
                  _item.text.trim(),
                  _condition,
                  _note.text.trim().isEmpty ? null : _note.text.trim(),
                ),
              ),
        child: Text(context.t('tenancyKeepFinding')),
      ),
    ],
  );
}
