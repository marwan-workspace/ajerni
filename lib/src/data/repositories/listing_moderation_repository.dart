import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';
import 'listing_reports_repository.dart';

enum ModerationQueue {
  reports('listing-reports', ['submitted', 'dismissed', 'escalated']),
  appeals('listing-report-appeals', [
    'submitted',
    'dismissal_confirmed',
    'escalated',
  ]);

  const ModerationQueue(this.resource, this.statuses);

  final String resource;
  final List<String> statuses;

  Iterable<String> get decisions => statuses.skip(1);
}

class ModerationItem {
  ModerationItem.fromJson(Map<String, dynamic> data, ModerationQueue queue)
    : id = data[queue == ModerationQueue.reports ? 'id' : 'reportId'] as String,
      propertyId = data['propertyId'] as String,
      reason = ListingReportReason.values.firstWhere(
        (reason) =>
            reason.wireName ==
            data[queue == ModerationQueue.reports ? 'reason' : 'reportReason'],
      ),
      status = data['status'] as String,
      details =
          data[queue == ModerationQueue.reports ? 'details' : 'reportDetails']
              as String?,
      grounds = data['grounds'] as String?,
      dismissalRationale = data['dismissalRationale'] as String?,
      rationale = data['rationale'] as String?,
      createdAt = DateTime.parse(data['createdAt'] as String);

  final String id;
  final String propertyId;
  final ListingReportReason reason;
  final String status;
  final String? details;
  final String? grounds;
  final String? dismissalRationale;
  final String? rationale;
  final DateTime createdAt;
}

class ModeratedListingReference {
  ModeratedListingReference.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      title = data['title'] as String,
      city = data['city'] as String;

  final String id;
  final String title;
  final String city;
}

class FalseListingSignal {
  final bool sharedGallery;

  FalseListingSignal.fromJson(Map<String, dynamic> data)
    : sharedGallery = data['reason'] == 'shared_gallery',
      first = ModeratedListingReference.fromJson(
        data['first'] as Map<String, dynamic>,
      ),
      second = ModeratedListingReference.fromJson(
        data['second'] as Map<String, dynamic>,
      );

  final ModeratedListingReference first;
  final ModeratedListingReference second;
}

class ListingModerationRepository {
  const ListingModerationRepository(this._account);

  final ConnectedAccountRepository _account;

  Future<bool> hasAccess() async {
    final response = await _account.sendAuthenticated('GET', [
      'moderation',
      ModerationQueue.reports.resource,
      'access',
    ]);
    return readApiObject(response)['allowed'] == true;
  }

  Future<List<FalseListingSignal>> falseListingSignals() async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        ['moderation', 'listing-reports', 'false-listing-signals'],
        query: {'include': 'gallery'},
      ),
    );
    return (data['items'] as List<dynamic>)
        .map(
          (item) => FalseListingSignal.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<({List<ModerationItem> items, String? nextCursor})> list(
    ModerationQueue queue,
    String status, {
    String? cursor,
  }) async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        ['moderation', queue.resource],
        query: {'status': status, 'limit': '20', 'cursor': ?cursor},
      ),
    );
    return (
      items: (data['items'] as List<dynamic>)
          .map(
            (row) =>
                ModerationItem.fromJson(row as Map<String, dynamic>, queue),
          )
          .toList(growable: false),
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<void> decide(
    ModerationQueue queue,
    String id,
    String decision,
    String rationale,
  ) async {
    final response = await _account.sendAuthenticated(
      'POST',
      ['moderation', queue.resource, id, 'decision'],
      body: {'decision': decision, 'rationale': rationale},
    );
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final listingModerationRepositoryProvider =
    Provider<ListingModerationRepository>(
      (ref) => ListingModerationRepository(
        ref.watch(connectedAccountRepositoryProvider),
      ),
    );
