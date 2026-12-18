import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/owner_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/listing/connected_owner_listings_screen.dart';
import 'package:flutter/material.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Lessor extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('owner', 'Synthetic', 'lessor', true),
  );
  void changeOwner() => state = const ConnectedAccount(
    ConnectedProfile('other', 'Synthetic', 'lessor', true),
  );
}

class _DraftStore extends Fake implements OwnerListingsRepository {
  final saves = <Map<String, Object?>>[];
  int published = 0;
  bool malformed = false;
  @override
  Future<OwnedListingPage> list({
    String? cursor,
    OwnerListingStatus? status,
  }) async => OwnedListingPage(saves.isEmpty ? [] : [await get('one')], null);
  @override
  Future<String> save(OwnerDraft draft, {String? id}) async {
    saves.add(draft.toJson());
    if (malformed) throw const FormatException();
    return 'one';
  }

  @override
  Future<OwnedListing> get(String id) async => OwnedListing(
    PublicListing(
      id: id,
      title: saves.last['title'] as String,
      city: 'Amman',
      purpose: PublicListingPurpose.rent,
      monthlyRentJod: '350.125',
    ),
    published == 0 ? OwnerListingStatus.draft : OwnerListingStatus.available,
    'Private lane',
  );
  @override
  Future<void> publish(String id) async {
    published++;
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<_Lessor> _start(WidgetTester tester, _DraftStore store) async {
  final actor = _Lessor();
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
  await _tap(tester, 'New listing draft');
  return actor;
}

Future<void> _basics(WidgetTester tester) async {
  for (final entry in ['North flat', 'Amman', 'Private lane'].indexed) {
    await tester.enterText(find.byType(TextField).at(entry.$1), entry.$2);
  }
  await _tap(tester, 'Continue');
}

void main() {
  testWidgets('Switching owners conceals a pending publication review', (
    tester,
  ) async {
    final store = _DraftStore();
    final actor = await _start(tester, store);
    await _basics(tester);
    await tester.enterText(find.byType(TextField).first, '350');
    await _tap(tester, 'Save draft');
    await _tap(tester, 'Publish listing');
    actor.changeOwner();
    await tester.pumpAndSettle();
    expect(find.text('North flat'), findsNothing);
    expect(find.text('Publish listing'), findsNothing);
    expect(store.published, 0);
  });
  testWidgets(
    'Compact dark editor supports large text when editing a saved draft',
    (tester) async {
      final store = _DraftStore();
      await _start(tester, store);
      await _basics(tester);
      await tester.enterText(find.byType(TextField).first, '350.125');
      await _tap(tester, 'Save draft');
      await _tap(tester, 'Edit listing');
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(find.text('Private lane'), findsOneWidget);
      await _tap(tester, 'Continue');
      expect(find.text('350.125'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Validate details and exact JOD, then review public fields before publishing',
    (tester) async {
      final store = _DraftStore();
      await _start(tester, store);
      await _tap(tester, 'Continue');
      expect(find.text('Required'), findsNWidgets(3));
      await _basics(tester);
      await tester.enterText(find.byType(TextField).first, '350.1234');
      await _tap(tester, 'Save draft');
      expect(find.textContaining('three decimal places'), findsOneWidget);
      expect(store.saves, isEmpty);
      await tester.enterText(find.byType(TextField).first, '٣٥٠٫١٢٥');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Private lane'), findsOneWidget);
      await _tap(tester, 'Continue');
      expect(find.text('٣٥٠٫١٢٥'), findsOneWidget);
      await _tap(tester, 'Save draft');
      expect(store.saves.single['monthlyRentJod'], '350.125');
      expect(store.saves.single['addressLine'], 'Private lane');
      await _tap(tester, 'Publish listing');
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('North flat'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Private lane'),
        ),
        findsNothing,
      );
      expect(store.published, 0);
      await _tap(tester, 'Publish listing');
      expect(store.published, 1);
    },
  );
  testWidgets('A malformed create response cannot submit a duplicate draft', (
    tester,
  ) async {
    final store = _DraftStore()..malformed = true;
    await _start(tester, store);
    await _basics(tester);
    await tester.enterText(find.byType(TextField).first, '350');
    await _tap(tester, 'Save draft');
    expect(
      find.textContaining('The draft may have been saved'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save draft'))
          .onPressed,
      isNull,
    );
    expect(store.saves, hasLength(1));
  });
  testWidgets('Switching owners removes private draft state', (tester) async {
    final actor = await _start(tester, _DraftStore());
    await tester.enterText(find.byType(TextField).at(2), 'Private lane');
    actor.changeOwner();
    await tester.pumpAndSettle();
    expect(find.text('Private lane'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });
}
