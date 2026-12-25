import 'dart:convert';
import 'dart:io';

import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/data/repositories/email_codes_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_messaging.dart';
import 'package:ajerni_app/src/data/repositories/listing_moderation_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_reports_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_viewings_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listing_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_inbox.dart';
import 'package:ajerni_app/src/data/repositories/connected_listing_repository.dart';
import 'package:ajerni_app/src/data/repositories/rental_offers_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_saved_searches.dart';
import 'package:ajerni_app/src/data/repositories/tenancy_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_repository.dart';
import 'package:ajerni_app/src/data/repositories/profile_pictures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// The public side needs no owner repository.
class _NoOwnerSide extends Fake implements ListingRepository {}

ConnectedListingRepository _guest(ConnectedApi api) =>
    ConnectedListingRepository(api, _NoOwnerSide());

/// The same requests the saved-homes button makes.
extension on ConnectedAccountRepository {
  Future<void> setFavorite(String id, {required bool saved}) async {
    final response = await sendAuthenticated(saved ? 'PUT' : 'DELETE', [
      'favorites',
      id,
    ]);
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<List<String>> favorites() async {
    final data = readApiObject(await sendAuthenticated('GET', ['favorites']));
    return [
      for (final row in data['items'] as List<dynamic>)
        (row as Map<String, dynamic>)['id'] as String,
    ];
  }
}

String _fixture(String name) => Platform.environment['AJERNI_SMOKE_$name']!;
final _skip = Platform.environment['AJERNI_SMOKE_API'] == null
    ? 'Run node backend/scripts/local.mjs smoke --with-mobile to create local fixtures'
    : false;

String _localUrl(String name) {
  final value = _fixture(name);
  final url = firstPartyUri(value, allowDebugHttp: true);
  if (url.scheme != 'http' || url.host != '127.0.0.1' || !url.hasPort) {
    throw const FormatException(
      'Connected smoke fixtures require local services',
    );
  }
  return value;
}

// Forward the request to the real local service, then lose just the first
// successful reply. The client cannot tell whether the send committed.
class _LoseFirstMessageReply extends http.BaseClient {
  final _inner = http.Client();
  bool dropped = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (!dropped &&
        request.method == 'POST' &&
        request.url.path.endsWith('/messages') &&
        response.statusCode >= 200 &&
        response.statusCode < 300) {
      dropped = true;
      await response.stream.drain<void>();
      throw http.ClientException('Synthetic response loss');
    }
    return response;
  }

  @override
  void close() => _inner.close();
}

void main() {
  test('Flutter guest reads the processed listing photo', () async {
    final client = http.Client();
    addTearDown(client.close);
    final api = ConnectedApi(_localUrl('API'), client, allowDebugHttp: true);
    final propertyId = _fixture('GALLERY_LISTING');
    final url = (await _guest(api).getListingPhotoUrls(propertyId)).single;
    expect(url, contains(_fixture('GALLERY_PHOTO')));
    final photo = await client.get(Uri.parse(url));
    expect(photo.statusCode, 200);
    expect(String.fromCharCodes(photo.bodyBytes.take(4)), 'RIFF');
    expect(String.fromCharCodes(photo.bodyBytes.skip(8).take(4)), 'WEBP');
  }, skip: _skip);

  test(
    'Flutter staff sees permitted queues and independent appeal decisions',
    () async {
      final client = http.Client();
      addTearDown(client.close);
      final api = ConnectedApi(_localUrl('API'), client, allowDebugHttp: true);
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        client,
        allowDebugHttp: true,
      );
      Future<ListingModerationRepository> signIn(String prefix) async {
        final account = ConnectedAccountRepository(
          api,
          auth,
          _fixture('PUBLIC_KEY'),
        );
        addTearDown(account.signOut);
        await account.signIn(
          _fixture('${prefix}_EMAIL'),
          _fixture('${prefix}_PASSWORD'),
        );
        return ListingModerationRepository(account);
      }

      final outsider = await signIn('CONTACT');
      final original = await signIn('REVIEWER');
      final independent = await signIn('APPEAL_REVIEWER');
      final id = _fixture('APPEALED_REPORT');
      await expectLater(
        outsider.list(ModerationQueue.reports, 'submitted'),
        throwsA(
          isA<ConnectedApiException>().having(
            (value) => value.status,
            'status',
            403,
          ),
        ),
      );
      final originalAppeals = await original.list(
        ModerationQueue.appeals,
        'escalated',
      );
      expect(originalAppeals.items.map((item) => item.id), isNot(contains(id)));
      final appeals = await independent.list(
        ModerationQueue.appeals,
        'escalated',
      );
      final appeal = appeals.items.singleWhere((item) => item.id == id);
      expect(appeal.dismissalRationale, 'Synthetic human review');
      expect(appeal.rationale, 'Independent review found new evidence');
      await independent.decide(
        ModerationQueue.appeals,
        id,
        'escalated',
        appeal.rationale!,
      );
    },
    skip: _skip,
  );

  test('Flutter listing reports and appeal receipts stay private', () async {
    final client = http.Client();
    addTearDown(client.close);
    final api = ConnectedApi(_localUrl('API'), client, allowDebugHttp: true);
    final auth = ConnectedApi(_localUrl('AUTH'), client, allowDebugHttp: true);
    final reporter = ConnectedAccountRepository(
      api,
      auth,
      _fixture('PUBLIC_KEY'),
    );
    final outsider = ConnectedAccountRepository(
      api,
      auth,
      _fixture('PUBLIC_KEY'),
    );
    addTearDown(reporter.signOut);
    addTearDown(outsider.signOut);
    await reporter.signIn(
      _fixture('VIEWING_EMAIL'),
      _fixture('VIEWING_PASSWORD'),
    );
    await outsider.signIn(
      _fixture('CONTACT_EMAIL'),
      _fixture('CONTACT_PASSWORD'),
    );
    final reports = ListingReportsRepository(reporter);
    final otherReports = ListingReportsRepository(outsider);
    final existing = _fixture('APPEALED_REPORT');
    expect(
      (await reports.list()).items.map((row) => row.id),
      contains(existing),
    );
    expect(await reports.appeal(existing), ListingAppealStatus.escalated);
    expect(
      await reports.submitAppeal(
        existing,
        'Synthetic evidence needs an independent review',
      ),
      ListingAppealStatus.escalated,
    );
    expect(
      (await otherReports.list()).items.map((row) => row.id),
      isNot(contains(existing)),
    );
    expect(await otherReports.appeal(existing), isNull);
    final key = newConnectedCommandKey();
    Future<ListingReportReceipt> submit() => reports.submit(
      _fixture('LISTING'),
      ListingReportReason.inappropriateContent,
      'Synthetic Flutter report',
      commandKey: key,
    );
    final report = await submit();
    expect(report.status, ListingReportStatus.submitted);
    expect((await submit()).id, report.id);
    expect(await reports.appeal(report.id), isNull);
    await expectLater(
      reports.submitAppeal(report.id, 'Synthetic appeal for a pending report'),
      throwsA(
        isA<ConnectedApiException>().having(
          (error) => error.status,
          'status',
          409,
        ),
      ),
    );
  }, skip: _skip);

  test(
    'Flutter reads a real public listing and isolates real saved listings',
    () async {
      final publicKey = _fixture('PUBLIC_KEY');
      final apiClient = http.Client();
      final authClient = http.Client();
      addTearDown(apiClient.close);
      addTearDown(authClient.close);
      final api = ConnectedApi(
        _localUrl('API'),
        apiClient,
        allowDebugHttp: true,
      );
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        authClient,
        allowDebugHttp: true,
      );
      final propertyId = _fixture('LISTING');
      final listing = await _guest(api).getListingById(propertyId);
      expect(listing?.id, propertyId);
      expect(listing?.priceJod, 350);

      final first = ConnectedAccountRepository(api, auth, publicKey);
      final second = ConnectedAccountRepository(api, auth, publicKey);
      addTearDown(first.signOut);
      addTearDown(second.signOut);
      expect(
        await first.signIn(_fixture('FIRST_EMAIL'), _fixture('FIRST_PASSWORD')),
        isNull,
      );
      expect(
        await second.signIn(
          _fixture('SECOND_EMAIL'),
          _fixture('SECOND_PASSWORD'),
        ),
        isNull,
      );
      final firstProfile = await first.provision('Synthetic mobile tenant A');
      final secondProfile = await second.provision('Synthetic mobile tenant B');
      expect(firstProfile.id, isNot(secondProfile.id));
      expect(
        (await first.provision(firstProfile.fullName)).id,
        firstProfile.id,
      );

      await first.setFavorite(propertyId, saved: true);
      await first.setFavorite(propertyId, saved: true);
      expect(await first.favorites(), [propertyId]);
      expect(await second.favorites(), isEmpty);

      final searches = SavedSearchesRepository(first);
      final otherSearches = SavedSearchesRepository(second);
      final searchId = newConnectedCommandKey();
      Future<void> save(String name) => searches.save(
        searchId,
        name,
        city: 'Amman',
        purpose: SearchPurpose.rent,
        minPriceJod: '350.000',
        maxPriceJod: '350.000',
      );
      await save('Synthetic mobile search');
      await save('Renamed mobile search');
      final saved = (await searches.list()).items.single;
      expect(saved.name, 'Renamed mobile search');
      expect(saved.alertsEnabled, isFalse);
      expect(saved.city, 'Amman');
      expect(saved.purpose, SearchPurpose.rent);
      expect([saved.minPriceJod, saved.maxPriceJod], ['350.000', '350.000']);
      expect((await otherSearches.list()).items, isEmpty);
      await searches.setAlerts(searchId, enabled: true);
      await expectLater(
        otherSearches.setAlerts(searchId, enabled: false),
        throwsA(
          isA<ConnectedApiException>().having(
            (error) => error.status,
            'status',
            404,
          ),
        ),
      );
      expect((await searches.list()).items.single.alertsEnabled, isTrue);
      await searches.setAlerts(searchId, enabled: false);
      await otherSearches.remove(searchId);
      expect((await searches.list()).items.single.id, searchId);
      await searches.remove(searchId);
      expect((await searches.list()).items, isEmpty);

      await first.setFavorite(propertyId, saved: false);
      await first.setFavorite(propertyId, saved: false);
      expect(await first.favorites(), isEmpty);
      await first.signOut();
      await expectLater(
        first.favorites(),
        throwsA(isA<ConnectedApiException>()),
      );
    },
    skip: _skip,
  );

  test(
    'a verified lessor can create, edit, publish and archive a private listing',
    () async {
      final publicKey = _fixture('PUBLIC_KEY');
      final apiClient = http.Client();
      final authClient = http.Client();
      addTearDown(apiClient.close);
      addTearDown(authClient.close);
      final api = ConnectedApi(
        _localUrl('API'),
        apiClient,
        allowDebugHttp: true,
      );
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        authClient,
        allowDebugHttp: true,
      );
      final owner = ConnectedAccountRepository(api, auth, publicKey);
      final outsider = ConnectedAccountRepository(api, auth, publicKey);
      addTearDown(owner.signOut);
      addTearDown(outsider.signOut);
      final profile = await owner.signIn(
        _fixture('OWNER_EMAIL'),
        _fixture('OWNER_PASSWORD'),
      );
      expect(profile?.role, 'lessor');
      expect(profile?.isVerified, isTrue);
      await outsider.signIn(
        _fixture('SECOND_EMAIL'),
        _fixture('SECOND_PASSWORD'),
      );

      const draft = OwnerDraft(
        title: 'Synthetic mobile owner draft',
        city: 'Amman',
        addressLine: 'Synthetic private street address',
        priceJod: 350,
      );
      final owned = OwnerListingRepository(owner);
      final outside = OwnerListingRepository(outsider);
      final guest = _guest(api);
      await expectLater(
        outside.create(draft),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 403),
        ),
      );
      final id = await owned.create(draft);
      expect(await guest.getListingById(id), isNull);
      final saved = await owned.get(id);
      expect(saved.status, OwnerListingStatus.draft);
      expect(saved.addressLine, draft.addressLine);
      expect(saved.priceJod, 350);
      await expectLater(
        outside.get(id),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
        ),
      );
      await expectLater(
        outside.archive(id),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
        ),
      );
      expect(
        (await owned.list(
          status: OwnerListingStatus.draft,
        )).items.single.id,
        id,
      );

      const edited = OwnerDraft(
        title: 'Synthetic mobile owner revision',
        city: 'Amman',
        addressLine: 'Synthetic revised street address',
        priceJod: 820.25,
      );
      await owned.update(id, edited);
      expect((await owned.get(id)).addressLine, edited.addressLine);
      // Two overlapping, explicitly enabled searches must produce a single
      // private inbox item only after the property becomes public.
      final savedSearches = SavedSearchesRepository(outsider);
      final subscriber = PrivateInboxRepository(outsider);
      final publisher = PrivateInboxRepository(owner);
      bool matches(InboxNotice n) =>
          n.kind == 'saved_search_match' && n.resourceId == id;
      for (final max in ['820.250', '830.000']) {
        final searchId = newConnectedCommandKey();
        await savedSearches.save(
          searchId,
          'Synthetic alert $max',
          city: 'Amman',
          purpose: SearchPurpose.rent,
          maxPriceJod: max,
        );
        addTearDown(() => savedSearches.remove(searchId));
        await savedSearches.setAlerts(searchId, enabled: true);
      }
      expect((await subscriber.list()).items.where(matches), isEmpty);
      await owned.publish(id);
      final match = (await subscriber.list(
        unreadOnly: true,
      )).items.singleWhere(matches);
      expect((await publisher.list()).items.where(matches), isEmpty);
      await expectLater(
        publisher.markRead(match.id),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
        ),
      );
      final seen = await subscriber.markRead(match.id);
      expect(await subscriber.markRead(match.id), seen);
      expect((await subscriber.list()).items.where(matches), hasLength(1));
      final publicResponse = readApiObject(
        await api.send('GET', ['properties', id]),
      );
      expect(publicResponse['title'], edited.title);
      expect(publicResponse.containsKey('addressLine'), isFalse);
      expect(publicResponse.containsKey('address_line'), isFalse);
      expect((await guest.getListingById(id))?.priceJod, 820.25);

      await owned.archive(id);
      await owned.archive(id);
      expect((await owned.get(id)).status, OwnerListingStatus.archived);
      expect(await guest.getListingById(id), isNull);
    },
    skip: _skip,
  );

  test(
    'only the recipient can open and acknowledge a real viewing reminder',
    () async {
      final apiClient = http.Client();
      final authClient = http.Client();
      addTearDown(apiClient.close);
      addTearDown(authClient.close);
      final api = ConnectedApi(
        _localUrl('API'),
        apiClient,
        allowDebugHttp: true,
      );
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        authClient,
        allowDebugHttp: true,
      );
      final recipient = ConnectedAccountRepository(
        api,
        auth,
        _fixture('PUBLIC_KEY'),
      );
      final outsider = ConnectedAccountRepository(
        api,
        auth,
        _fixture('PUBLIC_KEY'),
      );
      addTearDown(recipient.signOut);
      addTearDown(outsider.signOut);
      await recipient.signIn(
        _fixture('VIEWING_EMAIL'),
        _fixture('VIEWING_PASSWORD'),
      );
      await outsider.signIn(
        _fixture('SECOND_EMAIL'),
        _fixture('SECOND_PASSWORD'),
      );
      final inbox = PrivateInboxRepository(recipient);
      final otherInbox = PrivateInboxRepository(outsider);
      final viewingId = _fixture('VIEWING_ID');
      final notice = (await inbox.list(unreadOnly: true)).items.singleWhere(
        (item) =>
            item.kind == 'viewing_reminder' && item.resourceId == viewingId,
      );
      expect(notice.readAt, isNull);
      final viewing = await ListingViewingsRepository(
        recipient,
      ).get(notice.resourceId);
      expect(viewing.status, ViewingStatus.confirmed);
      expect(viewing.durationMinutes, 30);
      expect(
        (await otherInbox.list()).items.any((item) => item.id == notice.id),
        isFalse,
      );
      final notFound = throwsA(
        isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
      );
      await expectLater(
        ListingViewingsRepository(outsider).get(viewingId),
        notFound,
      );
      await expectLater(otherInbox.markRead(notice.id), notFound);
      final readAt = await inbox.markRead(notice.id);
      expect(await inbox.markRead(notice.id), readAt);
      expect(
        (await inbox.list(
          unreadOnly: true,
        )).items.any((item) => item.id == notice.id),
        isFalse,
      );
      expect(
        (await inbox.list()).items
            .singleWhere((item) => item.id == notice.id)
            .readAt,
        readAt,
      );
    },
    skip: _skip,
  );

  test(
    'both parties can negotiate, draft and review the same exact rental terms',
    () async {
      final apiClient = http.Client();
      final authClient = http.Client();
      addTearDown(apiClient.close);
      addTearDown(authClient.close);
      final api = ConnectedApi(
        _localUrl('API'),
        apiClient,
        allowDebugHttp: true,
      );
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        authClient,
        allowDebugHttp: true,
      );
      Future<ConnectedAccountRepository> signIn(String who) async {
        final account = ConnectedAccountRepository(
          api,
          auth,
          _fixture('PUBLIC_KEY'),
        );
        addTearDown(account.signOut);
        final profile = await account.signIn(
          _fixture('${who}_EMAIL'),
          _fixture('${who}_PASSWORD'),
        );
        if (profile == null) {
          await account.provision('Synthetic mobile offer $who');
        }
        return account;
      }

      final ownerAccount = await signIn('OWNER');
      final bidderAccount = await signIn('SECOND');
      final outsiderAccount = await signIn('FIRST');
      final owner = RentalOffersRepository(ownerAccount);
      final bidder = RentalOffersRepository(bidderAccount);
      final outsider = RentalOffersRepository(outsiderAccount);
      final property = _fixture('NEGOTIATION_LISTING');
      final create = RentalOfferCommand.create(
        property,
        RentalOfferTerms(
          monthlyRent: '٣٥٠٫٢٥',
          startsOn: DateTime(2027, 1, 1),
          notes: 'Synthetic protected terms',
        ),
      );
      final id = await bidder.send(create);
      expect(await bidder.send(create), id);
      expect((await owner.list()).items.single.id, id);
      expect((await outsider.list()).items, isEmpty);
      await expectLater(
        outsider.get(id),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
        ),
      );
      expect((await owner.get(id)).current.terms.monthlyRent, '350.250');

      final counter = RentalOfferCommand.counter(
        id,
        1,
        RentalOfferTerms(
          monthlyRent: '355.500',
          startsOn: DateTime(2027, 1, 1),
          endsOn: DateTime(2027, 7, 1),
        ),
      );
      expect(await owner.send(counter), id);
      expect(await owner.send(counter), id);
      final decision = RentalOfferCommand.decide(
        id,
        2,
        RentalOfferDecision.accept,
      );
      await expectLater(
        bidder.send(
          RentalOfferCommand.decide(id, 1, RentalOfferDecision.accept),
        ),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 409),
        ),
      );
      expect(await bidder.send(decision), id);
      expect(await bidder.send(decision), id);
      final accepted = await owner.get(id);
      expect(accepted.status, RentalOfferStatus.accepted);
      expect(accepted.acceptedRevision, 2);
      expect(accepted.revisions.map((item) => item.terms.monthlyRent), [
        '350.250',
        '355.500',
      ]);
      expect(await _guest(api).getListingById(property), isNull);

      final ownerContracts = ContractReviewRepository(ownerAccount);
      final bidderContracts = ContractReviewRepository(bidderAccount);
      final outsiderContracts = ContractReviewRepository(outsiderAccount);
      final draft = await bidderContracts.openDraft(id);
      expect((await ownerContracts.openDraft(id)).id, draft.id);
      expect((await ownerContracts.list()).items.single.id, draft.id);
      expect((await outsiderContracts.list()).items, isEmpty);
      final missing = throwsA(
        isA<ConnectedApiException>().having(
          (error) => error.status,
          'status',
          404,
        ),
      );
      await expectLater(outsiderContracts.openDraft(id), missing);
      await expectLater(outsiderContracts.get(draft.id), missing);
      final version = draft.versions.single;
      expect(version.sourceRevision, 2);
      final preview = version.agreementPreview!;
      expect(preview.templateId, 'residential-rental-demo-v1');
      expect(preview.sections, hasLength(7));
      expect(preview.sections[3].ar.title, 'الفواتير وقراءات العدادات');
      expect(
        (await ownerContracts.get(draft.id))
            .versions
            .single
            .agreementPreview!
            .sections
            .map((section) => section.en.body),
        preview.sections.map((section) => section.en.body),
      );
      expect(version.monthlyRent, '355.500');
      expect(version.endsOn, DateTime(2027, 7, 1));
      await expectLater(
        outsiderContracts.reviews(draft.id, version.id),
        missing,
      );
      await expectLater(
        outsiderContracts.record(
          draft.id,
          version.id,
          ContractReviewDecision.approved,
          null,
        ),
        missing,
      );
      final initial = await ownerContracts.reviews(draft.id, version.id);
      expect(initial.state, ContractReviewState.awaitingReview);
      expect(initial.frozenSha256, isNull);
      final first = await bidderContracts.record(
        draft.id,
        version.id,
        ContractReviewDecision.approved,
        'Reviewed the agreed terms',
      );
      expect(
        (await bidderContracts.record(
          draft.id,
          version.id,
          ContractReviewDecision.approved,
          'Reviewed the agreed terms',
        )).id,
        first.id,
      );
      expect(
        (await bidderContracts.reviews(draft.id, version.id)).frozenSha256,
        isNull,
      );
      await ownerContracts.record(
        draft.id,
        version.id,
        ContractReviewDecision.approved,
        null,
      );
      expect(
        (await ownerContracts.reviews(draft.id, version.id)).state,
        ContractReviewState.bothApproved,
      );
      final frozen = (await ownerContracts.reviews(
        draft.id,
        version.id,
      )).frozenSha256;
      expect(frozen, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(
        (await bidderContracts.reviews(draft.id, version.id)).frozenSha256,
        frozen,
      );
      expect((await ownerContracts.get(draft.id)).status, ContractStatus.draft);

      final amman = DateTime.now().toUtc().add(const Duration(hours: 3));
      final revisedTerms = RentalOfferTerms(
        monthlyRent: '359.750',
        startsOn: DateTime(amman.year, amman.month, amman.day),
        endsOn: DateTime(amman.year, amman.month + 6, amman.day),
      );
      await expectLater(
        outsiderContracts.propose(
          draft.id,
          version.id,
          revisedTerms,
          newConnectedCommandKey(),
        ),
        missing,
      );
      final firstKey = newConnectedCommandKey();
      final secondKey = newConnectedCommandKey();
      Future<ContractVersion?> attempt(
        ContractReviewRepository repository,
        String key,
      ) async {
        try {
          return await repository.propose(
            draft.id,
            version.id,
            revisedTerms,
            key,
          );
        } on ConnectedApiException catch (error) {
          expect(error.status, 409);
          return null;
        }
      }

      final contenders = await Future.wait([
        attempt(ownerContracts, firstKey),
        attempt(bidderContracts, secondKey),
      ]);
      final newVersion = contenders.whereType<ContractVersion>().single;
      final ownerWon = contenders.first != null;
      expect(newVersion.number, 2);
      expect(newVersion.monthlyRent, '359.750');
      for (final participant in [ownerContracts, bidderContracts]) {
        final summary = (await participant.list()).items.singleWhere(
          (item) => item.id == draft.id,
        );
        expect(summary.monthlyRent, newVersion.monthlyRent);
        expect(summary.startsOn, newVersion.startsOn);
        expect(summary.endsOn, newVersion.endsOn);
      }
      expect(newVersion.sourceRevision, 2);
      expect(
        newVersion.agreementPreview!.sections.map((section) => section.ar.body),
        preview.sections.map((section) => section.ar.body),
      );
      expect(
        (await (ownerWon ? ownerContracts : bidderContracts).propose(
          draft.id,
          version.id,
          revisedTerms,
          ownerWon ? firstKey : secondKey,
        )).id,
        newVersion.id,
      );
      expect(
        (await ownerContracts.get(
          draft.id,
        )).versions.map((item) => item.monthlyRent),
        ['355.500', '359.750'],
      );
      expect(
        (await ownerContracts.reviews(draft.id, version.id)).state,
        ContractReviewState.bothApproved,
      );
      final nextReview = await bidderContracts.reviews(draft.id, newVersion.id);
      expect(nextReview.state, ContractReviewState.awaitingReview);
      expect(nextReview.frozenSha256, isNull);
      await Future.wait([
        ownerContracts.record(
          draft.id,
          newVersion.id,
          ContractReviewDecision.approved,
          null,
        ),
        bidderContracts.record(
          draft.id,
          newVersion.id,
          ContractReviewDecision.approved,
          null,
        ),
      ]);
      final nextFrozen = (await bidderContracts.reviews(
        draft.id,
        newVersion.id,
      )).frozenSha256;
      expect(nextFrozen, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(nextFrozen, isNot(frozen));
      expect(
        (await ownerContracts.reviews(draft.id, version.id)).frozenSha256,
        frozen,
      );

      final digest = nextFrozen!;
      final signingVersion = newVersion.id;
      final mail = ConnectedApi(
        _localUrl('MAIL'),
        apiClient,
        allowDebugHttp: true,
      );
      Future<String> signingCode(String email, String challenge) async {
        for (var i = 0; i < 12; i++) {
          final reply = await mail.send(
            'GET',
            ['view', 'latest.txt'],
            query: {
              'query': 'to:$email subject:"Ajerni agreement signing code"',
            },
          );
          if (reply.statusCode == 200 && reply.body.contains(challenge)) {
            final value = RegExp(
              r'Your signing code:\s*([0-9]{6})',
            ).firstMatch(reply.body)?.group(1);
            if (value != null) return value;
          }
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
        fail('Expected the synthetic signing code in the local inbox');
      }

      await expectLater(
        outsiderContracts.simulatedSigningStatus(draft.id, signingVersion),
        missing,
      );
      await expectLater(
        outsiderContracts.requestSimulatedCode(draft.id, signingVersion, digest),
        missing,
      );
      expect(await ownerContracts.simulatedSigningStatus(draft.id, signingVersion), (
        yours: false,
        other: false,
      ));
      final ownerChallenge = await ownerContracts.requestSimulatedCode(
        draft.id,
        signingVersion,
        digest,
      );
      final ownerCode = await signingCode(
        _fixture('OWNER_EMAIL'),
        ownerChallenge,
      );
      final invalid = throwsA(
        isA<ConnectedApiException>().having(
          (error) => error.status,
          'status',
          400,
        ),
      );
      await expectLater(
        bidderContracts.confirmSimulatedSignature(
          draft.id,
          signingVersion,
          digest,
          ownerChallenge,
          ownerCode,
        ),
        invalid,
      );
      final ownerReceipt = await ownerContracts.confirmSimulatedSignature(
        draft.id,
        signingVersion,
        digest,
        ownerChallenge,
        ownerCode,
      );
      expect(ownerReceipt, (yours: true, other: false));
      expect(
        await ownerContracts.confirmSimulatedSignature(
          draft.id,
          signingVersion,
          digest,
          ownerChallenge,
          ownerCode,
        ),
        ownerReceipt,
      );
      final bidderChallenge = await bidderContracts.requestSimulatedCode(
        draft.id,
        signingVersion,
        digest,
      );
      final signingCooldown = Stopwatch()..start();
      final bidderCode = await signingCode(
        _fixture('SECOND_EMAIL'),
        bidderChallenge,
      );
      expect(
        await bidderContracts.confirmSimulatedSignature(
          draft.id,
          signingVersion,
          digest,
          bidderChallenge,
          bidderCode,
        ),
        (yours: true, other: true),
      );
      expect(await ownerContracts.simulatedSigningStatus(draft.id, signingVersion), (
        yours: true,
        other: true,
      ));
      expect((await ownerContracts.get(draft.id)).status, ContractStatus.draft);

      await expectLater(
        outsiderContracts.issueSimulatedPdf(draft.id, signingVersion, digest),
        missing,
      );
      final issued = await Future.wait([
        ownerContracts.issueSimulatedPdf(draft.id, signingVersion, digest),
        bidderContracts.issueSimulatedPdf(draft.id, signingVersion, digest),
      ]);
      expect(issued.first, issued.last);
      final bytes = await ownerContracts.downloadSimulatedPdf(
        draft.id,
        signingVersion,
        expectedPdfSha256: issued.first.sha256,
      );
      expect(
        await bidderContracts.downloadSimulatedPdf(draft.id, signingVersion),
        bytes,
      );
      await expectLater(
        outsiderContracts.downloadSimulatedPdf(draft.id, signingVersion),
        missing,
      );
      await expectLater(
        ownerContracts.downloadSimulatedPdf(
          draft.id,
          signingVersion,
          expectedPdfSha256: '0' * 64,
        ),
        throwsFormatException,
      );

      final proof = await api.send('GET', [
        'agreement-verification',
        issued.first.id,
      ]);
      expect(proof.statusCode, 200);
      expect(proof.headers['cache-control'], 'no-store');
      expect(proof.body, contains(issued.first.sha256));
      expect(proof.body, isNot(contains(draft.tenantId)));
      expect(proof.body, isNot(contains(draft.lessorId)));
      expect(proof.body, isNot(contains('359.750')));
      await expectLater(
        outsiderContracts.activateSimulatedTenancy(draft.id, signingVersion, digest),
        missing,
      );
      await Future.wait([
        ownerContracts.activateSimulatedTenancy(draft.id, signingVersion, digest),
        ownerContracts.activateSimulatedTenancy(draft.id, signingVersion, digest),
      ]);
      for (final participant in [ownerContracts, bidderContracts]) {
        final detail = await participant.get(draft.id);
        final summary = (await participant.list()).items.singleWhere(
          (item) => item.id == draft.id,
        );
        for (final contract in [detail, summary]) {
          expect(contract.status, ContractStatus.active);
          expect(contract.monthlyRent, newVersion.monthlyRent);
          expect(contract.startsOn, newVersion.startsOn);
          expect(contract.endsOn, newVersion.endsOn);
        }
      }
      expect(
        await bidderContracts.downloadSimulatedPdf(draft.id, signingVersion),
        bytes,
      );

      // Exercise the normal renewal entry point on the lease just signed,
      // without changing the system clock.
      final current = await ownerContracts.get(draft.id);
      final end = current.endsOn!;
      final renewalTerms = RentalOfferTerms(
        monthlyRent: '٣٦١٫٢٥',
        startsOn: DateTime(end.year, end.month, end.day + 1),
        endsOn: DateTime(end.year, end.month + 6, end.day + 1),
      );
      expect((await bidderContracts.renewal(draft.id)).canPropose, isTrue);
      await expectLater(outsiderContracts.renewal(draft.id), missing);
      final renewalKey = newConnectedCommandKey();
      for (var attempt = 0; attempt < 2; attempt++) {
        await bidderContracts.proposeRenewal(
          draft.id,
          end,
          renewalTerms,
          renewalKey,
        );
      }
      final pending = await ownerContracts.renewal(draft.id);
      expect(pending.canPropose, isFalse);
      expect(pending.canRespond, isTrue);
      final submitted = await bidderContracts.renewal(draft.id);
      expect(submitted.canPropose, isFalse);
      expect(submitted.canRespond, isFalse);
      final proposal = pending.proposal!;
      expect(proposal.monthlyRent, '361.250');
      expect(proposal.startsOn, renewalTerms.startsOn);
      expect(proposal.endsOn, renewalTerms.endsOn);
      await expectLater(
        outsiderContracts.respondToRenewal(draft.id, proposal.id, true),
        missing,
      );
      await ownerContracts.respondToRenewal(draft.id, proposal.id, true);
      await ownerContracts.respondToRenewal(draft.id, proposal.id, true);
      await expectLater(
        outsiderContracts.prepareSimulatedRenewal(draft.id, proposal.id),
        missing,
      );
      final nextId = await ownerContracts.prepareSimulatedRenewal(
        draft.id,
        proposal.id,
      );
      expect(
        await bidderContracts.prepareSimulatedRenewal(draft.id, proposal.id),
        nextId,
      );
      expect(nextId, isNot(draft.id));
      await expectLater(outsiderContracts.get(nextId), missing);
      final successor = await bidderContracts.get(nextId);
      expect(successor.status, ContractStatus.draft);
      final termsVersion = successor.versions.single;
      expect(termsVersion.monthlyRent, '361.250');
      expect(
        (await ownerContracts.reviews(nextId, termsVersion.id)).state,
        ContractReviewState.awaitingReview,
      );
      for (final participant in [ownerContracts, bidderContracts]) {
        await participant.record(
          nextId,
          termsVersion.id,
          ContractReviewDecision.approved,
          null,
        );
      }
      final approved = await ownerContracts.reviews(nextId, termsVersion.id);
      expect(approved.state, ContractReviewState.bothApproved);
      expect(approved.frozenSha256, isNotNull);
      expect(approved.frozenSha256, isNot(digest));
      final renewalDigest = approved.frozenSha256!;
      // Migration 042 limits each participant to one code per minute across
      // agreements. Respect the real window before signing the successor.
      if (signingCooldown.elapsed < const Duration(seconds: 45)) {
        await expectLater(
          bidderContracts.requestSimulatedCode(
            nextId,
            termsVersion.id,
            renewalDigest,
          ),
          throwsA(
            isA<ConnectedApiException>().having(
              (error) => error.status,
              'status',
              429,
            ),
          ),
        );
      }
      final remaining = const Duration(seconds: 61) - signingCooldown.elapsed;
      if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      for (final (participant, mailbox) in [
        (ownerContracts, 'OWNER_EMAIL'),
        (bidderContracts, 'SECOND_EMAIL'),
      ]) {
        final challenge = await participant.requestSimulatedCode(
          nextId,
          termsVersion.id,
          renewalDigest,
        );
        await participant.confirmSimulatedSignature(
          nextId,
          termsVersion.id,
          renewalDigest,
          challenge,
          await signingCode(_fixture(mailbox), challenge),
        );
      }
      final renewed = await ownerContracts.issueSimulatedPdf(
        nextId,
        termsVersion.id,
        renewalDigest,
      );
      expect(
        await bidderContracts.issueSimulatedPdf(
          nextId,
          termsVersion.id,
          renewalDigest,
        ),
        renewed,
      );
      expect(renewed.id, isNot(issued.first.id));
      expect(renewed.sha256, isNot(issued.first.sha256));
      await bidderContracts.downloadSimulatedPdf(
        nextId,
        termsVersion.id,
        expectedPdfSha256: renewed.sha256,
      );
      await expectLater(
        outsiderContracts.downloadSimulatedPdf(nextId, termsVersion.id),
        missing,
      );
      // Signing a future-period lease must not take over today's tenancy.
      await expectLater(
        ownerContracts.activateSimulatedTenancy(
          nextId,
          termsVersion.id,
          renewalDigest,
        ),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 409),
        ),
      );
      expect((await ownerContracts.get(nextId)).status, ContractStatus.draft);
      final unchanged = await ownerContracts.get(draft.id);
      expect(unchanged.status, ContractStatus.active);
      expect(unchanged.endsOn, end);
      expect(unchanged.monthlyRent, current.monthlyRent);
      expect(
        await bidderContracts.downloadSimulatedPdf(draft.id, signingVersion),
        bytes,
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
    skip: _skip,
  );

  test(
    'real listing threads deliver private messages with repeat-safe sends',
    () async {
      final apiClient = _LoseFirstMessageReply();
      final authClient = http.Client();
      addTearDown(apiClient.close);
      addTearDown(authClient.close);
      final api = ConnectedApi(
        _localUrl('API'),
        apiClient,
        allowDebugHttp: true,
      );
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        authClient,
        allowDebugHttp: true,
      );
      Future<ConnectedAccountRepository> signIn(String who) async {
        final account = ConnectedAccountRepository(
          api,
          auth,
          _fixture('PUBLIC_KEY'),
        );
        addTearDown(account.signOut);
        await account.signIn(
          _fixture('${who}_EMAIL'),
          _fixture('${who}_PASSWORD'),
        );
        return account;
      }

      final tenantAccount = await signIn('VIEWING');
      // Use a separate HTTP transport for the counterparty. Failure of the
      // sender's transport must not affect the recipient's ability to read.
      final receiverClient = http.Client();
      addTearDown(receiverClient.close);
      final contactAccount = ConnectedAccountRepository(
        ConnectedApi(_localUrl('API'), receiverClient, allowDebugHttp: true),
        ConnectedApi(_localUrl('AUTH'), receiverClient, allowDebugHttp: true),
        _fixture('PUBLIC_KEY'),
      );
      addTearDown(contactAccount.signOut);
      await contactAccount.signIn(
        _fixture('CONTACT_EMAIL'),
        _fixture('CONTACT_PASSWORD'),
      );
      final outsiderAccount = await signIn('FIRST');
      final tenant = MessagingRepository(tenantAccount);
      final contact = MessagingRepository(contactAccount);
      final outsider = MessagingRepository(outsiderAccount);
      final thread = _fixture('CONVERSATION');
      final property = _fixture('LISTING');
      expect((await tenant.open(property)).id, thread);
      expect((await tenant.open(property)).id, thread);
      expect(
        (await contact.list()).items.any((item) => item.id == thread),
        isTrue,
      );
      expect(
        (await outsider.list()).items.any((item) => item.id == thread),
        isFalse,
      );

      // Each side sees the other's name, and pictures stay inside the chat.
      final picture = await ProfilePicturesRepository(contactAccount).save(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
        ),
        'image/png',
      );
      final person = (await tenant.find(thread)).contact;
      expect(person?.name, picture.fullName);
      expect(person?.picture, isNotNull);
      expect(person?.picture, picture.avatarUrl);
      final shown = await ProfilePicturesRepository(
        tenantAccount,
      ).read(picture.id);
      expect(String.fromCharCodes(shown.skip(8).take(4)), 'WEBP');
      await expectLater(
        ProfilePicturesRepository(outsiderAccount).read(picture.id),
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
        ),
      );
      expect(
        (await ProfilePicturesRepository(contactAccount).remove()).avatarUrl,
        isNull,
      );

      const text = 'Synthetic message from a tenant';
      final key = newConnectedCommandKey();
      await expectLater(
        tenant.send(thread, text, key: key),
        throwsA(isA<http.ClientException>()),
      );
      expect(apiClient.dropped, isTrue);
      final delivered = (await contact.listMessages(thread)).items.single;
      final sent = await tenant.send(thread, text, key: key);
      expect(sent.id, delivered.id);
      expect((await tenant.send(thread, text, key: key)).id, sent.id);
      expect(sent.body, text);
      final reply = await contact.send(
        thread,
        'Synthetic reply from the owner',
      );
      final messages = (await tenant.listMessages(thread)).items;
      expect(messages.map((item) => item.id), [reply.id, sent.id]);
      final otherMessages = await contact.listMessages(thread);
      expect(otherMessages.items.map((item) => item.id), [reply.id, sent.id]);
      final notices = (await PrivateInboxRepository(
        contactAccount,
      ).list()).items;
      expect(
        notices.where(
          (item) =>
              item.kind == 'message_received' && item.resourceId == thread,
        ),
        hasLength(1),
      );
      final notFound = throwsA(
        isA<ConnectedApiException>().having(
          (error) => error.status,
          'status',
          404,
        ),
      );
      await expectLater(outsider.listMessages(thread), notFound);
      await expectLater(
        outsider.send(thread, 'Synthetic denied message'),
        notFound,
      );
    },
    skip: _skip,
  );

  test(
    'real viewings preserve appointment times, actor permissions and state',
    () async {
      final apiClient = http.Client();
      final authClient = http.Client();
      addTearDown(apiClient.close);
      addTearDown(authClient.close);
      final api = ConnectedApi(
        _localUrl('API'),
        apiClient,
        allowDebugHttp: true,
      );
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        authClient,
        allowDebugHttp: true,
      );
      Future<ListingViewingsRepository> signIn(String who) async {
        final account = ConnectedAccountRepository(
          api,
          auth,
          _fixture('PUBLIC_KEY'),
        );
        addTearDown(account.signOut);
        await account.signIn(
          _fixture('${who}_EMAIL'),
          _fixture('${who}_PASSWORD'),
        );
        return ListingViewingsRepository(account);
      }

      final tenant = await signIn('VIEWING');
      final owner = await signIn('CONTACT');
      final outsider = await signIn('FIRST');
      final thread = _fixture('CONVERSATION');
      final existing = await tenant.get(_fixture('VIEWING_ID'));
      final badAppointment = ViewingSubmission(
        conversationId: thread,
        startsAt: existing.startsAt.add(const Duration(minutes: 10)),
        duration: 25,
      );
      final conflict = throwsA(
        isA<ConnectedApiException>().having((e) => e.status, 'status', 409),
      );
      final denied = throwsA(
        isA<ConnectedApiException>().having((e) => e.status, 'status', 403),
      );
      final notFound = throwsA(
        isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
      );
      await expectLater(owner.request(badAppointment), denied);
      await expectLater(outsider.list(thread), notFound);
      final overlap = await tenant.request(badAppointment);
      await expectLater(
        tenant.decide(overlap.id, ViewingAction.confirm),
        denied,
      );
      await expectLater(
        owner.decide(overlap.id, ViewingAction.confirm),
        conflict,
      );
      expect(
        (await owner.decide(overlap.id, ViewingAction.decline)).status,
        ViewingStatus.declined,
      );

      final start = existing.startsAt.add(const Duration(hours: 3));
      final submission = ViewingSubmission(
        conversationId: thread,
        startsAt: start.toLocal(),
        duration: 42,
      );
      final waiting = await tenant.request(submission);
      expect(waiting.startsAt.toUtc(), start.toUtc());
      expect(waiting.durationMinutes, 42);
      expect((await tenant.request(submission)).id, waiting.id);
      expect(
        (await owner.decide(waiting.id, ViewingAction.confirm)).status,
        ViewingStatus.confirmed,
      );
      expect(
        (await tenant.decide(waiting.id, ViewingAction.cancel)).status,
        ViewingStatus.cancelled,
      );
      expect(
        (await tenant.decide(waiting.id, ViewingAction.cancel)).status,
        ViewingStatus.cancelled,
      );
      expect(
        (await owner.list(thread)).items.any(
          (item) =>
              item.id == waiting.id && item.status == ViewingStatus.cancelled,
        ),
        isTrue,
      );
    },
    skip: _skip,
  );

  test('active tenancy workflows preserve ordered history and scope', () async {
    final apiClient = http.Client();
    final authClient = http.Client();
    addTearDown(apiClient.close);
    addTearDown(authClient.close);
    final api = ConnectedApi(_localUrl('API'), apiClient, allowDebugHttp: true);
    final auth = ConnectedApi(
      _localUrl('AUTH'),
      authClient,
      allowDebugHttp: true,
    );
    Future<TenancyRepository> signIn(String role) async {
      final session = ConnectedAccountRepository(
        api,
        auth,
        _fixture('PUBLIC_KEY'),
      );
      addTearDown(session.signOut);
      await session.signIn(
        _fixture('${role}_EMAIL'),
        _fixture('${role}_PASSWORD'),
      );
      return TenancyRepository(session);
    }

    final tenant = await signIn('VIEWING');
    final owner = await signIn('CONTACT');
    final outsider = await signIn('FIRST');
    final contract = _fixture('ACTIVE_CONTRACT');
    final notFound = throwsA(
      isA<ConnectedApiException>().having((e) => e.status, 'status', 404),
    );

    final submission = TenancyCommand(
      TenancyArea.maintenance,
      body: {
        'contractId': contract,
        'title': 'Synthetic tap',
        'description': 'Check the water flow',
        'priority': 'routine',
      },
    );
    final ticket = await tenant.send(submission);
    expect((await tenant.send(submission)).id, ticket.id);
    await expectLater(
      outsider.get(TenancyArea.maintenance, ticket.id),
      notFound,
    );
    final appointment = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
      isUtc: true,
    );
    for (final step in ['acknowledged', 'scheduled', 'completed']) {
      final command = TenancyCommand(
        TenancyArea.maintenance,
        id: ticket.id,
        action: 'status',
        body: {
          'status': step,
          if (step == 'scheduled')
            'scheduledFor': appointment.toIso8601String(),
        },
      );
      expect((await owner.send(command)).status, step);
      expect((await owner.send(command)).status, step);
    }
    final history = await tenant.get(TenancyArea.maintenance, ticket.id);
    expect(history.events.map((item) => item.label), [
      'submitted',
      'acknowledged',
      'scheduled',
      'completed',
    ]);

    final charge = await owner.send(
      TenancyCommand(
        TenancyArea.rent,
        body: {'contractId': contract, 'dueOn': '2026-03-10'},
      ),
    );
    expect(charge.rent, '350.250');
    await expectLater(outsider.get(TenancyArea.rent, charge.id), notFound);
    final simulation = TenancyCommand(
      TenancyArea.rent,
      id: charge.id,
      action: 'simulate-payment',
    );
    expect((await tenant.send(simulation)).status, 'payment_simulated');
    expect(
      (await tenant.send(simulation)).events.single.label,
      'payment_simulated',
    );
    final reconciled = await owner.send(
      TenancyCommand(TenancyArea.rent, id: charge.id, action: 'reconcile'),
    );
    expect(reconciled.status, 'reconciled');
    expect(reconciled.events, hasLength(2));
    final cliq = await tenant.get(TenancyArea.rent, _fixture('CLIQ_CHARGE'));
    expect(cliq.status, 'reconciled');
    expect(cliq.events.map((event) => event.paymentMethod), [
      'cliq_demo',
      null,
    ]);
    await expectLater(outsider.get(TenancyArea.rent, cliq.id), notFound);

    final inspection = TenancyCommand(
      TenancyArea.inspections,
      body: {
        'contractId': contract,
        'type': 'routine',
        'findings': [
          const InspectionFinding(
            'Hall',
            'Floor',
            'wear',
            'Synthetic note',
          ).toJson(),
          const InspectionFinding('Kitchen', 'Tap', 'good', null).toJson(),
        ],
      },
    );
    final report = await tenant.send(inspection);
    expect((await tenant.send(inspection)).id, report.id);
    expect(
      (await owner.get(
        TenancyArea.inspections,
        report.id,
      )).findings.map((item) => item.room),
      ['Hall', 'Kitchen'],
    );
    await expectLater(
      outsider.get(TenancyArea.inspections, report.id),
      notFound,
    );
    expect(
      (await tenant.list(
        TenancyArea.inspections,
        contract,
      )).items.any((item) => item.id == report.id),
      isTrue,
    );
  }, skip: _skip);

  test(
    'real email signup and recovery deliver codes to the local inbox only',
    () async {
      final client = http.Client();
      addTearDown(client.close);
      final api = ConnectedApi(_localUrl('API'), client, allowDebugHttp: true);
      final auth = ConnectedApi(
        _localUrl('AUTH'),
        client,
        allowDebugHttp: true,
      );
      final mail = ConnectedApi(
        _localUrl('MAIL'),
        client,
        allowDebugHttp: true,
      );
      final key = _fixture('PUBLIC_KEY');
      final email = _fixture('CODE_EMAIL');
      expect(email.endsWith('@example.test'), isTrue);

      Future<String> codeFor(String subject) async {
        for (var attempt = 0; attempt < 20; attempt++) {
          final response = await mail.send(
            'GET',
            ['view', 'latest.html'],
            query: {'query': 'to:$email subject:"$subject"'},
          );
          if (response.statusCode == 200) {
            final code = RegExp(
              r'<code>\s*([0-9]{6,10})\s*</code>',
            ).firstMatch(response.body)?.group(1);
            if (code != null) return code;
            fail('The local email did not contain a verification code');
          }
          expect(response.statusCode, 404);
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
        fail('Expected email did not arrive in the disposable inbox');
      }

      final inbound = EmailCodesRepository(auth, key);
      final account = ConnectedAccountRepository(api, auth, key);
      const old = 'InitialSynthetic!2345678';
      const replacement = 'ReplacementSynthetic!8765432';
      await inbound.register(email, old);
      await inbound.confirmRegistration(
        email,
        await codeFor('Ajerni email confirmation'),
      );
      expect(await account.signIn(email, old), isNull);
      await account.signOut();
      await inbound.sendRecovery(email);
      final recoveryCode = await codeFor('Ajerni password recovery');
      await inbound.resetPassword(email, recoveryCode, replacement);
      await expectLater(
        inbound.resetPassword(email, recoveryCode, 'SecondSynthetic!83907'),
        throwsA(
          isA<ConnectedApiException>().having(
            (e) => e.status,
            'consumed recovery code',
            anyOf(400, 403),
          ),
        ),
      );
      await expectLater(
        account.signIn(email, old),
        throwsA(isA<ConnectedApiException>()),
      );
      expect(await account.signIn(email, replacement), isNull);
      await account.signOut();
    },
    skip: _skip,
  );
}
