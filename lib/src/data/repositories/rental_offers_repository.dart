import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';
import 'owner_listings_repository.dart' show OwnerDraft;

enum RentalOfferStatus { pending, countered, accepted, rejected, cancelled }

enum RentalOfferDecision { accept, reject, withdraw }

class RentalOffer {
  RentalOffer.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      bidderId = json['bidderId'] as String,
      lessorId = json['lessorId'] as String,
      status = RentalOfferStatus.values.byName(json['status'] as String),
      revision = json['revision'] as int,
      acceptedRevision = json['acceptedRevision'] as int?,
      revisions = (json['revisions'] as List<dynamic>? ?? const [])
          .map(
            (item) =>
                RentalOfferRevision.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false);

  final String id;
  final String bidderId;
  final String lessorId;
  final RentalOfferStatus status;
  final int revision;
  final int? acceptedRevision;
  final List<RentalOfferRevision> revisions;

  RentalOfferRevision get current =>
      revisions.singleWhere((item) => item.number == revision);
  bool get isOpen =>
      status == RentalOfferStatus.pending ||
      status == RentalOfferStatus.countered;
  bool _isParticipant(String actor) => actor == bidderId || actor == lessorId;
  bool mayRespond(String actor) =>
      isOpen && _isParticipant(actor) && current.proposerId != actor;
  bool mayWithdraw(String actor) => isOpen && bidderId == actor;
}

class RentalOfferRevision {
  RentalOfferRevision.fromJson(Map<String, dynamic> json)
    : number = json['revision'] as int,
      proposerId = json['proposerId'] as String,
      terms = RentalOfferTerms(
        monthlyRent: json['monthlyRentJod'] as String,
        startsOn: DateTime.parse(json['startsOn'] as String),
        endsOn: switch (json['endsOn']) {
          final String date => DateTime.parse(date),
          _ => null,
        },
        notes: json['notes'] as String? ?? '',
      );

  final int number;
  final String proposerId;
  final RentalOfferTerms terms;
}

class RentalOfferTerms {
  const RentalOfferTerms({
    required this.monthlyRent,
    required this.startsOn,
    this.endsOn,
    this.notes = '',
  });
  final String monthlyRent;
  final DateTime startsOn;
  final DateTime? endsOn;
  final String notes;

  static final _price = RegExp(r'^(?:0|[1-9]\d{0,9})(?:\.\d{1,2}0?)?$');

  static String calendarDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() {
    final price = OwnerDraft.normalizePrice(monthlyRent);
    final start = calendarDate(startsOn);
    final end = endsOn == null ? null : calendarDate(endsOn!);
    final message = notes.trim();
    if (!_price.hasMatch(price) ||
        double.parse(price) <= 0 ||
        (end != null && end.compareTo(start) <= 0) ||
        message.runes.length > 2000) {
      throw const FormatException('Invalid rental offer terms');
    }
    return {
      'monthlyRentJod': price,
      'startsOn': start,
      'endsOn': end,
      'notes': message.isEmpty ? null : message,
    };
  }
}

String _newKey() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class RentalOfferCommand {
  RentalOfferCommand._(this._path, this._body) : _key = _newKey();

  factory RentalOfferCommand.create(
    String propertyId,
    RentalOfferTerms terms,
  ) => RentalOfferCommand._(
    ['offers'],
    {'propertyId': propertyId, ...terms.toJson()},
  );

  factory RentalOfferCommand.counter(
    String id,
    int revision,
    RentalOfferTerms terms,
  ) => RentalOfferCommand._(
    ['offers', id, 'counter'],
    {'expectedRevision': revision, ...terms.toJson()},
  );

  factory RentalOfferCommand.decide(
    String id,
    int revision,
    RentalOfferDecision decision,
  ) => RentalOfferCommand._(
    ['offers', id, decision.name],
    {'expectedRevision': revision},
  );

  final List<String> _path;
  final Map<String, Object?> _body;
  final String _key;
}

class RentalOfferPage {
  const RentalOfferPage(this.items, this.nextCursor);
  final List<RentalOffer> items;
  final String? nextCursor;
}

class RentalOffersRepository {
  const RentalOffersRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<RentalOfferPage> list({String? cursor}) async {
    final response = await _account.sendAuthenticated(
      'GET',
      ['offers'],
      query: {'limit': '20', if (cursor != null) 'cursor': cursor},
    );
    final data = readApiObject(response);
    return RentalOfferPage(
      (data['items'] as List<dynamic>)
          .map((item) => RentalOffer.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      data['nextCursor'] as String?,
    );
  }

  Future<RentalOffer> get(String id) async => RentalOffer.fromJson(
    readApiObject(await _account.sendAuthenticated('GET', ['offers', id])),
  );

  Future<String> send(RentalOfferCommand command) async {
    final response = await _account.sendAuthenticated(
      'POST',
      command._path,
      body: command._body,
      commandKey: command._key,
    );
    return readApiObject(response)['id'] as String;
  }
}

final rentalOffersRepositoryProvider = Provider<RentalOffersRepository>(
  (ref) =>
      RentalOffersRepository(ref.watch(connectedAccountRepositoryProvider)),
);
