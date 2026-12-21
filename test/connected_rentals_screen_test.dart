import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/rentals/connected_rentals_screen.dart';
import 'package:ajerni_app/src/data/repositories/rental_offers_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Participant extends ConnectedAccountController {
  @override
  ConnectedAccount? build() => const ConnectedAccount(
    ConnectedProfile('tenant', 'Test', 'tenant', true),
  );
  void expire() => state = null;
}

class _Contracts extends Fake implements ContractReviewRepository {
  @override
  Future<({List<RentalContract> items, String? nextCursor})> list({
    String? cursor,
  }) async => (
    items: [
      for (final status in ['active', 'completed', 'draft'])
        RentalContract.fromJson({
          'id': 'opaque-$status',
          'tenantId': 'tenant',
          'lessorId': 'lessor',
          'status': status,
          'agreementType': 'rent',
          'monthlyRentJod': status == 'active'
              ? '345.017'
              : status == 'completed'
              ? '248.075'
              : '333.000',
          'startsOn': '2026-12-17',
          'endsOn': '2027-12-17',
        }),
    ],
    nextCursor: null,
  );
}

class _Offers extends Fake implements RentalOffersRepository {
  int calls = 0;
  @override
  Future<RentalOfferPage> list({String? cursor}) async {
    calls++;
    return RentalOfferPage([], null);
  }
}

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets(
      'Rental tabs separate current, past and draft contracts and clear records on logout ($language)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final locale = Locale(language);
        final offers = _Offers();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountProvider.overrideWith(_Participant.new),
              contractReviewRepositoryProvider.overrideWithValue(_Contracts()),
              rentalOffersRepositoryProvider.overrideWithValue(offers),
            ],
            child: MaterialApp(
              theme: language == 'ar'
                  ? AppTheme.dark(locale)
                  : AppTheme.build(locale),
              locale: locale,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const ConnectedRentalsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(ConnectedRentalsScreen));
        expect(find.textContaining('345.017'), findsOneWidget);
        expect(find.textContaining('248.075'), findsNothing);
        expect(find.textContaining('333.000'), findsNothing);
        expect(offers.calls, 0);
        Future<void> select(String key) async {
          final tab = find.text(context.t(key)).first;
          await tester.ensureVisible(tab);
          await tester.pumpAndSettle();
          await tester.tap(tab);
          await tester.pumpAndSettle();
        }

        await select('offersTab');
        expect(offers.calls, 1);
        expect(find.text(context.t('noOffers')), findsOneWidget);
        await select('past');
        expect(find.textContaining('248.075'), findsOneWidget);
        expect(find.textContaining('345.017'), findsNothing);
        expect(find.textContaining('333.000'), findsNothing);
        expect(find.textContaining('opaque'), findsNothing);
        (ProviderScope.containerOf(
                  context,
                ).read(connectedAccountProvider.notifier)
                as _Participant)
            .expire();
        await tester.pumpAndSettle();
        expect(find.textContaining('248.075'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
