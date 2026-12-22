import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/private_inbox_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/rental_offers_repository.dart';
import 'package:ajerni_app/src/features/admin/connected_admin_screen.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/listing/connected_owner_listings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Actor extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('owner', 'Synthetic', 'lessor', true),
  );
}

class _Store extends Fake implements OwnerListingsRepository {
  @override
  Future<OwnedListingPage> list({
    String? cursor,
    OwnerListingStatus? status,
  }) async => const OwnedListingPage([
    OwnedListing(
      PublicListing(
        id: 'one',
        title: 'North flat',
        city: 'Amman',
        purpose: PublicListingPurpose.rent,
        monthlyRentJod: '350.125',
      ),
      OwnerListingStatus.available,
      'Private lane',
    ),
  ], 'another');
}

class _Offers extends Fake implements RentalOffersRepository {
  @override
  Future<RentalOfferPage> list({String? cursor}) async => RentalOfferPage([
    for (final row in [
      ('owner', 'pending'),
      ('owner', 'accepted'),
      ('other', 'pending'),
    ])
      RentalOffer.fromJson({
        'id': 'one',
        'bidderId': 'bidder',
        'lessorId': row.$1,
        'status': row.$2,
        'revision': 1,
      }),
  ], null);
}

class _Inbox extends Fake implements PrivateInboxRepository {
  @override
  Future<InboxPage> list({String? cursor, bool unreadOnly = false}) async {
    expect(unreadOnly, isTrue);
    return const InboxPage([], null);
  }
}

Widget _screen(Widget child) => ProviderScope(
  overrides: [
    connectedAccountProvider.overrideWith(_Actor.new),
    ownerListingsRepositoryProvider.overrideWithValue(_Store()),
    rentalOffersRepositoryProvider.overrideWithValue(_Offers()),
    privateInboxRepositoryProvider.overrideWithValue(_Inbox()),
  ],
  child: MaterialApp(
    theme: AppTheme.build(const Locale('en')),
    localizationsDelegates: const [AppLocalizations.delegate],
    home: child,
  ),
);

void main() {
  testWidgets(
    'owner dashboard uses scoped offers and paginated listings with no private address',
    (tester) async {
      await tester.pumpWidget(_screen(const ConnectedOwnerHomeScreen()));
      await tester.pumpAndSettle();
      expect(find.text('1+'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('North flat'), findsOneWidget);
      expect(find.text('Private lane'), findsNothing);
      expect(find.byTooltip('Explore'), findsOneWidget);
    },
  );
  testWidgets('lessor cannot open admin queues', (tester) async {
    await tester.pumpWidget(_screen(const ConnectedAdminScreen()));
    await tester.pumpAndSettle();
    expect(
      find.text('You no longer have access to this queue.'),
      findsOneWidget,
    );
    expect(find.byType(ListTile), findsNothing);
  });
}
