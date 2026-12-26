import 'dart:convert';

import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/connected_inbox.dart';
import 'package:ajerni_app/src/data/repositories/connected_messaging.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/data/repositories/deposit_ledger_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_moderation_repository.dart';
import 'package:ajerni_app/src/data/repositories/maintenance_assignment_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listing_repository.dart';
import 'package:ajerni_app/src/data/repositories/rental_offers_repository.dart';
import 'package:ajerni_app/src/data/repositories/tenancy_repository.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _time = '2026-12-01T09:00:00Z';

Future<ConnectedAccountRepository> _account(
  http.Response Function(http.Request) handle,
) async {
  final client = MockClient((request) async {
    if (request.url.path == '/auth/v1/token') {
      return http.Response(
        '{"access_token":"session","refresh_token":"refresh","expires_in":3600}',
        200,
      );
    }
    expect(request.headers['authorization'], 'Bearer session');
    if (request.url.path == '/profiles/me') {
      return http.Response(
        '{"id":"viewer","full_name":"Fixture","role":"tenant","is_verified":false}',
        200,
      );
    }
    return handle(request);
  });
  addTearDown(client.close);
  final api = ConnectedApi('https://example.test', client);
  final account = ConnectedAccountRepository(api, api, 'sb_publishable_test');
  await account.signIn('fixture@example.test', 'synthetic');
  return account;
}

Matcher _status(int code) => throwsA(
  isA<ConnectedApiException>().having((e) => e.status, 'status', code),
);

void main() {
  test(
    'a lost message response can be retried with the original body and key',
    () async {
      final key = newConnectedCommandKey();
      var count = 0;
      final messages = MessagingRepository(
        await _account((req) {
          expect(req.method, 'POST');
          expect(req.url.path, '/conversations/thread/messages');
          expect(req.headers['idempotency-key'], key);
          expect(jsonDecode(req.body), {'body': 'موعد المعاينة'});
          if (++count == 1) return http.Response('', 503);
          return http.Response(
            jsonEncode({
              'id': 'msg',
              'senderId': 'viewer',
              'body': 'موعد المعاينة',
              'createdAt': _time,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      Future<ListingMessage> send() =>
          messages.send('thread', 'موعد المعاينة', key: key);
      await expectLater(send(), _status(503));
      final receipt = await send();
      expect(receipt.id, 'msg');
      expect(receipt.body, 'موعد المعاينة');
      expect(count, 2);
    },
  );

  test(
    'an ambiguous withdrawal retries the exact revision and original key',
    () async {
      final keys = <String>[];
      final offers = RentalOffersRepository(
        await _account((req) {
          expect(req.method, 'POST');
          expect(req.url.path, '/offers/a/withdraw');
          expect(jsonDecode(req.body), {'expectedRevision': 3});
          keys.add(req.headers['idempotency-key']!);
          return keys.length == 1
              ? http.Response('', 503)
              : http.Response('{"id":"a"}', 200);
        }),
      );
      final command = RentalOfferCommand.decide(
        'a',
        3,
        RentalOfferDecision.withdraw,
      );
      await expectLater(offers.send(command), _status(503));
      expect(await offers.send(command), 'a');
      expect(keys.first, isNotEmpty);
      expect(keys, [keys.first, keys.first]);
    },
  );

  test('offer and revision terms require a positive whole number of fils', () {
    Map<String, Object?> terms(String rent) =>
        RentalOfferTerms(monthlyRent: rent, startsOn: DateTime(2027)).toJson();
    expect(terms('٠٫٠٠١')['monthlyRentJod'], '0.001');
    expect(terms('350.259')['monthlyRentJod'], '350.259');
    for (final invalid in ['0.000', '1.0001', '1e3', '-1', '10000000000']) {
      expect(() => terms(invalid), throwsFormatException);
    }
  });

  test('only the counterparty can respond to the latest open revision', () {
    final offer = RentalOffer.fromJson({
      'id': 'a',
      'bidderId': 'tenant',
      'lessorId': 'owner',
      'status': 'countered',
      'revision': 2,
      'revisions': [
        for (final v in [2, 1])
          {
            'revision': v,
            'proposerId': v == 2 ? 'owner' : 'tenant',
            'monthlyRentJod': '350.251',
            'startsOn': '2027-01-01',
          },
      ],
    });
    expect(offer.current.terms.monthlyRent, '350.251');
    expect(offer.mayRespond('tenant'), isTrue);
    expect(offer.mayRespond('owner'), isFalse);
    expect(offer.mayRespond('stranger'), isFalse);
    expect(offer.mayWithdraw('stranger'), isFalse);
  });

  test('restoring an archived listing does not publish it', () async {
    final calls = <String>[];
    final listings = OwnerListingRepository(
      await _account((req) {
        calls.add('${req.method} ${req.url.path}');
        return http.Response('', 204);
      }),
    );
    await listings.unarchive('flat');
    expect(calls, ['POST /properties/mine/flat/unarchive']);
  });

  test(
    'inspection disagreement sends its note to the requested inspection only',
    () async {
      final tenancy = TenancyRepository(
        await _account((req) {
          expect(req.method, 'PUT');
          expect(req.url.path, '/inspections/i/review');
          expect(jsonDecode(req.body), {
            'decision': 'disagreed',
            'note': 'Meter reading',
          });
          return http.Response(
            jsonEncode({
              'mayRespond': false,
              'response': {
                'decision': 'disagreed',
                'note': 'Meter reading',
                'recordedAt': _time,
              },
            }),
            200,
          );
        }),
      );
      final review = await tenancy.respondToInspection(
        'i',
        InspectionReviewDecision.disagreed,
        'Meter reading',
      );
      expect(review.mayRespond, isFalse);
      expect(review.response?.decision, InspectionReviewDecision.disagreed);
      expect(review.response?.note, 'Meter reading');
    },
  );

  test(
    'maintenance assignment pins the previous event and rejects mismatched requests',
    () async {
      final key = newConnectedCommandKey();
      var returnedId = 'request';
      final repo = MaintenanceAssignmentRepository(
        await _account((req) {
          expect(req.method, 'PUT');
          expect(req.url.path, '/maintenance/request/assignment');
          expect(req.headers['idempotency-key'], key);
          expect(jsonDecode(req.body), {
            'expectedEventId': 'first',
            'coordinator': 'tenant',
          });
          return http.Response(
            jsonEncode({
              'maintenanceId': returnedId,
              'mayAssign': true,
              'coordinator': 'tenant',
              'events': [],
            }),
            200,
          );
        }),
      );
      Future<MaintenanceAssignment> assign() =>
          repo.assign('request', key, 'first', MaintenanceCoordinator.tenant);
      expect((await assign()).coordinator, MaintenanceCoordinator.tenant);
      returnedId = 'different';
      await expectLater(assign(), throwsFormatException);
    },
  );

  test(
    'settlement preserves exact fils and rejects another tenancy, currency or ledger mode',
    () async {
      final command = DepositCommand(
        DepositAction.proposeSettlement,
        'hold',
        '5.001',
        'Meter',
      );
      final ledger = {
        'contractId': 'lease',
        'mode': 'simulated',
        'currency': 'JOD',
        'state': 'settlement_proposed',
        'amountJod': '5.001',
        'returnJod': '344.999',
        'actions': [],
        'events': [],
      };
      final repo = DepositLedgerRepository(
        await _account((req) {
          expect(req.url.path, '/deposit-ledger/lease/events');
          expect(req.headers['idempotency-key'], command.key);
          expect(jsonDecode(req.body), {
            'action': 'propose_settlement',
            'expectedEventId': 'hold',
            'amountJod': '5.001',
            'note': 'Meter',
          });
          return http.Response(jsonEncode(ledger), 200);
        }),
      );
      final result = await repo.record('lease', command);
      expect(result.returned, '344.999');
      expect(result.amount, '5.001');
      for (final wrong in [
        {'contractId': 'other'},
        {'currency': 'USD'},
        {'mode': 'live'},
      ]) {
        expect(
          () => DepositLedger.fromJson('lease', {...ledger, ...wrong}),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'private inbox saves settings and checks the acknowledgement id',
    () async {
      const settings = InboxPreferences(
        viewingReminders: true,
        savedSearchAlerts: false,
        paymentDueReminders: true,
      );
      final repo = PrivateInboxRepository(
        await _account((req) {
          if (req.url.path == '/notifications/preferences') {
            expect(req.method, 'PUT');
            expect(jsonDecode(req.body), settings.toJson());
            return http.Response(req.body, 200);
          }
          expect(req.method, 'POST');
          return http.Response(
            jsonEncode({'id': 'notice', 'readAt': _time}),
            200,
          );
        }),
      );
      expect(
        (await repo.savePreferences(settings)).toJson(),
        settings.toJson(),
      );
      expect(await repo.markRead('notice'), DateTime.parse(_time));
      await expectLater(repo.markRead('another'), throwsFormatException);
    },
  );

  test(
    'photo signals keep their distinct staff reasons and propagate revoked access',
    () async {
      var allowed = true;
      final repo = ListingModerationRepository(
        await _account((req) {
          expect(
            req.url.path,
            '/moderation/listing-reports/false-listing-signals',
          );
          expect(req.url.queryParameters, {'include': 'gallery'});
          if (!allowed) return http.Response('', 403);
          return http.Response(
            jsonEncode({
              'items': [
                for (final reason in [
                  'shared_gallery',
                  'similar_photos',
                  'same_photo_different_city',
                ])
                  {
                    'reason': reason,
                    'first': {'id': 'a', 'title': 'Flat', 'city': 'Amman'},
                    'second': {'id': 'b', 'title': 'Home', 'city': 'Irbid'},
                  },
              ],
            }),
            200,
          );
        }),
      );
      final signals = await repo.falseListingSignals();
      expect(signals.map((s) => (s.sharedGallery, s.similarPhotos)), [
        (true, false),
        (false, true),
        (false, false),
      ]);
      allowed = false;
      await expectLater(repo.falseListingSignals(), _status(403));
    },
  );

  test('appeal decisions retain their rationale across a retry', () async {
    var tries = 0;
    final repo = ListingModerationRepository(
      await _account((req) {
        expect(
          req.url.path,
          '/moderation/listing-report-appeals/report/decision',
        );
        expect(jsonDecode(req.body), {
          'decision': 'dismissal_confirmed',
          'rationale': 'Reviewed',
        });
        return http.Response('', ++tries == 1 ? 503 : 204);
      }),
    );
    Future<void> decide() => repo.decide(
      ModerationQueue.appeals,
      'report',
      'dismissal_confirmed',
      'Reviewed',
    );
    await expectLater(decide(), _status(503));
    await decide();
    expect(tries, 2);
  });

  test('activation is bound to the signed version and exact digest', () async {
    final digest = 'ab' * 32;
    final repo = ContractReviewRepository(
      await _account((req) {
        expect(req.method, 'POST');
        expect(req.url.path, '/contracts/lease/versions/v2/signing/activate');
        expect(jsonDecode(req.body), {'expectedSha256': digest});
        return http.Response('', 204);
      }),
    );
    await repo.activateSimulatedTenancy('lease', 'v2', digest);
  });

  test(
    'an issued PDF must have the expected type, signature and digest',
    () async {
      final bytes = utf8.encode('%PDF-1.7 synthetic');
      final digest = sha256.convert(bytes).toString();
      var body = bytes;
      var type = 'application/pdf';
      final repo = ContractReviewRepository(
        await _account((req) {
          expect(req.url.path, '/contracts/lease/versions/v2/document/content');
          return http.Response.bytes(
            body,
            200,
            headers: {'content-type': type},
          );
        }),
      );
      Future<List<int>> download() =>
          repo.downloadSimulatedPdf('lease', 'v2', expectedPdfSha256: digest);
      expect(await download(), bytes);
      type = 'text/html';
      await expectLater(download(), throwsFormatException);
      type = 'application/pdf';
      body = utf8.encode('%PDF-1.7 changed');
      await expectLater(download(), throwsFormatException);
      body = utf8.encode('invalid file');
      await expectLater(
        repo.downloadSimulatedPdf('lease', 'v2'),
        throwsFormatException,
      );
    },
  );
}
