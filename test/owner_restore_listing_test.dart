import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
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
  void switchAccount() => state = const ConnectedAccount(
    ConnectedProfile('second', 'Synthetic', 'lessor', true),
  );
}

class _Store extends Fake implements OwnerListingsRepository {
  _Store(this.status);
  OwnerListingStatus status;
  final actions = <String>[];

  @override
  Future<OwnedListingPage> list({
    String? cursor,
    OwnerListingStatus? status,
  }) async => OwnedListingPage([await get('one')], null);

  @override
  Future<OwnedListing> get(String id) async => OwnedListing(
    const PublicListing(
      id: 'one',
      title: 'North flat',
      city: 'Amman',
      purpose: PublicListingPurpose.rent,
      monthlyRentJod: '350.125',
    ),
    status,
    'Private lane',
  );

  @override
  Future<void> unpublish(String id) async {
    actions.add('unpublish/$id');
    status = OwnerListingStatus.draft;
  }

  @override
  Future<void> unarchive(String id) async {
    actions.add('unarchive/$id');
    status = OwnerListingStatus.draft;
  }
}

Future<_Actor> _start(WidgetTester tester, _Store store) async {
  final actor = _Actor();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        connectedAccountProvider.overrideWith(() => actor),
        ownerListingsRepositoryProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        theme: AppTheme.dark(const Locale('en')),
        localizationsDelegates: const [AppLocalizations.delegate],
        home: const ConnectedOwnerListingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('Private lane'), findsNothing);
  return actor;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('pen requires confirmation, then opens a freshly loaded draft', (
    tester,
  ) async {
    final store = _Store(OwnerListingStatus.available);
    await _start(tester, store);
    await _tap(tester, find.byTooltip('Edit listing'));
    expect(find.textContaining('until you republish'), findsOneWidget);
    expect(store.actions, isEmpty);
    await _tap(tester, find.widgetWithText(FilledButton, 'Edit listing'));
    expect(store.actions, ['unpublish/one']);
    expect(find.text('Private lane'), findsOneWidget);
    expect(find.byType(TextFormField), findsWidgets);
  });

  testWidgets('pending pen confirmation cannot mutate after account change', (
    tester,
  ) async {
    final store = _Store(OwnerListingStatus.available);
    final actor = await _start(tester, store);
    await _tap(tester, find.byTooltip('Edit listing'));
    expect(find.textContaining('until you republish'), findsOneWidget);
    actor.switchAccount();
    await tester.pumpAndSettle();
    expect(find.text('Private lane'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Edit listing'), findsNothing);
    expect(store.actions, isEmpty);
  });

  testWidgets('restoring an archive returns to draft without publishing it', (
    tester,
  ) async {
    final store = _Store(OwnerListingStatus.archived);
    await _start(tester, store);
    await _tap(tester, find.text('North flat'));
    await _tap(tester, find.text('Restore to draft'));
    expect(store.actions, isEmpty);
    await _tap(tester, find.widgetWithText(FilledButton, 'Restore to draft'));
    expect(store.actions, ['unarchive/one']);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Publish listing'), findsOneWidget);
  });
}
