import 'dart:io';

import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

String _fixture(String name) => Platform.environment['AJERNI_SMOKE_$name']!;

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

void main() {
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
      final listing = await PublicListingsRepository(api).find(propertyId);
      expect(listing?.id, propertyId);
      expect(listing?.monthlyRentJod, '350.000');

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
      expect((await first.favorites()).items.map((listing) => listing.id), [
        propertyId,
      ]);
      expect((await second.favorites()).items, isEmpty);

      await first.setFavorite(propertyId, saved: false);
      await first.setFavorite(propertyId, saved: false);
      expect((await first.favorites()).items, isEmpty);
      await first.signOut();
      await expectLater(
        first.favorites(),
        throwsA(isA<ConnectedApiException>()),
      );
    },
    skip: Platform.environment['AJERNI_SMOKE_API'] == null
        ? 'Run node backend/scripts/local.mjs smoke --with-mobile to create local fixtures'
        : false,
  );
}
