import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

class ListingConversation {
  const ListingConversation(
    this.id,
    this.propertyId,
    this.ownerId,
    this.inquirerId, {
    this.createdAt,
  });

  factory ListingConversation.fromJson(Map<String, dynamic> json) =>
      ListingConversation(
        json['id'] as String,
        json['propertyId'] as String,
        json['ownerId'] as String,
        json['inquirerId'] as String,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      );

  final String id;
  final String propertyId;
  final String ownerId;
  final String inquirerId;
  final DateTime? createdAt;
}

class ListingMessage {
  const ListingMessage(this.id, this.senderId, this.body, this.createdAt);

  factory ListingMessage.fromJson(Map<String, dynamic> json) => ListingMessage(
    json['id'] as String,
    json['senderId'] as String,
    json['body'] as String,
    DateTime.parse(json['createdAt'] as String),
  );

  final String id;
  final String senderId;
  final String body;
  final DateTime createdAt;
}

class MessageSubmission {
  MessageSubmission(String text)
    : body = text.trim(),
      key = newConnectedCommandKey() {
    if (body.isEmpty || body.runes.length > 4000) {
      throw const FormatException('Invalid listing message');
    }
  }

  final String body;
  final String key;
}

class ConversationPage<T> {
  const ConversationPage(this.items, this.nextCursor);

  factory ConversationPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) decode,
  ) => ConversationPage(
    (json['items'] as List<dynamic>)
        .map((item) => decode(item as Map<String, dynamic>))
        .toList(growable: false),
    json['nextCursor'] as String?,
  );

  final List<T> items;
  final String? nextCursor;
}

class ListingMessagesRepository {
  const ListingMessagesRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<ListingConversation> get(String id) async =>
      ListingConversation.fromJson(
        readApiObject(
          await _account.sendAuthenticated('GET', ['conversations', id]),
        ),
      );

  Future<ListingConversation> open(String propertyId) async =>
      ListingConversation.fromJson(
        readApiObject(
          await _account.sendAuthenticated(
            'POST',
            ['conversations'],
            body: {'propertyId': propertyId},
          ),
        ),
      );

  Future<ConversationPage<ListingConversation>> list({String? cursor}) async =>
      ConversationPage.fromJson(
        await _page(['conversations'], cursor),
        ListingConversation.fromJson,
      );

  Future<ConversationPage<ListingMessage>> messages(
    String id, {
    String? cursor,
  }) async => ConversationPage.fromJson(
    await _page(['conversations', id, 'messages'], cursor),
    ListingMessage.fromJson,
  );

  Future<Map<String, dynamic>> _page(List<String> path, String? cursor) async {
    final response = await _account.sendAuthenticated(
      'GET',
      path,
      query: {'limit': '20', 'cursor': ?cursor},
    );
    return readApiObject(response);
  }

  Future<ListingMessage> send(String id, MessageSubmission submission) async =>
      ListingMessage.fromJson(
        readApiObject(
          await _account.sendAuthenticated(
            'POST',
            ['conversations', id, 'messages'],
            commandKey: submission.key,
            body: {'body': submission.body},
          ),
        ),
      );
}

final listingMessagesRepositoryProvider = Provider<ListingMessagesRepository>(
  (ref) =>
      ListingMessagesRepository(ref.watch(connectedAccountRepositoryProvider)),
);
