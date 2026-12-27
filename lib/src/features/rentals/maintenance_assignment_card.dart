import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/live_refresh.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/maintenance_assignment_repository.dart';
import 'tenancy_form_screen.dart' show tenancyErrorKey;

/// Who looks after getting a repair done: the landlord or the tenant.
class MaintenanceAssignmentCard extends ConsumerStatefulWidget {
  final String requestId;
  const MaintenanceAssignmentCard({super.key, required this.requestId});

  @override
  ConsumerState<MaintenanceAssignmentCard> createState() => _MaintenanceAssignmentCardState();
}

class _MaintenanceAssignmentCardState extends ConsumerState<MaintenanceAssignmentCard> {
  MaintenanceAssignment? _current;
  ({MaintenanceCoordinator coordinator, String? version, String key})? _pending;
  bool _busy = false;
  String? _error;

  MaintenanceAssignmentRepository get _repository => ref.read(maintenanceAssignmentRepositoryProvider);

  Future<void> _run(Future<MaintenanceAssignment> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final current = await ref.connected(action);
      if (mounted) {
        setState(() {
          _current = current;
          _pending = null;
        });
      }
    } catch (error) {
      if (error is ConnectedApiException && error.status < 500) _pending = null;
      if (mounted) setState(() => _error = tenancyErrorKey(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run(() => _repository.read(widget.requestId));

  Future<void> _check() async {
    final shown = _current;
    if (_busy || _pending != null || shown == null) return;
    final latest = await ref.connected(() => _repository.read(widget.requestId));
    if (mounted && !_busy && _pending == null && latest.latestId != shown.latestId) setState(() => _current = latest);
  }

  Future<void> _save() {
    final change = _pending!;
    return _run(() => _repository.assign(widget.requestId, change.key, change.version, change.coordinator));
  }

  Future<void> _choose(MaintenanceAssignment current, MaintenanceCoordinator role) async {
    final ok = await confirmAction(
      context,
      title: context.t('maintenanceAssignmentChange'),
      body: context.t('maintenanceCoordinator_${role.name}'),
      confirm: context.t('save'),
    );
    if (!ok || !mounted) return;
    _pending = (coordinator: role, version: current.latestId, key: newConnectedCommandKey());
    await _save();
  }

  @override
  Widget build(BuildContext context) => LiveRefresh(onCheck: _check, child: _card(context));

  Widget _card(BuildContext context) {
    final current = _current;
    return ExpandableCard(
      icon: Icons.handyman_outlined,
      title: context.t('maintenanceAssignmentTitle'),
      onExpansionChanged: (open) {
        if (open && _current == null) _load();
      },
      children: [
        if (_busy) const BusyBar(),
        if (_error != null) ...[
          ErrorNote(_error!),
          TextLinkButton(label: context.t('refresh'), onPressed: _busy ? null : _load),
        ],
        if (current != null) ...[
          Text(context.t('maintenanceCoordinator_${current.coordinator.name}'), style: context.type.body),
          if (current.mayAssign && _pending == null)
            for (final role in MaintenanceCoordinator.values)
              if (role != current.coordinator)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SecondaryButton(
                    label: context.t('maintenanceCoordinator_${role.name}'),
                    onPressed: _busy ? null : () => _choose(current, role),
                  ),
                ),
          if (_pending != null)
            TextLinkButton(label: context.t('retry'), onPressed: _busy ? null : _save),
          if (current.events.isNotEmpty) const SizedBox(height: 10),
          for (final (index, event) in current.events.indexed)
            KeyValueRow(
              label: context.t('maintenanceCoordinator_${event.coordinator.name}'),
              value: formatMoment(context, event.time),
              showDivider: index < current.events.length - 1,
            ),
        ],
      ],
    );
  }
}
