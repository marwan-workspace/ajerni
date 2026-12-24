import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_accounts.dart';
import 'connected_api.dart';
import 'rental_offers_repository.dart' show RentalOfferTerms;

// Keep the API and translation keys stable when Dart identifiers change.
enum ContractStatus {
  draft('draft'),
  pendingSignatures('pending_signatures'),
  active('active'),
  completed('completed'),
  disputed('disputed'),
  terminated('terminated');

  const ContractStatus(this.wireName);
  final String wireName;
}

enum ContractReviewDecision {
  approved('approved'),
  changesRequested('changes_requested');

  const ContractReviewDecision(this.wireName);
  final String wireName;
}

enum ContractReviewState {
  awaitingReview('awaiting_review'),
  oneApproved('one_approved'),
  bothApproved('both_approved'),
  changesRequested('changes_requested');

  const ContractReviewState(this.wireName);
  final String wireName;
}

class RentalContract {
  RentalContract.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      propertyId = json['propertyId'] as String? ?? '',
      tenantId = json['tenantId'] as String,
      lessorId = json['lessorId'] as String,
      agreementType = json['agreementType'] as String,
      status = ContractStatus.values.firstWhere(
        (item) => item.wireName == json['status'],
      ),
      versions = ((json['versions'] as List<dynamic>?) ?? const [])
          .map((row) => ContractVersion.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      monthlyRent = json['monthlyRentJod'] as String?,
      startsOn = DateTime.parse(json['startsOn'] as String),
      endsOn = _date(json['endsOn']);

  final String id;
  final String propertyId;
  final String tenantId;
  final String lessorId;
  final String agreementType;
  final ContractStatus status;
  final List<ContractVersion> versions;
  final String? monthlyRent;
  final DateTime startsOn;
  final DateTime? endsOn;

  bool includes(String actor) => actor == tenantId || actor == lessorId;
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.parse(value) : null;

typedef AgreementPreviewText = ({String title, String body});

class AgreementPreviewSection {
  AgreementPreviewSection.fromJson(Map<String, dynamic> json)
    : en = _text(json['en'] as Map<String, dynamic>),
      ar = _text(json['ar'] as Map<String, dynamic>);

  final AgreementPreviewText en;
  final AgreementPreviewText ar;

  static AgreementPreviewText _text(Map<String, dynamic> json) =>
      (title: json['title'] as String, body: json['body'] as String);
}

class AgreementPreview {
  AgreementPreview.fromJson(Map<String, dynamic> json)
    : templateId = json['templateId'] as String,
      sections = List.unmodifiable(
        (json['sections'] as List<dynamic>).map(
          (section) =>
              AgreementPreviewSection.fromJson(section as Map<String, dynamic>),
        ),
      );

  final String templateId;
  final List<AgreementPreviewSection> sections;
}

class ContractVersion {
  ContractVersion.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      number = json['version'] as int,
      sourceRevision = json['sourceOfferRevision'] as int,
      monthlyRent = json['monthlyRentJod'] as String,
      startsOn = DateTime.parse(json['startsOn'] as String),
      endsOn = _date(json['endsOn']),
      agreementPreview = switch (json['agreementPreview']) {
        final Map<String, dynamic> preview => AgreementPreview.fromJson(
          preview,
        ),
        _ => null,
      };

  final String id;
  final int number;
  final int sourceRevision;
  final String monthlyRent;
  final DateTime startsOn;
  final DateTime? endsOn;
  final AgreementPreview? agreementPreview;
}

class LeaseRenewalProposal {
  LeaseRenewalProposal.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      proposedBy = json['proposedBy'] as String,
      status = json['status'] as String,
      startsOn = DateTime.parse(json['startsOn'] as String),
      endsOn = DateTime.parse(json['endsOn'] as String),
      monthlyRent = json['monthlyRentJod'] as String;

  final String id;
  final String proposedBy;
  final String status;
  final DateTime startsOn;
  final DateTime endsOn;
  final String monthlyRent;
}

class LeaseRenewalState {
  LeaseRenewalState.fromJson(Map<String, dynamic> json)
    : canPropose = json['canPropose'] as bool,
      canRespond = json['canRespond'] as bool,
      proposal = switch (json['proposal']) {
        final Map<String, dynamic> value => LeaseRenewalProposal.fromJson(
          value,
        ),
        _ => null,
      };

  final bool canPropose;
  final bool canRespond;
  final LeaseRenewalProposal? proposal;
}

class RecordedContractReview {
  RecordedContractReview.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      actor = json['reviewerId'] as String,
      decision = ContractReviewDecision.values.firstWhere(
        (item) => item.wireName == json['decision'],
      ),
      note = json['note'] as String?;

  final String id;
  final String actor;
  final ContractReviewDecision decision;
  final String? note;
}

class ContractReviews {
  ContractReviews.fromJson(Map<String, dynamic> json)
    : state = ContractReviewState.values.firstWhere(
        (item) => item.wireName == json['state'],
      ),
      frozenSha256 =
          (json['frozenReviewCopy'] as Map<String, dynamic>?)?['sha256']
              as String?,
      items = (json['reviews'] as List<dynamic>)
          .map(
            (row) =>
                RecordedContractReview.fromJson(row as Map<String, dynamic>),
          )
          .toList(growable: false);

  final ContractReviewState state;
  final String? frozenSha256;
  final List<RecordedContractReview> items;
}

typedef SimulatedSigningStatus = ({bool yours, bool other});

class PropertyHistoryEvent {
  PropertyHistoryEvent.fromJson(Map<String, dynamic> json)
    : kind = json['kind'] as String,
      recordedAt = DateTime.parse(json['recordedAt'] as String);

  final String kind;
  final DateTime recordedAt;
}

class ContractReviewRepository {
  const ContractReviewRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<({List<RentalContract> items, String? nextCursor})> list({
    String? cursor,
  }) async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        ['contracts'],
        query: {'limit': '20', 'cursor': ?cursor},
      ),
    );
    return (
      items: (data['items'] as List<dynamic>)
          .map((row) => RentalContract.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<RentalContract> get(String id) async => RentalContract.fromJson(
    readApiObject(await _account.sendAuthenticated('GET', ['contracts', id])),
  );

  Future<RentalContract> openDraft(String offerId) async =>
      RentalContract.fromJson(
        readApiObject(
          await _account.sendAuthenticated(
            'POST',
            ['contracts', 'from-offer'],
            body: {'offerId': offerId},
          ),
        ),
      );

  Future<ContractVersion> propose(
    String id,
    String expectedVersionId,
    RentalOfferTerms terms,
    String requestId,
  ) async {
    final input = terms.toJson()..remove('notes');
    final result = await _account.sendAuthenticated(
      'POST',
      ['contracts', id, 'versions'],
      commandKey: requestId,
      body: {...input, 'expectedVersionId': expectedVersionId},
    );
    return ContractVersion.fromJson(readApiObject(result));
  }

  Future<List<PropertyHistoryEvent>> propertyHistory(String id) async {
    final data = readApiObject(
      await _account.sendAuthenticated('GET', [
        'contracts',
        id,
        'property-history',
      ]),
    );
    return (data['items'] as List<dynamic>)
        .map(
          (item) => PropertyHistoryEvent.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<LeaseRenewalState> renewal(String id) async =>
      LeaseRenewalState.fromJson(
        readApiObject(
          await _account.sendAuthenticated('GET', ['contracts', id, 'renewal']),
        ),
      );

  Future<void> proposeRenewal(
    String id,
    DateTime expectedEnd,
    RentalOfferTerms terms,
    String requestId,
  ) async {
    if (terms.endsOn == null || !terms.startsOn.isAfter(expectedEnd)) {
      throw const FormatException('Invalid renewal dates');
    }
    final input = terms.toJson()..remove('notes');
    readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['contracts', id, 'renewal'],
        commandKey: requestId,
        body: {
          ...input,
          'expectedEnd': RentalOfferTerms.calendarDate(expectedEnd),
        },
      ),
    );
  }

  Future<void> respondToRenewal(String id, String proposal, bool agree) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['contracts', id, 'renewal', proposal],
      body: {'decision': agree ? 'agreed' : 'declined'},
    );
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<String> prepareSimulatedRenewal(String id, String proposal) async {
    final reply = readApiObject(
      await _account.sendAuthenticated('POST', [
        'contracts',
        id,
        'renewal',
        proposal,
        'renewal-draft',
      ]),
    );
    return reply['id'] as String;
  }

  Future<void> activateSimulatedTenancy(
    String id,
    String version,
    String digest,
  ) async {
    final reply = await _account.sendAuthenticated(
      'POST',
      [..._signingPath(id, version), 'activate'],
      body: {'expectedSha256': digest},
    );
    if (reply.statusCode != 204) throw ConnectedApiException(reply.statusCode);
  }

  Future<ContractReviews> reviews(String id, String version) async =>
      ContractReviews.fromJson(
        readApiObject(
          await _account.sendAuthenticated('GET', [
            'contracts',
            id,
            'versions',
            version,
            'reviews',
          ]),
        ),
      );

  List<String> _signingPath(String contract, String version) => [
    'contracts',
    contract,
    'versions',
    version,
    'signing',
  ];

  SimulatedSigningStatus _signingStatus(Map<String, dynamic> reply) => (
    yours: reply['yourSignedAt'] != null,
    other: reply['otherSignedAt'] != null,
  );

  Future<SimulatedSigningStatus> simulatedSigningStatus(
    String contract,
    String version,
  ) async => _signingStatus(
    readApiObject(
      await _account.sendAuthenticated('GET', _signingPath(contract, version)),
    ),
  );

  Future<String> requestSimulatedCode(
    String contract,
    String version,
    String digest,
  ) async {
    final reply = readApiObject(
      await _account.sendAuthenticated(
        'POST',
        [..._signingPath(contract, version), 'challenges'],
        body: {'expectedSha256': digest},
      ),
    );
    return reply['challengeId'] as String;
  }

  Future<SimulatedSigningStatus> confirmSimulatedSignature(
    String contract,
    String version,
    String digest,
    String challenge,
    String code,
  ) async => _signingStatus(
    readApiObject(
      await _account.sendAuthenticated(
        'POST',
        [..._signingPath(contract, version), 'confirm'],
        body: {
          'expectedSha256': digest,
          'challengeId': challenge,
          'code': code,
          'consent': true,
        },
      ),
    ),
  );

  Future<({String id, String sha256})> issueSimulatedPdf(
    String contract,
    String version,
    String digest,
  ) async {
    final response = readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['contracts', contract, 'versions', version, 'document'],
        body: {'expectedSha256': digest},
      ),
    );
    return (id: response['id'] as String, sha256: response['sha256'] as String);
  }

  Future<Uint8List> downloadSimulatedPdf(
    String contract,
    String version, {
    String? expectedPdfSha256,
  }) async {
    final response = await _account.sendAuthenticated('GET', [
      'contracts',
      contract,
      'versions',
      version,
      'document',
      'content',
    ]);
    if (response.statusCode != 200) {
      throw ConnectedApiException(response.statusCode);
    }
    final bytes = response.bodyBytes;
    if (response.headers['content-type']?.startsWith('application/pdf') !=
            true ||
        bytes.length < 5 ||
        bytes.length > 1048576 ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-' ||
        (expectedPdfSha256 != null &&
            sha256.convert(bytes).toString() != expectedPdfSha256)) {
      throw const FormatException('Invalid issued agreement PDF');
    }
    return bytes;
  }

  Future<RecordedContractReview> record(
    String id,
    String version,
    ContractReviewDecision decision,
    String? note,
  ) async => RecordedContractReview.fromJson(
    readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['contracts', id, 'versions', version, 'reviews'],
        body: {'decision': decision.wireName, 'note': note},
      ),
    ),
  );
}

final contractReviewRepositoryProvider = Provider<ContractReviewRepository>(
  (ref) =>
      ContractReviewRepository(ref.watch(connectedAccountRepositoryProvider)),
);
