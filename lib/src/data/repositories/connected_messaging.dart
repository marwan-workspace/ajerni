import 'connected_accounts.dart';
import 'connected_api.dart';

/// A tenant-owner conversation about one listing (`/conversations`).
class Conversation {
  const Conversation({
    required this.id,
    required this.propertyId,
    required this.inquirerId,
    required this.ownerId,
    required this.createdAt,
    this.contact,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
    id: json['id'] as String,
    propertyId: json['propertyId'] as String,
    inquirerId: json['inquirerId'] as String,
    ownerId: json['ownerId'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    contact: switch (json['contact']) {
      {'name': final String name, 'avatarUrl': final String? picture} => (name: name, picture: picture),
      _ => null,
    },
  );

  final String id;
  final String propertyId;
  final String inquirerId;
  final String ownerId;
  final DateTime createdAt;

  /// The other person. Null when the backend is too old to say who it is.
  final ({String name, String? picture})? contact;

  String otherId(String myId) => ownerId == myId ? inquirerId : ownerId;
}

typedef ConversationPage = ({List<Conversation> items, String? nextCursor});

class ListingMessage {
  const ListingMessage({required this.id, required this.senderId, required this.body, required this.createdAt});

  factory ListingMessage.fromJson(Map<String, dynamic> json) => ListingMessage(
    id: json['id'] as String,
    senderId: json['senderId'] as String,
    body: json['body'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  final String id;
  final String senderId;
  final String body;
  final DateTime createdAt;
}

/// Messages come back newest-first from the backend; callers reverse-list
/// them so the oldest message is at the top of the thread.
typedef MessagePage = ({List<ListingMessage> items, String? nextCursor});

/// Real tenant<->owner messaging about a listing, opened from "Message
/// owner" on listing details and backing the Messages tab (handoff
/// section 16). Replaces the old mock notifications feed shown there.
class MessagingRepository {
  const MessagingRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<ConversationPage> list({String? cursor}) async {
    final data = readApiObject(
      await _account.sendAuthenticated('GET', ['conversations'], query: {'limit': '20', 'cursor': ?cursor}),
    );
    return (
      items: [for (final row in data['items'] as List<dynamic>) Conversation.fromJson(row as Map<String, dynamic>)],
      nextCursor: data['nextCursor'] as String?,
    );
  }

  /// Opens the conversation with this property's owner, or returns the
  /// existing one if the caller already started it.
  Future<Conversation> open(String propertyId) async => Conversation.fromJson(
    readApiObject(await _account.sendAuthenticated('POST', ['conversations'], body: {'propertyId': propertyId})),
  );

  Future<Conversation> find(String id) async =>
      Conversation.fromJson(readApiObject(await _account.sendAuthenticated('GET', ['conversations', id])));

  Future<MessagePage> listMessages(String conversationId, {String? cursor}) async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        ['conversations', conversationId, 'messages'],
        query: {'limit': '20', 'cursor': ?cursor},
      ),
    );
    return (
      items: [for (final row in data['items'] as List<dynamic>) ListingMessage.fromJson(row as Map<String, dynamic>)],
      nextCursor: data['nextCursor'] as String?,
    );
  }

  /// Retry with the same [key] so a lost reply never sends the message twice.
  Future<ListingMessage> send(String conversationId, String body, {String? key}) async => ListingMessage.fromJson(
    readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['conversations', conversationId, 'messages'],
        body: {'body': body},
        commandKey: key ?? newConnectedCommandKey(),
      ),
    ),
  );
}
