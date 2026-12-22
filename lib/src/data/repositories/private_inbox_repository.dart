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

class InboxPreferences {
  const InboxPreferences({
    required this.viewingReminders,
    required this.savedSearchAlerts,
    required this.paymentDueReminders,
  });

  factory InboxPreferences.fromJson(Map<String, dynamic> json) =>
      InboxPreferences(
        viewingReminders: json['viewingReminders'] as bool,
        savedSearchAlerts: json['savedSearchAlerts'] as bool,
        paymentDueReminders: json['paymentDueReminders'] as bool,
      );

  final bool viewingReminders;
  final bool savedSearchAlerts;
  final bool paymentDueReminders;

  Map<String, bool> toJson() => {
    'viewingReminders': viewingReminders,
    'savedSearchAlerts': savedSearchAlerts,
    'paymentDueReminders': paymentDueReminders,
  };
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
        'cursor': ?cursor,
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

  Future<InboxPreferences> getPreferences() => _preferences('GET');

  Future<InboxPreferences> savePreferences(InboxPreferences input) =>
      _preferences('PUT', input);

  Future<InboxPreferences> _preferences(
    String method, [
    InboxPreferences? input,
  ]) async {
    final response = await _account.sendAuthenticated(method, [
      'notifications',
      'preferences',
    ], body: input?.toJson());
    return InboxPreferences.fromJson(readApiObject(response));
  }

  Future<void> markAllRead(String throughId) async {
    final response = await _account.sendAuthenticated(
      'POST',
      ['notifications', 'read-all'],
      body: {'throughId': throughId},
    );
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<DateTime> markRead(String id) async {
    final data = readApiObject(
      await _account.sendAuthenticated('POST', ['notifications', id, 'read']),
    );
    if (data['id'] != id) {
      throw const FormatException('Invalid notification receipt');
    }
    return DateTime.parse(data['readAt'] as String);
  }
}

final privateInboxRepositoryProvider = Provider<PrivateInboxRepository>(
  (ref) =>
      PrivateInboxRepository(ref.watch(connectedAccountRepositoryProvider)),
);
