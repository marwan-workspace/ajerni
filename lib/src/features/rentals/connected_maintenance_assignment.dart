import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/maintenance_assignment_repository.dart';
import '../auth/connected_account_screen.dart';
import 'tenancy_forms.dart';

class ConnectedMaintenanceAssignment extends ConsumerStatefulWidget {
  const ConnectedMaintenanceAssignment({
    super.key,
    required this.requestId,
    required this.actor,
  });

  final String requestId;
  final String actor;

  @override
  ConsumerState<ConnectedMaintenanceAssignment> createState() =>
      _AssignmentState();
}

typedef _Change = ({
  MaintenanceCoordinator coordinator,
  String? version,
  String key,
});

class _AssignmentState extends ConsumerState<ConnectedMaintenanceAssignment> {
  MaintenanceAssignment? _current;
  final _history = <({MaintenanceCoordinator coordinator, DateTime time})>[];
  int? _before;
  _Change? _pending;
  bool _busy = false;
  Object? _error;

  bool get _isActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;
  MaintenanceAssignmentRepository get _repo =>
      ref.read(maintenanceAssignmentRepositoryProvider);
  Future<T> _request<T>(Future<T> Function() action) =>
      ref.read(connectedAccountProvider.notifier).runAuthenticated(action);

  void _apply(MaintenanceAssignment data, {bool append = false}) {
    _current = data;
    _before = data.nextBefore;
    if (!append) _history.clear();
    _history.addAll(data.events);
  }

  Future<void> _read({bool append = false}) => _run(() async {
    final cursor = append ? _before : null;
    final data = await _request(
      () => _repo.read(widget.requestId, before: cursor),
    );
    if (!mounted || !_isActor) return;
    if (cursor != null && data.latestId != _current?.latestId) {
      final latest = await _request(() => _repo.read(widget.requestId));
      if (mounted && _isActor) setState(() => _apply(latest));
    } else {
      setState(() => _apply(data, append: cursor != null));
    }
  });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || !_isActor) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (!mounted || !_isActor) return;
      setState(() {
        _error = error;
        if (error is ConnectedApiException &&
            [401, 403, 404].contains(error.status)) {
          _current = null;
          _history.clear();
          _before = null;
          _pending = null;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose(
    MaintenanceAssignment current,
    MaintenanceCoordinator role,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('maintenanceAssignmentChange')),
        content: Text(_role(context, role)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('save')),
          ),
        ],
      ),
    );
    if (!mounted || !_isActor || confirmed != true) return;
    _pending = (
      coordinator: role,
      version: current.latestId,
      key: newConnectedCommandKey(),
    );
    await _save();
  }

  Future<void> _save() async {
    final change = _pending;
    if (change == null) return;
    await _run(() async {
      try {
        final data = await _request(
          () => _repo.assign(
            widget.requestId,
            change.key,
            change.version,
            change.coordinator,
          ),
        );
        if (!mounted || !_isActor) return;
        setState(() {
          _pending = null;
          _apply(data);
        });
      } on ConnectedApiException catch (error) {
        if (error.status == 409) _pending = null;
        rethrow;
      }
    });
  }

  String _role(BuildContext context, MaintenanceCoordinator coordinator) =>
      context.t('maintenanceCoordinator_${coordinator.name}');

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return const SizedBox.shrink();
    }
    final current = _current;
    return ExpansionTile(
      title: Text(context.t('maintenanceAssignmentTitle')),
      tilePadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      onExpansionChanged: (open) {
        if (open) _read();
      },
      children: [
        if (current != null) ...[
          Text(_role(context, current.coordinator)),
          if (current.mayAssign && _pending == null && _error == null)
            Wrap(
              spacing: 8,
              children: [
                for (final role in MaintenanceCoordinator.values)
                  if (role != current.coordinator)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _choose(current, role),
                      child: Text(_role(context, role)),
                    ),
              ],
            ),
          for (final event in _history)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_role(context, event.coordinator)),
              subtitle: Text(formatConnectedLocalTime(context, event.time)),
            ),
          if (_before != null)
            TextButton(
              onPressed: _busy ? null : () => _read(append: true),
              child: Text(context.t('publicLoadMore')),
            ),
        ],
        if (_pending != null)
          Wrap(
            children: [
              TextButton(
                onPressed: _busy ? null : _save,
                child: Text(context.t('retry')),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () {
                        setState(() => _pending = null);
                        _read();
                      },
                child: Text(context.t('cancel')),
              ),
            ],
          ),
        if (_error case final Object error)
          Text(context.t(tenancyError(error))),
        if (_busy) const LinearProgressIndicator(),
        TextButton(
          onPressed: _busy || _pending != null ? null : _read,
          child: Text(context.t('inspectionReviewRefresh')),
        ),
      ],
    );
  }
}
