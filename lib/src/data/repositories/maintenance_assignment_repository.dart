import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

enum MaintenanceCoordinator { lessor, tenant, unassigned }

MaintenanceCoordinator _coordinator(Object? value) => value == null
    ? MaintenanceCoordinator.unassigned
    : MaintenanceCoordinator.values.byName(value as String);

class MaintenanceAssignment {
  MaintenanceAssignment.fromJson(String id, Map<String, dynamic> json)
    : mayAssign = json['mayAssign'] as bool,
      latestId = json['latestEventId'] as String?,
      coordinator = _coordinator(json['coordinator']),
      nextBefore = json['nextBefore'] as int?,
      events = (json['events'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (event) => (
              coordinator: _coordinator(event['coordinator']),
              time: DateTime.parse(event['createdAt'] as String),
            ),
          )
          .toList(growable: false) {
    if (json['maintenanceId'] != id.toLowerCase()) {
      throw const FormatException('Unexpected maintenance request');
    }
  }

  final bool mayAssign;
  final String? latestId;
  final MaintenanceCoordinator coordinator;
  final int? nextBefore;
  final List<({MaintenanceCoordinator coordinator, DateTime time})> events;
}

class MaintenanceAssignmentRepository {
  const MaintenanceAssignmentRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<MaintenanceAssignment> read(String id, {int? before}) async =>
      MaintenanceAssignment.fromJson(
        id,
        readApiObject(
          await _account.sendAuthenticated('GET', [
            'maintenance',
            id,
            'assignment',
          ], query: before == null ? null : {'before': before.toString()}),
        ),
      );

  Future<MaintenanceAssignment> assign(
    String id,
    String key,
    String? expectedId,
    MaintenanceCoordinator coordinator,
  ) async => MaintenanceAssignment.fromJson(
    id,
    readApiObject(
      await _account.sendAuthenticated(
        'PUT',
        ['maintenance', id, 'assignment'],
        commandKey: key,
        body: {'expectedEventId': expectedId, 'coordinator': coordinator.name},
      ),
    ),
  );
}

final maintenanceAssignmentRepositoryProvider =
    Provider<MaintenanceAssignmentRepository>(
      (ref) => MaintenanceAssignmentRepository(
        ref.watch(connectedAccountRepositoryProvider),
      ),
    );
