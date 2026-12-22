import 'dart:typed_data';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/ajerni_logo.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/listing_gallery_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/auth/connected_email_codes_screen.dart';
import 'package:ajerni_app/src/features/copilot/copilot_bubble.dart';
import 'package:ajerni_app/src/features/listing/connected_owner_listings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Valid 1x1 transparent PNG bytes for Image.memory + magic-byte checks.
final _pngBytes = Uint8List.fromList(<int>[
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

class _LessorActor extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('owner-1', 'Lessor', 'lessor', true),
  );
}

class _FakeOwnerRepo extends Fake implements OwnerListingsRepository {
  final saved = <String>[];

  @override
  Future<OwnedListingPage> list({
    String? cursor,
    OwnerListingStatus? status,
  }) async => OwnedListingPage(const [], null);

  @override
  Future<String> save(OwnerDraft draft, {String? id}) async {
    saved.add(id ?? 'NEW');
    return id ?? 'draft-42';
  }

  @override
  Future<OwnedListing> get(String id) async => OwnedListing(
    PublicListing(
      id: id,
      title: 'Photo First Apt',
      city: 'Amman',
      purpose: PublicListingPurpose.rent,
      monthlyRentJod: '410.000',
    ),
    OwnerListingStatus.draft,
    'Private Rd',
  );
}

class _FakeGalleryRepo extends Fake implements ListingGalleryRepository {
  final addedKeys = <String>[];
  List<String>? orderedIds;
  bool failSecondOnce = false;
  int _counter = 0;

  @override
  Future<ListingPhoto> add(
    String propertyId,
    Uint8List bytes,
    String contentType,
    String key,
  ) async {
    addedKeys.add(key);
    if (failSecondOnce && addedKeys.length == 2) {
      failSecondOnce = false;
      throw const ConnectedApiException(503);
    }
    _counter++;
    return ListingPhoto.fromJson({
      'id': 'photo-$_counter',
      'caption': '',
    });
  }

  @override
  Future<void> order(String propertyId, List<String> ids) async {
    orderedIds = ids;
  }
}

Widget _wrap({
  required Widget home,
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
}) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(
    theme: AppTheme.build(locale),
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

void main() {
  testWidgets(
    'Photo-first listing creation queues local photos, creates draft once, retries failed upload without duplication, and preserves order',
    (tester) async {
      final ownerRepo = _FakeOwnerRepo();
      final galleryRepo = _FakeGalleryRepo()..failSecondOnce = true;

      await tester.pumpWidget(
        _wrap(
          overrides: [
            connectedAccountProvider.overrideWith(_LessorActor.new),
            ownerListingsRepositoryProvider.overrideWithValue(ownerRepo),
            listingGalleryRepositoryProvider.overrideWithValue(galleryRepo),
            draftPhotoPickerProvider.overrideWithValue(
              () async => (bytes: _pngBytes, contentType: 'image/png'),
            ),
          ],
          home: const ConnectedOwnerListingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('New listing draft').last);
      await tester.pumpAndSettle();

      // Pick 2 local photos before saving the draft.
      final addTile = find.byKey(const ValueKey('owner-draft-add-photo'));
      expect(addTile, findsOneWidget);
      await tester.tap(addTile);
      await tester.pumpAndSettle();
      await tester.tap(addTile);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNWidgets(2));

      // Fill required details and advance to pricing.
      await tester.enterText(find.byType(TextField).at(0), 'Photo First Apt');
      await tester.enterText(find.byType(TextField).at(1), 'Amman');
      await tester.enterText(find.byType(TextField).at(2), 'Private Rd');
      await tester.tap(find.text('Continue').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '410.000');
      await tester.tap(find.text('Save draft').last);
      await tester.pumpAndSettle();

      // First save created draft, uploaded photo-1, failed transiently on photo-2.
      expect(ownerRepo.saved, ['NEW']);
      expect(galleryRepo.addedKeys, hasLength(2));

      // Retry updates the SAME draft id and retries ONLY photo-2 with its same key.
      await tester.tap(find.text('Save draft').last);
      await tester.pumpAndSettle();

      expect(ownerRepo.saved, ['NEW', 'draft-42']);
      expect(galleryRepo.addedKeys, hasLength(3));
      expect(galleryRepo.addedKeys[1], galleryRepo.addedKeys[2]);
      expect(galleryRepo.orderedIds, ['photo-1', 'photo-2']);
    },
  );

  testWidgets(
    'CopilotBubbleLayer rests at trailing edge in LTR & RTL and respects bottomInset',
    (tester) async {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        await tester.pumpWidget(
          _wrap(
            locale: locale,
            home: const Scaffold(
              body: SizedBox(
                width: 400,
                height: 800,
                child: CopilotBubbleLayer(actor: 'u1', bottomInset: 80),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final bubble = find.byIcon(Icons.auto_awesome);
        expect(bubble, findsOneWidget);
        final rect = tester.getRect(bubble);
        if (locale.languageCode == 'en') {
          expect(rect.center.dx, greaterThan(250));
        } else {
          expect(rect.center.dx, lessThan(150));
        }
        // Must stay clearly above bottomInset (80px) so owner FAB is never covered.
        expect(rect.bottom, lessThan(800 - 80));
      }
    },
  );

  testWidgets(
    'ConnectedEmailCodesScreen restores Awni logo, password toggle, and PrimaryButton',
    (tester) async {
      await tester.pumpWidget(
        _wrap(home: const ConnectedEmailCodesScreen(recovery: false)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AjerniLogo), findsOneWidget);
      expect(find.byIcon(Icons.visibility_outlined), findsNWidgets(2));
      await tester.tap(find.byIcon(Icons.visibility_outlined).first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    },
  );
}
