import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

class InboxNotice {
  const InboxNotice({
    required this.id,
    required this.kind,
    required this.resourceId,
    required this.createdAt,
    required this.readAt,
  });

  factory InboxNotice.fromJson(Map<String, dynamic> json) => InboxNotice(
    id: json['id'] as String,
    kind: json['kind'] as String,
    resourceId: json['resourceId'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    readAt: switch (json['readAt']) {
      final String value => DateTime.parse(value),
      _ => null,
    },
  );

  final String id;
  final String kind;
  final String resourceId;
  final DateTime createdAt;
  final DateTime? readAt;

  InboxNotice withReadAt(DateTime value) => InboxNotice(
    id: id,
    kind: kind,
    resourceId: resourceId,
    createdAt: createdAt,
    readAt: value,
  );
}

class InboxPage {
  const InboxPage(this.items, this.nextCursor);
  final List<InboxNotice> items;
  final String? nextCursor;
}

enum ViewingStatus { requested, confirmed, declined, cancelled }

class PrivateViewing {
  const PrivateViewing(
    this.id,
    this.startsAt,
    this.durationMinutes,
    this.status,
  );

  factory PrivateViewing.fromJson(Map<String, dynamic> json) => PrivateViewing(
    json['id'] as String,
    DateTime.parse(json['startsAt'] as String),
    json['durationMinutes'] as int,
    ViewingStatus.values.byName(json['status'] as String),
  );

  final String id;
  final DateTime startsAt;
  final int durationMinutes;
  final ViewingStatus status;
}

class PrivateInboxRepository {
  const PrivateInboxRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<InboxPage> list({bool unreadOnly = false, String? cursor}) async {
    final response = await _account.sendAuthenticated(
      'GET',
      ['notifications'],
      query: {
        'limit': '20',
        if (unreadOnly) 'unread': 'true',
        if (cursor != null) 'cursor': cursor,
      },
    );
    final data = readApiObject(response);
    return InboxPage(
      (data['items'] as List<dynamic>)
          .map((row) => InboxNotice.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      data['nextCursor'] as String?,
    );
  }

  Future<DateTime> markRead(String id) async {
    final data = readApiObject(
      await _account.sendAuthenticated('POST', ['notifications', id, 'read']),
    );
    if (data['id'] != id)
      throw const FormatException('Invalid notification receipt');
    return DateTime.parse(data['readAt'] as String);
  }

  Future<PrivateViewing> viewing(String id) async => PrivateViewing.fromJson(
    readApiObject(await _account.sendAuthenticated('GET', ['viewings', id])),
  );
}

final privateInboxRepositoryProvider = Provider<PrivateInboxRepository>(
  (ref) =>
      PrivateInboxRepository(ref.watch(connectedAccountRepositoryProvider)),
);
