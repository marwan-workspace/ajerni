import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/rental_offers_repository.dart'
    show RentalOfferTerms;
import '../../data/repositories/tenancy_repository.dart';
import '../auth/connected_account_screen.dart';

String tenancyError(Object error) => switch (error) {
  ConnectedApiException(status: 403) ||
  ConnectedApiException(status: 404) => 'tenancyUnavailable',
  ConnectedApiException(status: 409) => 'tenancyConflict',
  ConnectedApiException(status: 400) || FormatException() => 'tenancyInvalid',
  _ => 'inboxLoadFailed',
};

class TenancyForm extends ConsumerStatefulWidget {
  const TenancyForm({
    super.key,
    required this.area,
    required this.contractId,
    required this.actor,
    this.item,
    this.action,
  });
  final TenancyArea area;
  final String contractId;
  final String actor;
  final TenancyItem? item;
  final String? action;

  @override
  ConsumerState<TenancyForm> createState() => _TenancyFormState();
}

class _TenancyFormState extends ConsumerState<TenancyForm> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  final _findings = <InspectionFinding>[];
  DateTime? _date;
  String _priority = 'routine';
  String _inspection = 'check_in';
  bool _busy = false;
  TenancyCommand? _pending;
  String? _error;

  bool get _schedule => widget.action == 'scheduled';
  bool get _due => widget.area == TenancyArea.rent && widget.action == null;
  bool get _locked => _busy || _pending != null;
  String get _label => widget.action == null
      ? 'tenancyCreate_${widget.area.name}'
      : 'tenancyAction_${widget.action}';

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final first = _schedule ? DateUtils.dateOnly(now) : DateTime(1, 1, 1);
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: first,
      lastDate: DateTime(9999, 12, 31),
    );
    if (!mounted || date == null) return;
    if (!_schedule) {
      setState(() => _date = date);
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date ?? now),
    );
    if (!mounted || time == null) return;
    final choice = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      final valid =
          choice.day == date.day &&
          choice.hour == time.hour &&
          choice.minute == time.minute &&
          choice.isAfter(DateTime.now());
      _date = valid ? choice : null;
      _error = valid ? null : 'tenancyInvalid';
    });
  }

  Future<void> _find([int? index]) async {
    final result = await showDialog<InspectionFinding>(
      context: context,
      builder: (_) =>
          _FindingDialog(existing: index == null ? null : _findings[index]),
    );
    if (mounted && result != null) {
      setState(() {
        if (index == null) {
          _findings.add(result);
        } else {
          _findings[index] = result;
        }
      });
    }
  }

  String? _optional() => _text.text.trim().isEmpty ? null : _text.text.trim();

  TenancyCommand _command() {
    final area = widget.area;
    final item = widget.item;
    final action = widget.action;
    if (item != null && action != null) {
      if (_schedule && (_date == null || !_date!.isAfter(DateTime.now()))) {
        throw const FormatException('Future scheduled time required');
      }
      return TenancyCommand(
        area,
        id: item.id,
        action: area == TenancyArea.maintenance ? 'status' : action,
        body: area == TenancyArea.maintenance
            ? {
                'status': action,
                'note': _optional(),
                'scheduledFor': _date?.toUtc().toIso8601String(),
              }
            : null,
      );
    }
    final fields = <String, Object?>{'contractId': widget.contractId};
    switch (area) {
      case TenancyArea.rent:
        if (_date == null) throw const FormatException('Due date required');
        fields['dueOn'] = RentalOfferTerms.calendarDate(_date!);
      case TenancyArea.maintenance:
        if (_title.text.trim().isEmpty || _optional() == null) {
          throw const FormatException(
            'Maintenance title and description required',
          );
        }
        fields.addAll({
          'title': _title.text.trim(),
          'priority': _priority,
          'description': _optional(),
        });
      case TenancyArea.inspections:
        if (_findings.isEmpty) throw const FormatException('Finding required');
        fields.addAll({
          'type': _inspection,
          'summaryNotes': _optional(),
          'findings': _findings
              .map((finding) => finding.toJson())
              .toList(growable: false),
        });
    }
    return TenancyCommand(area, body: fields);
  }

  Future<void> _submit() async {
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final command = _pending ??= _command();
      final record = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => ref.read(tenancyRepositoryProvider).send(command),
          );
      if (mounted) Navigator.of(context).pop(record);
    } catch (error) {
      if (!mounted) return;
      if (error is FormatException ||
          (error is ConnectedApiException && error.status < 500)) {
        _pending = null;
      }
      _error = _pending == null ? tenancyError(error) : 'tenancyRetry';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    final date = _date;
    return Scaffold(
      appBar: AppBar(title: Text(context.t(_label))),
      body: !signedIn
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('contractSignIn'),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (widget.area == TenancyArea.rent)
                  Text(context.t('tenancySimulation')),
                if (_schedule || _due)
                  ListTile(
                    title: Text(
                      context.t(
                        _due ? 'tenancySelectDue' : 'viewingChooseTime',
                      ),
                    ),
                    subtitle: date == null
                        ? null
                        : Text(
                            _due
                                ? MaterialLocalizations.of(
                                    context,
                                  ).formatShortDate(date)
                                : context.t('inboxViewingDeviceTime', {
                                    'time': formatConnectedLocalTime(
                                      context,
                                      date,
                                    ),
                                  }),
                          ),
                    onTap: _locked ? null : _pick,
                    trailing: const Icon(Icons.calendar_today_outlined),
                  ),
                if (widget.area == TenancyArea.maintenance &&
                    widget.action == null) ...[
                  TextField(
                    enabled: !_locked,
                    controller: _title,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: context.t('tenancyReportTitle'),
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _priority,
                    decoration: InputDecoration(
                      labelText: context.t('tenancyPriority'),
                    ),
                    items: [
                      for (final value in ['routine', 'urgent'])
                        DropdownMenuItem(
                          value: value,
                          child: Text(context.t('tenancyStatus_$value')),
                        ),
                    ],
                    onChanged: _locked
                        ? null
                        : (value) => setState(() => _priority = value!),
                  ),
                ],
                if (widget.area == TenancyArea.inspections) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _inspection,
                    decoration: InputDecoration(
                      labelText: context.t('tenancyInspectionType'),
                    ),
                    items: [
                      for (final value in ['check_in', 'routine', 'check_out'])
                        DropdownMenuItem(
                          value: value,
                          child: Text(context.t('tenancyStatus_$value')),
                        ),
                    ],
                    onChanged: _locked
                        ? null
                        : (value) => setState(() => _inspection = value!),
                  ),
                  for (var index = 0; index < _findings.length; index++)
                    ListTile(
                      title: Text(
                        '${_findings[index].room} · ${_findings[index].item}',
                      ),
                      subtitle: Text(
                        context.t(
                          'tenancyStatus_${_findings[index].condition}',
                        ),
                      ),
                      onTap: _locked ? null : () => _find(index),
                      trailing: IconButton(
                        tooltip: context.t('tenancyRemoveFinding'),
                        onPressed: _locked
                            ? null
                            : () => setState(() => _findings.removeAt(index)),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  OutlinedButton(
                    onPressed: _locked || _findings.length == 50
                        ? null
                        : () => _find(),
                    child: Text(context.t('tenancyAddFinding')),
                  ),
                ],
                if (widget.area != TenancyArea.rent)
                  TextField(
                    enabled: !_locked,
                    controller: _text,
                    maxLength: widget.action == null ? 2000 : 1000,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: context.t(
                        widget.area == TenancyArea.maintenance &&
                                widget.action == null
                            ? 'descriptionLabel'
                            : 'tenancyOptionalNote',
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(
                    context.t(_pending != null ? 'offerRetryAction' : _label),
                  ),
                ),
                if (_busy) const Center(child: CircularProgressIndicator()),
                if (_error case final String key) Text(context.t(key)),
              ],
            ),
    );
  }
}

class _FindingDialog extends StatefulWidget {
  const _FindingDialog({this.existing});
  final InspectionFinding? existing;
  @override
  State<_FindingDialog> createState() => _FindingDialogState();
}

class _FindingDialogState extends State<_FindingDialog> {
  final _form = GlobalKey<FormState>();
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
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final field in [
            (_room, 'tenancyRoom', 80),
            (_item, 'tenancyItem', 120),
          ])
            TextFormField(
              controller: field.$1,
              maxLength: field.$3,
              decoration: InputDecoration(labelText: context.t(field.$2)),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? context.t('tenancyInvalid')
                  : null,
            ),
          DropdownButtonFormField<String>(
            initialValue: _condition,
            decoration: InputDecoration(
              labelText: context.t('tenancyCondition'),
            ),
            items: [
              for (final value in ['good', 'wear', 'damage', 'not_checked'])
                DropdownMenuItem(
                  value: value,
                  child: Text(context.t('tenancyStatus_$value')),
                ),
            ],
            onChanged: (value) => setState(() => _condition = value!),
          ),
          TextField(
            controller: _note,
            maxLength: 1000,
            decoration: InputDecoration(
              labelText: context.t('tenancyOptionalNote'),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('cancel')),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState?.validate() != true) return;
          final note = _note.text.trim();
          Navigator.pop(
            context,
            InspectionFinding(
              _room.text.trim(),
              _item.text.trim(),
              _condition,
              note.isEmpty ? null : note,
            ),
          );
        },
        child: Text(context.t('tenancyKeepFinding')),
      ),
    ],
  );
}
