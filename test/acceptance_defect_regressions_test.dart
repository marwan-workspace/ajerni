import 'dart:async';
import 'dart:typed_data';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/data/repositories/conversation_reports_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_reports_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/private_inbox_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/communication/connected_conversation_reports.dart';
import 'package:ajerni_app/src/features/contract/lease_renewal_panel.dart';
import 'package:ajerni_app/src/features/listing/connected_listing_reports.dart';
import 'package:ajerni_app/src/features/listing/connected_owner_listings_screen.dart';
import 'package:ajerni_app/src/features/listing/listing_area_map.dart';
import 'package:ajerni_app/src/features/listing/search_filters_screen.dart';
import 'package:ajerni_app/src/features/profile/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Valid 1x1 PNG bytes for testing photo-first draft picker cap.
final _tinyPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

class _FixedActor extends ConnectedAccountController {
  _FixedActor(this._profile);
  final ConnectedProfile _profile;

  @override
  ConnectedAccount? build() => ConnectedAccount(_profile);

  @override
  Future<T> runAuthenticated<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ConnectedApiException catch (error) {
      if (error.status == 401) state = null;
      rethrow;
    }
  }
}

class _SlowInboxRepo extends Fake implements PrivateInboxRepository {
  _SlowInboxRepo(this.saveCompleter);
  final Completer<InboxPreferences> saveCompleter;

  @override
  Future<InboxPreferences> getPreferences() async => const InboxPreferences(
    viewingReminders: true,
    savedSearchAlerts: true,
    paymentDueReminders: false,
  );

  @override
  Future<InboxPreferences> savePreferences(InboxPreferences input) =>
      saveCompleter.future;
}

class _EmptyOwnerListings extends Fake implements OwnerListingsRepository {
  @override
  Future<OwnedListingPage> list({
    String? cursor,
    OwnerListingStatus? status,
  }) async => const OwnedListingPage([], null);
}

class _SlowRenewalContracts extends Fake implements ContractReviewRepository {
  _SlowRenewalContracts(this.respondCompleter);
  final Completer<void> respondCompleter;

  @override
  Future<LeaseRenewalState> renewal(String id) async =>
      LeaseRenewalState.fromJson({
        'canPropose': false,
        'canRespond': true,
        'proposal': {
          'id': 'prop-1',
          'proposedBy': 'owner-1',
          'status': 'pending',
          'monthlyRentJod': '350.000',
          'startsOn': '2027-01-01',
          'endsOn': '2027-07-01',
        },
      });

  @override
  Future<void> respondToRenewal(
    String contractId,
    String proposalId,
    bool agree,
  ) => respondCompleter.future;
}

class _RevokedStaffConversationRepo extends Fake
    implements ConversationReportsRepository {
  int _pageCalls = 0;

  @override
  Future<bool> mayReview() async => true;

  @override
  Future<ConversationReportPage> list({
    required bool staff,
    String? status,
    String? cursor,
  }) async {
    _pageCalls++;
    if (_pageCalls == 1) {
      return (
        items: [
          ConversationReport.fromJson({
            'id': 'rep-1',
            'kind': 'message',
            'reason': 'harassment',
            'status': 'submitted',
            'details': 'Synthetic staff queue entry',
          }),
        ],
        nextCursor: 'cursor-page-2',
      );
    }
    throw const ConnectedApiException(403);
  }
}

class _ExpiredListingReportsRepo extends Fake
    implements ListingReportsRepository {
  @override
  Future<({List<ListingReportReceipt> items, String? nextCursor})> list({
    String? cursor,
  }) async {
    throw const ConnectedApiException(401);
  }
}

Widget _wrap(
  Widget child,
  List<Override> overrides, {
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      locale: locale,
      theme: AppTheme.dark(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Issue #75: connected SettingsScreen keeps enabled toggles ON while save is in flight',
    (tester) async {
      final completer = Completer<InboxPreferences>();
      final repo = _SlowInboxRepo(completer);
      await tester.pumpWidget(
        _wrap(const SettingsScreen(connected: true), [
          connectedAccountProvider.overrideWith(
            () => _FixedActor(
              const ConnectedProfile('u1', 'Test User', 'tenant', true),
            ),
          ),
          privateInboxRepositoryProvider.overrideWithValue(repo),
        ]),
      );
      await tester.pumpAndSettle();

      // Switch 0 = master, 1 = viewingReminders (true), 2 = savedSearchAlerts (true), 3 = paymentDueReminders (false).
      final switchesBefore = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switchesBefore[1].value, isTrue);
      expect(switchesBefore[2].value, isTrue);
      expect(switchesBefore[3].value, isFalse);

      // Tap paymentDueReminders to trigger an in-flight save.
      await tester.tap(find.byType(Switch).at(3));
      await tester.pump();

      final switchesSaving = tester.widgetList<Switch>(find.byType(Switch)).toList();
      // While saving, previously-ON toggles must NOT visually flip OFF.
      expect(switchesSaving[1].value, isTrue);
      expect(switchesSaving[1].onChanged, isNull);
      expect(switchesSaving[2].value, isTrue);
      expect(switchesSaving[2].onChanged, isNull);

      completer.complete(
        const InboxPreferences(
          viewingReminders: true,
          savedSearchAlerts: true,
          paymentDueReminders: true,
        ),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Issue #76: owner draft photo picker caps pending photos at backend limit of 8',
    (tester) async {
      await tester.pumpWidget(
        _wrap(const ConnectedOwnerListingsScreen(), [
          connectedAccountProvider.overrideWith(
            () => _FixedActor(
              const ConnectedProfile('owner-1', 'Owner', 'lessor', true),
            ),
          ),
          ownerListingsRepositoryProvider.overrideWithValue(
            _EmptyOwnerListings(),
          ),
          draftPhotoPickerProvider.overrideWithValue(
            () async => (bytes: _tinyPng, contentType: 'image/png'),
          ),
        ]),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('New listing draft').last);
      await tester.pumpAndSettle();

      final addButton = find.byKey(const ValueKey('owner-draft-add-photo'));
      for (var i = 0; i < 8; i++) {
        expect(addButton, findsOneWidget);
        await tester.tap(addButton);
        await tester.pumpAndSettle();
      }
      // After 8 photos, the add button must disappear (matching backend 8-photo limit).
      expect(addButton, findsNothing);
    },
  );

  testWidgets(
    'Issue #76: SearchFiltersScreen does not show ready message alongside ambiguity warning on first ambiguous query',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SearchFiltersScreen.connected(
            initialQuery: PublicListingQuery(),
          ),
          const [],
        ),
      );
      await tester.pumpAndSettle();

      final queryField = find.byType(TextField).first;
      await tester.enterText(queryField, 'Rent in Amman or Irbid');
      await tester.pump();
      await tester.tap(find.text('Suggest filters'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'The phrase mentions more than one city. Choose a city in the filters.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Review the filters, then select Search.'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Issue #78: LeaseRenewalPanel disables agree, decline, and refresh buttons while busy',
    (tester) async {
      final completer = Completer<void>();
      final contract = RentalContract.fromJson({
        'id': 'c-1',
        'tenantId': 'tenant-1',
        'lessorId': 'owner-1',
        'status': 'active',
        'agreementType': 'rent',
        'monthlyRentJod': '350.000',
        'startsOn': '2026-01-01',
        'endsOn': '2026-12-31',
      });
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: LeaseRenewalPanel(contract: contract, actor: 'tenant-1'),
          ),
          [
            connectedAccountProvider.overrideWith(
              () => _FixedActor(
                const ConnectedProfile('tenant-1', 'Tenant', 'tenant', true),
              ),
            ),
            contractReviewRepositoryProvider.overrideWithValue(
              _SlowRenewalContracts(completer),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final agreeBtn = find.widgetWithText(
        FilledButton,
        'Agree to proposed terms',
      );
      expect(agreeBtn, findsOneWidget);
      await tester.tap(agreeBtn);
      await tester.pump();

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(agreeBtn, findsNothing);

      completer.complete();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Issue #80: ConversationReportsScreen clears staff queue items and mode when pagination receives 403',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const ConversationReportsScreen(
            actor: 'staff-1',
            initialStaffMode: true,
          ),
          [
            connectedAccountProvider.overrideWith(
              () => _FixedActor(
                const ConnectedProfile('staff-1', 'Staff', 'admin', true),
              ),
            ),
            conversationReportsRepositoryProvider.overrideWithValue(
              _RevokedStaffConversationRepo(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Synthetic staff queue entry'), findsOneWidget);
      final loadMore = find.text('Load more listings');
      expect(loadMore, findsOneWidget);

      await tester.tap(loadMore);
      await tester.pumpAndSettle();

      // Revoked staff 403 must immediately clear stale staff records & staff switch.
      expect(find.text('Synthetic staff queue entry'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
    },
  );

  testWidgets(
    'Issue #80: ConnectedListingReports clears signed-in account state via runAuthenticated on 401',
    (tester) async {
      final actor = _FixedActor(
        const ConnectedProfile('u1', 'Reporter', 'tenant', true),
      );
      await tester.pumpWidget(
        _wrap(
          const Scaffold(body: ConnectedListingReportsTile()),
          [
            connectedAccountProvider.overrideWith(() => actor),
            listingReportsRepositoryProvider.overrideWithValue(
              _ExpiredListingReportsRepo(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ConnectedListingReportsTile));
      await tester.pumpAndSettle();

      expect(actor.state, isNull);
    },
  );

  testWidgets(
    'Issue #76: ListingAreaMap hides redundant Amman city label when zoomed into Amman districts to prevent Jabal Amman overlap',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: SizedBox(
              width: 360,
              height: 320,
              child: ListingAreaMap(
                listings: [
                  PublicListing(
                    id: 'p1',
                    title: 'Khalda Flat',
                    city: 'Amman',
                    purpose: PublicListingPurpose.rent,
                    monthlyRentJod: '450.000',
                    mapPin: ListingMapPoint(3200, 3584),
                  ),
                  PublicListing(
                    id: 'p2',
                    title: 'Abdoun Flat',
                    city: 'Amman',
                    purpose: PublicListingPurpose.rent,
                    monthlyRentJod: '650.000',
                    mapPin: ListingMapPoint(3194, 3588),
                  ),
                ],
              ),
            ),
          ),
          const [],
        ),
      );
      await tester.pumpAndSettle();

      // At country zoom, Amman city label is shown and district labels are hidden.
      expect(find.text('Amman'), findsOneWidget);
      expect(find.text('Jabal Amman'), findsNothing);

      // Focus Amman and zoom in until district labels appear (zoom >= 8).
      await tester.tap(find.byIcon(Icons.location_city_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      // At Amman district zoom, Jabal Amman is visible and redundant Amman label is hidden.
      expect(find.text('Jabal Amman'), findsOneWidget);
      expect(find.text('Amman'), findsNothing);
    },
  );
}
