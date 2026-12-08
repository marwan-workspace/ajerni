import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

class ConversationReport {
  ConversationReport.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      kind = json['kind'] as String,
      reason = json['reason'] as String,
      status = json['status'] as String,
      details = json['details'] as String?,
      evidence = json['evidence'] as String?,
      rationale = json['rationale'] as String?,
      subjectId = json['subjectId'] as String?;
  final String id, kind, reason, status;
  final String? details, evidence, rationale, subjectId;
}

typedef ConversationReportPage = ({
  List<ConversationReport> items,
  String? nextCursor,
});

class ConversationReportsRepository {
  const ConversationReportsRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<void> submit(
    String thread,
    String? message,
    String reason,
    String details,
    String commandKey,
  ) async {
    readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['conversation-reports'],
        commandKey: commandKey,
        body: {
          'conversationId': thread,
          'kind': message == null ? 'account' : 'message',
          if (message != null) 'messageId': message,
          'reason': reason,
          'details': details,
        },
      ),
    );
  }

  Future<bool> mayReview() async =>
      readApiObject(
        await _account.sendAuthenticated('GET', [
          'conversation-reports',
          'review-access',
        ]),
      )['allowed'] ==
      true;

  Future<ConversationReportPage> list({
    required bool staff,
    String? status,
    String? cursor,
  }) async {
    final page = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        ['conversation-reports', if (staff) 'queue'],
        query: {
          if (status != null) 'status': status,
          if (cursor != null) 'cursor': cursor,
        },
      ),
    );
    return (
      items: (page['items'] as List)
          .cast<Map<String, dynamic>>()
          .map(ConversationReport.fromJson)
          .toList(),
      nextCursor: page['nextCursor'] as String?,
    );
  }

  Future<void> decide(String id, String decision, String rationale) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['conversation-reports', 'queue', id],
      body: {'decision': decision, 'rationale': rationale},
    );
    if (response.statusCode != 204)
      throw ConnectedApiException(response.statusCode);
  }
}

final conversationReportsRepositoryProvider =
    Provider<ConversationReportsRepository>(
      (ref) => ConversationReportsRepository(
        ref.watch(connectedAccountRepositoryProvider),
      ),
    );
