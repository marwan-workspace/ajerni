import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

enum ListingReportReason {
  suspectedFraud('suspected_fraud'),
  misleadingInformation('misleading_information'),
  inappropriateContent('inappropriate_content'),
  other('other');

  const ListingReportReason(this.wireName);

  final String wireName;
}

enum ListingReportStatus { submitted, dismissed, escalated }

enum ListingAppealStatus {
  submitted('submitted'),
  dismissalConfirmed('dismissal_confirmed'),
  escalated('escalated');

  const ListingAppealStatus(this.wireName);

  final String wireName;
}

class ListingReportReceipt {
  ListingReportReceipt.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      propertyId = data['propertyId'] as String,
      reason = ListingReportReason.values.firstWhere(
        (reason) => reason.wireName == data['reason'],
      ),
      status = ListingReportStatus.values.byName(data['status'] as String),
      createdAt = DateTime.parse(data['createdAt'] as String);

  final String id;
  final String propertyId;
  final ListingReportReason reason;
  final ListingReportStatus status;
  final DateTime createdAt;
}

class ListingReportsRepository {
  const ListingReportsRepository(this._account);

  final ConnectedAccountRepository _account;

  Future<({List<ListingReportReceipt> items, String? nextCursor})> list({
    String? cursor,
  }) async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        ['listing-reports'],
        query: {'limit': '20', 'cursor': ?cursor},
      ),
    );
    return (
      items: (data['items'] as List<dynamic>)
          .map(
            (row) => ListingReportReceipt.fromJson(row as Map<String, dynamic>),
          )
          .toList(growable: false),
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<ListingReportReceipt> submit(
    String propertyId,
    ListingReportReason reason,
    String details, {
    required String commandKey,
  }) async => ListingReportReceipt.fromJson(
    readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['listing-reports'],
        body: {
          'propertyId': propertyId,
          'reason': reason.wireName,
          if (details.isNotEmpty) 'details': details,
        },
        commandKey: commandKey,
      ),
    ),
  );

  Future<ListingAppealStatus?> appeal(String id) async {
    final response = await _account.sendAuthenticated('GET', [
      'listing-reports',
      id,
      'appeal',
    ]);
    if (response.statusCode == 404) return null;
    return _appealStatus(readApiObject(response));
  }

  Future<ListingAppealStatus> submitAppeal(String id, String grounds) async =>
      _appealStatus(
        readApiObject(
          await _account.sendAuthenticated(
            'PUT',
            ['listing-reports', id, 'appeal'],
            body: {'grounds': grounds},
          ),
        ),
      );

  ListingAppealStatus _appealStatus(Map<String, dynamic> data) =>
      ListingAppealStatus.values.firstWhere(
        (status) => status.wireName == data['status'],
      );
}

final listingReportsRepositoryProvider = Provider<ListingReportsRepository>(
  (ref) =>
      ListingReportsRepository(ref.watch(connectedAccountRepositoryProvider)),
);
