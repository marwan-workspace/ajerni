import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/l10n/locale_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_discovery_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/listing/connected_owner_listings_screen.dart';
import 'package:ajerni_app/src/features/listing/listing_detail_summary.dart';
import 'package:ajerni_app/src/features/listing/owner_listing_discovery_screen.dart';
import 'package:ajerni_app/src/features/listing/public_listing_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _OwnerActor extends ConnectedAccountController {
  _OwnerActor(this.actorId);
  final String actorId;

  @override
  ConnectedAccount build() => ConnectedAccount(
    ConnectedProfile(actorId, 'Spec Owner', 'lessor', true),
  );

  @override
  Future<T> runAuthenticated<T>(Future<T> Function() action) => action();
}

class _FakeDiscoveryRepo extends Fake implements ListingDiscoveryRepository {
  OwnedListingDiscovery discovery = const OwnedListingDiscovery(
    neighborhood: 'Khalda',
    amenities: {'parking'},
  );
  OwnedListingSpecs specs = const OwnedListingSpecs();
  int specSaveCalls = 0;

  @override
  Future<OwnedListingDiscovery> read(String id) async => discovery;

  @override
  Future<void> save(String id, OwnedListingDiscovery value) async {
    discovery = value;
  }

  @override
  Future<OwnedListingSpecs> readSpecs(String id) async => specs;

  @override
  Future<void> saveSpecs(String id, OwnedListingSpecs value) async {
    specSaveCalls++;
    specs = value;
  }
}

class _FakeOwnerRepo extends Fake implements OwnerListingsRepository {
  _FakeOwnerRepo({List<OwnedListing>? existing})
    : _existing = existing ?? const [];

  final List<OwnedListing> _existing;
  final savedDrafts = <Map<String, Object?>>[];

  @override
  Future<OwnedListingPage> list({
    String? cursor,
    OwnerListingStatus? status,
  }) async => OwnedListingPage(_existing, null);

  @override
  Future<String> save(OwnerDraft draft, {String? id}) async {
    savedDrafts.add(draft.toJson());
    return id ?? 'new-draft-1';
  }

  @override
  Future<OwnedListing> get(String id) async {
    final existing = _existing.where((e) => e.listing.id == id).firstOrNull;
    if (existing != null && savedDrafts.isEmpty) return existing;
    return OwnedListing(
      PublicListing(
        id: id,
        title: savedDrafts.last['title'] as String,
        city: 'Amman',
        purpose: PublicListingPurpose.rent,
        monthlyRentJod: '420.000',
      ),
      OwnerListingStatus.draft,
      'Private lane',
    );
  }
}

void main() {
  group('OwnedListingSpecs model validation & normalization', () {
    test('preserves nulls, normalizes Arabic digits, and rejects invalid values', () {
      const empty = OwnedListingSpecs();
      expect(empty.hasAny, isFalse);
      expect(empty.isValid, isTrue);
      expect(empty.toJson(), {
        'bedrooms': null,
        'bathrooms': null,
        'areaSqm': null,
        'propertyType': null,
      });

      expect(OwnedListingSpecs.parseOptionalInt(''), isNull);
      expect(OwnedListingSpecs.parseOptionalInt('١٤٥'), 145);
      expect(OwnedListingSpecs.parseOptionalInt('abc'), -1);

      expect(const OwnedListingSpecs(bedrooms: -1).isValid, isFalse);
      expect(const OwnedListingSpecs(bedrooms: 21).isValid, isFalse);
      expect(const OwnedListingSpecs(areaSqm: 5).isValid, isFalse);
      expect(const OwnedListingSpecs(areaSqm: 10001).isValid, isFalse);
      expect(const OwnedListingSpecs(propertyType: 'castle').isValid, isFalse);
      expect(
        () => const OwnedListingSpecs(areaSqm: 5).toJson(),
        throwsFormatException,
      );
    });
  });

  group('OwnerListingDiscoveryScreen property specifications editor', () {
    testWidgets(
      'loads legacy null specs, rejects invalid area, saves valid specs, and edits existing specs',
      (tester) async {
        const ownerId = 'owner-spec-1';
        const listingId = 'listing-spec-1';
        final discoveryRepo = _FakeDiscoveryRepo();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountProvider.overrideWith(() => _OwnerActor(ownerId)),
              listingDiscoveryRepositoryProvider.overrideWithValue(
                discoveryRepo,
              ),
              localeControllerProvider.overrideWith((_) => LocaleController()),
            ],
            child: MaterialApp(
              locale: const Locale('en'),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [AppLocalizations.delegate],
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const OwnerListingDiscoveryScreen(
                          actorId: ownerId,
                          listingId: listingId,
                        ),
                      ),
                    ),
                    child: const Text('Open Editor'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open Editor'));
        await tester.pumpAndSettle();

        expect(find.text('Property specifications'), findsOneWidget);

        // 1. Invalid area (5 < 10) blocks submission and shows inline error
        final areaField = find.widgetWithText(TextField, 'Size (m²)');
        await tester.ensureVisible(areaField);
        await tester.enterText(areaField, '5');
        await tester.ensureVisible(find.text('Save'));
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Enter valid specifications (area between 10 and 10,000 m²).',
          ),
          findsOneWidget,
        );
        expect(discoveryRepo.specSaveCalls, 0);

        // 2. Enter valid Arabic-numeral area + select property type, then save
        await tester.ensureVisible(areaField);
        await tester.enterText(areaField, '١٤٥');
        final typeDropdown = find.text('Not set').first;
        await tester.ensureVisible(typeDropdown);
        await tester.tap(typeDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apartment').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save'));
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        expect(discoveryRepo.specSaveCalls, 1);
        expect(discoveryRepo.specs.areaSqm, 145);
        expect(discoveryRepo.specs.propertyType, 'apartment');
        expect(discoveryRepo.specs.bedrooms, isNull);

        // 3. Reopen existing listing editor: persisted specs preload and can be edited
        await tester.tap(find.text('Open Editor'));
        await tester.pumpAndSettle();
        expect(find.text('145'), findsOneWidget);
        expect(find.text('Apartment'), findsOneWidget);

        final areaFieldAgain = find.widgetWithText(TextField, 'Size (m²)');
        await tester.ensureVisible(areaFieldAgain);
        await tester.enterText(areaFieldAgain, '180');
        await tester.ensureVisible(find.text('Save'));
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        expect(discoveryRepo.specSaveCalls, 2);
        expect(discoveryRepo.specs.areaSqm, 180);
      },
    );

    testWidgets('denies editor view when active actor does not own listing', (
      tester,
    ) async {
      final discoveryRepo = _FakeDiscoveryRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedAccountProvider.overrideWith(
              () => _OwnerActor('unrelated-user'),
            ),
            listingDiscoveryRepositoryProvider.overrideWithValue(discoveryRepo),
            localeControllerProvider.overrideWith((_) => LocaleController()),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [AppLocalizations.delegate],
            home: OwnerListingDiscoveryScreen(
              actorId: 'actual-owner',
              listingId: 'listing-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Property specifications'), findsNothing);
    });
  });

  group('Draft creation flow supports optional property specifications', () {
    testWidgets('saves optional specs during normal draft creation', (
      tester,
    ) async {
      final ownerRepo = _FakeOwnerRepo();
      final discoveryRepo = _FakeDiscoveryRepo();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedAccountProvider.overrideWith(() => _OwnerActor('owner-1')),
            ownerListingsRepositoryProvider.overrideWithValue(ownerRepo),
            listingDiscoveryRepositoryProvider.overrideWithValue(discoveryRepo),
            localeControllerProvider.overrideWith((_) => LocaleController()),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(const Locale('en')),
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [AppLocalizations.delegate],
            home: const ConnectedOwnerListingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('New listing draft').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Khalda Flat');
      await tester.enterText(find.byType(TextField).at(1), 'Amman');
      await tester.enterText(find.byType(TextField).at(2), 'Private Street');

      // Expand optional specifications section and enter area
      await tester.ensureVisible(find.text('Property specifications'));
      await tester.tap(find.text('Property specifications'));
      await tester.pumpAndSettle();
      final areaField = find.widgetWithText(TextFormField, 'Size (m²)');
      await tester.ensureVisible(areaField);
      await tester.enterText(areaField, '155');
      await tester.pumpAndSettle();

      final cont = find.text('Continue').last;
      await tester.ensureVisible(cont);
      await tester.tap(cont);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '420.000');
      final saveDraft = find.text('Save draft').last;
      await tester.ensureVisible(saveDraft);
      await tester.tap(saveDraft);
      await tester.pumpAndSettle();

      expect(ownerRepo.savedDrafts, hasLength(1));
      expect(discoveryRepo.specSaveCalls, 1);
      expect(discoveryRepo.specs.areaSqm, 155);
    });

    testWidgets(
      'editing an existing draft loads persisted specs and preserves untouched fields on partial edit',
      (tester) async {
        const existingDraft = OwnedListing(
          PublicListing(
            id: 'existing-draft-1',
            title: 'Abdoun Villa Draft',
            city: 'Amman',
            purpose: PublicListingPurpose.rent,
            monthlyRentJod: '900.000',
          ),
          OwnerListingStatus.draft,
          'Private Villa Rd',
        );
        final ownerRepo = _FakeOwnerRepo(existing: [existingDraft]);
        final discoveryRepo = _FakeDiscoveryRepo()
          ..specs = const OwnedListingSpecs(
            bedrooms: 12,
            bathrooms: 10,
            areaSqm: 420,
            propertyType: 'villa',
          );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountProvider.overrideWith(() => _OwnerActor('owner-1')),
              ownerListingsRepositoryProvider.overrideWithValue(ownerRepo),
              listingDiscoveryRepositoryProvider.overrideWithValue(discoveryRepo),
              localeControllerProvider.overrideWith((_) => LocaleController()),
            ],
            child: MaterialApp(
              theme: AppTheme.dark(const Locale('en')),
              locale: const Locale('en'),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [AppLocalizations.delegate],
              home: const ConnectedOwnerListingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open existing draft -> Edit listing
        await tester.tap(find.text('Abdoun Villa Draft'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Edit listing'));
        await tester.tap(find.text('Edit listing'));
        await tester.pumpAndSettle();

        // Expand Property specifications: preloads 12 bedrooms, 10 bathrooms, 420 m2, Villa
        await tester.ensureVisible(find.text('Property specifications'));
        await tester.tap(find.text('Property specifications'));
        await tester.pumpAndSettle();
        expect(find.text('Villa'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        expect(find.text('10'), findsOneWidget);
        expect(find.text('420'), findsOneWidget);

        // Update only areaSqm to 450 -> bedrooms (12), bathrooms (10), villa must survive
        final areaField = find.widgetWithText(TextFormField, 'Size (m²)');
        await tester.ensureVisible(areaField);
        await tester.enterText(areaField, '450');
        await tester.pumpAndSettle();

        final cont = find.text('Continue').last;
        await tester.ensureVisible(cont);
        await tester.tap(cont);
        await tester.pumpAndSettle();

        final saveBtn = find.text('Save changes').last;
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(discoveryRepo.specSaveCalls, 1);
        expect(discoveryRepo.specs.bedrooms, 12);
        expect(discoveryRepo.specs.bathrooms, 10);
        expect(discoveryRepo.specs.propertyType, 'villa');
        expect(discoveryRepo.specs.areaSqm, 450);
      },
    );

    testWidgets('renders OwnerListingDiscoveryScreen read-only when canEdit is false', (
      tester,
    ) async {
      final discoveryRepo = _FakeDiscoveryRepo()
        ..specs = const OwnedListingSpecs(
          bedrooms: 14,
          bathrooms: 11,
          areaSqm: 320,
          propertyType: 'villa',
        );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedAccountProvider.overrideWith(() => _OwnerActor('owner-1')),
            listingDiscoveryRepositoryProvider.overrideWithValue(discoveryRepo),
            localeControllerProvider.overrideWith((_) => LocaleController()),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [AppLocalizations.delegate],
            home: OwnerListingDiscoveryScreen(
              actorId: 'owner-1',
              listingId: 'rented-1',
              canEdit: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('14'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
    });
  });

  group('Public listing details and cards show persisted specs and hide nulls', () {
    testWidgets('renders specs when present and omits them when null', (
      tester,
    ) async {
      const withSpecs = PublicListing(
        id: 'pub-1',
        title: 'Khalda Residence',
        city: 'Amman',
        purpose: PublicListingPurpose.rent,
        monthlyRentJod: '420.000',
        propertyType: 'apartment',
        bedrooms: 3,
        bathrooms: 2,
        areaSqm: 145,
      );
      const withoutSpecs = PublicListing(
        id: 'pub-2',
        title: 'Legacy Listing',
        city: 'Amman',
        purpose: PublicListingPurpose.rent,
        monthlyRentJod: '310.000',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localeControllerProvider.overrideWith((_) => LocaleController()),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [AppLocalizations.delegate],
            home: Scaffold(
              body: ListView(
                children: const [
                  ListingDetailSummary(listing: withSpecs),
                  PublicListingCard(listing: withoutSpecs),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Apartment'), findsOneWidget);
      expect(find.text('3 bed'), findsOneWidget);
      expect(find.text('2 bath'), findsOneWidget);
      expect(find.text('145 m²'), findsOneWidget);
      expect(find.text('Legacy Listing'), findsOneWidget);
    });
  });
}
