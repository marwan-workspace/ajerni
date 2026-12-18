import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/contract/connected_contracts_screen.dart';
import 'package:ajerni_app/src/features/offer/connected_rental_offers_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Tenant extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('tenant', 'Test', 'tenant', true),
  );
}

class _Draft extends Fake implements ContractReviewRepository {
  @override
  Future<RentalContract> get(String id) async => RentalContract.fromJson({
    'id': id,
    'tenantId': 'tenant',
    'lessorId': 'lessor',
    'status': 'draft',
    'agreementType': 'rent',
    'startsOn': '2027-02-10',
    'versions': [
      {
        'id': 'latest',
        'version': 2,
        'sourceOfferRevision': 1,
        'startsOn': '2027-02-10',
        'monthlyRentJod': '310.125',
      },
    ],
  });

  @override
  Future<ContractReviews> reviews(String id, String version) async =>
      ContractReviews.fromJson({'state': 'awaiting_review', 'reviews': []});
}

Future<void> _pump(WidgetTester tester, Locale locale, Widget home) async {
  tester.view.physicalSize = const Size(320, 700);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        connectedAccountProvider.overrideWith(_Tenant.new),
        contractReviewRepositoryProvider.overrideWithValue(_Draft()),
      ],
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
    ),
  );
  await tester.pumpAndSettle();
}

void _expectFullLabel(WidgetTester tester, String label, Finder field) {
  final text = find.text(label);
  expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse);
  expect(tester.getBottomLeft(text).dy, lessThan(tester.getTopLeft(field).dy));
  expect(tester.getSemantics(field).label, contains(label));
}

void main() {
  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('Review notes wrap on a 320px screen at 200%, $locale', (
      tester,
    ) async {
      const home = ConnectedContractsScreen(id: 'draft');
      await _pump(tester, locale, home);
      final context = tester.element(find.byWidget(home));
      final review = find.text(context.t('contractDecision_approved'));
      await tester.scrollUntilVisible(
        review,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(review);
      await tester.pumpAndSettle();
      final notes = find.byType(TextField);
      await tester.ensureVisible(notes);
      _expectFullLabel(tester, context.t('offerNotesOptional'), notes);
      await tester.enterText(notes, 'Please check the dates.');
      await tester.pumpAndSettle();
      _expectFullLabel(tester, context.t('offerNotesOptional'), notes);
      await tester.tap(find.text(context.t('cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Offer title clears the rent field at 320px and 200%, $locale',
      (tester) async {
        const listing = PublicListing(
          id: 'listing',
          title: 'Two bedroom apartment in Amman',
          city: 'Amman',
          purpose: PublicListingPurpose.rent,
          monthlyRentJod: '310.125',
        );
        await _pump(
          tester,
          locale,
          const Scaffold(body: ConnectedOfferButton(listing: listing)),
        );
        await tester.tap(find.byType(ConnectedOfferButton));
        await tester.pumpAndSettle();
        final rent = find.byType(TextField).first;
        final context = tester.element(rent);
        expect(
          tester.getTopLeft(rent).dy -
              tester.getBottomLeft(find.text(listing.title)).dy,
          greaterThanOrEqualTo(16),
        );
        expect(tester.widget<TextField>(rent).controller!.text, '310.125');
        final label = context.t('offerNotesOptional');
        await tester.scrollUntilVisible(
          find.text(label),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final notes = find.byType(TextField).last;
        _expectFullLabel(tester, label, notes);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
