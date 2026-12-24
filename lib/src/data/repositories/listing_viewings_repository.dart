import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_accounts.dart';
import 'connected_api.dart';

typedef ViewingPage = ({List<PrivateViewing> items, String? nextCursor});

enum ViewingStatus { requested, confirmed, declined, cancelled }

enum ViewingAction { confirm, decline, cancel }

class PrivateViewing {
  PrivateViewing.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      ownerId = json['ownerId'] as String,
      inquirerId = json['inquirerId'] as String,
      startsAt = DateTime.parse(json['startsAt'] as String),
      durationMinutes = json['durationMinutes'] as int,
      status = ViewingStatus.values.byName(json['status'] as String);

  final String id;
  final String ownerId;
  final String inquirerId;
  final DateTime startsAt;
  final int durationMinutes;
  final ViewingStatus status;

  List<ViewingAction> availableActions(String actor, DateTime now) {
    if (!startsAt.isAfter(now) || (actor != ownerId && actor != inquirerId)) {
      return [];
    }
    return [
      if (actor == ownerId && status == ViewingStatus.requested) ...[
        ViewingAction.confirm,
        ViewingAction.decline,
      ],
      if (status == ViewingStatus.requested ||
          status == ViewingStatus.confirmed)
        ViewingAction.cancel,
    ];
  }
}

class ViewingSubmission {
  ViewingSubmission({
    required this.conversationId,
    required DateTime startsAt,
    required this.duration,
  }) : startsAt = startsAt.toUtc(),
       key = newConnectedCommandKey() {
    if (!startsAt.isAfter(DateTime.now()) || duration < 15 || duration > 120) {
      throw const FormatException('Invalid viewing time or duration');
    }
  }

  final String conversationId;
  final DateTime startsAt;
  final int duration;
  final String key;
}

class ListingViewingsRepository {
  const ListingViewingsRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<PrivateViewing> get(String id) async => PrivateViewing.fromJson(
    readApiObject(await _account.sendAuthenticated('GET', ['viewings', id])),
  );

  Future<ViewingPage> list(String conversationId, {String? cursor}) async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        ['viewings', 'conversation', conversationId],
        query: {'limit': '20', 'cursor': ?cursor},
      ),
    );
    return (
      items: [
        for (final row in data['items'] as List<dynamic>)
          PrivateViewing.fromJson(row as Map<String, dynamic>),
      ],
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<PrivateViewing> request(ViewingSubmission submission) async =>
      PrivateViewing.fromJson(
        readApiObject(
          await _account.sendAuthenticated(
            'POST',
            ['viewings'],
            commandKey: submission.key,
            body: {
              'conversationId': submission.conversationId,
              'startsAt': submission.startsAt.toIso8601String(),
              'durationMinutes': submission.duration,
            },
          ),
        ),
      );

  Future<PrivateViewing> decide(String id, ViewingAction action) async =>
      PrivateViewing.fromJson(
        readApiObject(
          await _account.sendAuthenticated('POST', [
            'viewings',
            id,
            action.name,
          ]),
        ),
      );
}

final listingViewingsRepositoryProvider = Provider<ListingViewingsRepository>(
  (ref) =>
      ListingViewingsRepository(ref.watch(connectedAccountRepositoryProvider)),
);
