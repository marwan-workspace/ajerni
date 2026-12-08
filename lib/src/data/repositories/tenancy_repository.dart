import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

enum TenancyArea {
  maintenance('maintenance'),
  rent('rent-ledger'),
  inspections('inspections');

  const TenancyArea(this.endpoint);
  final String endpoint;
}

class TenancyEvent {
  TenancyEvent.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String?,
      label = (json['action'] ?? json['status']) as String,
      paymentMethod = json['paymentMethod'] as String?,
      note = json['note'] as String?,
      time = DateTime.parse(
        (json['scheduledFor'] ?? json['createdAt']) as String,
      );
  final String? id;
  final String label;
  final String? paymentMethod;
  final String? note;
  final DateTime time;
}

class InspectionFinding {
  const InspectionFinding(this.room, this.item, this.condition, this.note);
  factory InspectionFinding.fromJson(Map<String, dynamic> json) =>
      InspectionFinding(
        json['room'] as String,
        json['item'] as String,
        json['condition'] as String,
        json['note'] as String?,
      );
  final String room;
  final String item;
  final String condition;
  final String? note;
  Map<String, Object?> toJson() => {
    'room': room,
    'item': item,
    'condition': condition,
    'note': note,
  };
}

class TenancyItem {
  TenancyItem.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      contractId = json['contractId'] as String,
      status = (json['status'] ?? json['type']) as String,
      title = json['title'] as String?,
      description = (json['description'] ?? json['summaryNotes']) as String?,
      priority = json['priority'] as String?,
      submittedAt = _date(json['submittedAt']),
      due = _date(json['dueOn']),
      scheduled = _date(json['scheduledFor']),
      rent = _simulatedAmount(json),
      events = ((json['events'] as List<dynamic>?) ?? const [])
          .map((row) => TenancyEvent.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      findings = ((json['findings'] as List<dynamic>?) ?? const [])
          .map((row) => InspectionFinding.fromJson(row as Map<String, dynamic>))
          .toList(growable: false);

  final String id;
  final String contractId;
  final String status;
  final String? title;
  final String? description;
  final String? priority;
  final DateTime? submittedAt;
  final DateTime? due;
  final DateTime? scheduled;
  final String? rent;
  final List<TenancyEvent> events;
  final List<InspectionFinding> findings;

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.parse(value) : null;
  static String? _simulatedAmount(Map<String, dynamic> json) {
    final amount = json['amount'];
    if (amount == null) return null;
    if (json['mode'] != 'simulated' ||
        amount is! Map<String, dynamic> ||
        amount['currency'] != 'JOD') {
      throw const FormatException('Unexpected simulated rent response');
    }
    return amount['amount'] as String;
  }
}

enum InspectionReviewDecision { acknowledged, disagreed }

class InspectionReview {
  InspectionReview.fromJson(Map<String, dynamic> json)
    : mayRespond = json['mayRespond'] as bool,
      response = switch (json['response']) {
        final Map<String, dynamic> value => InspectionResponse.fromJson(value),
        _ => null,
      };

  final bool mayRespond;
  final InspectionResponse? response;
}

class InspectionResponse {
  InspectionResponse.fromJson(Map<String, dynamic> json)
    : decision = InspectionReviewDecision.values.byName(
        json['decision'] as String,
      ),
      note = json['note'] as String?,
      recordedAt = DateTime.parse(json['recordedAt'] as String);

  final InspectionReviewDecision decision;
  final String? note;
  final DateTime recordedAt;
}

class TenancyCommand {
  TenancyCommand(this.area, {this.id, this.action, Map<String, Object?>? body})
    : body = body == null ? null : Map.unmodifiable(body),
      key = newConnectedCommandKey();
  final TenancyArea area;
  final String? id;
  final String? action;
  final Map<String, Object?>? body;
  final String key;
}

class TenancyRepository {
  const TenancyRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<InspectionReview> inspectionReview(String id) async =>
      InspectionReview.fromJson(
        readApiObject(
          await _account.sendAuthenticated('GET', [
            'inspections',
            id,
            'review',
          ]),
        ),
      );

  Future<InspectionReview> respondToInspection(
    String id,
    InspectionReviewDecision decision,
    String note,
  ) async => InspectionReview.fromJson(
    readApiObject(
      await _account.sendAuthenticated(
        'PUT',
        ['inspections', id, 'review'],
        body: {'decision': decision.name, 'note': note},
      ),
    ),
  );

  Future<({List<TenancyItem> items, String? nextCursor})> list(
    TenancyArea area,
    String contractId, {
    String? cursor,
  }) async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        [area.endpoint],
        query: {
          'contractId': contractId,
          'limit': '20',
          if (cursor != null) 'cursor': cursor,
        },
      ),
    );
    return (
      items: (data['items'] as List<dynamic>)
          .map((row) => TenancyItem.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<TenancyItem> get(TenancyArea area, String id) async =>
      TenancyItem.fromJson(
        readApiObject(
          await _account.sendAuthenticated('GET', [area.endpoint, id]),
        ),
      );

  Future<TenancyItem> send(TenancyCommand command) async =>
      TenancyItem.fromJson(
        readApiObject(
          await _account.sendAuthenticated(
            'POST',
            [
              command.area.endpoint,
              if (command.id case final String id) id,
              if (command.action case final String action) action,
            ],
            commandKey: command.key,
            body: command.body,
          ),
        ),
      );
}

final tenancyRepositoryProvider = Provider<TenancyRepository>(
  (ref) => TenancyRepository(ref.watch(connectedAccountRepositoryProvider)),
);
