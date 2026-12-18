import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/rental_offers_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/offer/connected_rental_offers_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Participant extends ConnectedAccountController {
  @override
  ConnectedAccount? build() => const ConnectedAccount(
    ConnectedProfile('participant', 'Test', 'tenant', true),
  );
  void expire() => state = null;
}

class _Offers extends Fake implements RentalOffersRepository {
  var listCalls = 0;
  var detailCalls = 0;

  Map<String, Object?> summary(bool sent) => {
    'id': sent ? 'opaque-sent' : 'private-received',
    'bidderId': sent ? 'participant' : 'other',
    'lessorId': sent ? 'other' : 'participant',
    'status': sent ? 'accepted' : 'countered',
    'revision': sent ? 2 : 3,
    'acceptedRevision': sent ? 2 : null,
  };

  @override
  Future<RentalOfferPage> list({String? cursor}) async {
    listCalls++;
    return RentalOfferPage([
      RentalOffer.fromJson(summary(true)),
      RentalOffer.fromJson(summary(false)),
    ], null);
  }

  @override
  Future<RentalOffer> get(String id) async {
    detailCalls++;
    return RentalOffer.fromJson({
      ...summary(false),
      'revisions': [
        {
          'revision': 3,
          'proposerId': 'other',
          'monthlyRentJod': '345.017',
          'startsOn': '2027-03-12',
          'endsOn': '2028-03-12',
        },
      ],
    });
  }
}

void main() {
  for (final ar in [false, true]) {
    for (final detail in [false, true]) {
      testWidgets(
        'Small offers screen at 200% text, Arabic $ar, details $detail',
        (tester) async {
          tester.view.physicalSize = const Size(320, 820);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final locale = Locale(ar ? 'ar' : 'en');
          final repo = _Offers();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                connectedAccountProvider.overrideWith(_Participant.new),
                rentalOffersRepositoryProvider.overrideWithValue(repo),
              ],
              child: MaterialApp(
                theme: ar ? AppTheme.dark(locale) : AppTheme.build(locale),
                locale: locale,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                supportedLocales: AppLocalizations.supportedLocales,
                home: ConnectedRentalOffersScreen(
                  id: detail ? 'private-received' : null,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final context = tester.element(
            find.byType(ConnectedRentalOffersScreen),
          );
          final dates = MaterialLocalizations.of(context);
          expect(tester.takeException(), isNull);
          expect(find.textContaining('opaque'), findsNothing);
          expect(find.textContaining('private'), findsNothing);
          expect(repo.listCalls, detail ? 0 : 1);
          expect(repo.detailCalls, detail ? 1 : 0);
          if (detail) {
            expect(find.textContaining('345.017'), findsOneWidget);
            for (final year in [2027, 2028]) {
              expect(
                find.textContaining(
                  dates.formatShortDate(DateTime(year, 3, 12)),
                ),
                findsOneWidget,
              );
            }
          } else {
            expect(find.text(context.t('offerSentLabel')), findsOneWidget);
            expect(find.text(context.t('offerReceivedLabel')), findsOneWidget);
            expect(find.text(context.t('offer_accepted')), findsOneWidget);
            expect(find.text(context.t('offer_countered')), findsOneWidget);
            expect(
              find.text(
                context.t('contractVersion', {
                  'version': dates.formatDecimal(2),
                }),
              ),
              findsOneWidget,
            );
            expect(find.text(dates.formatDecimal(1)), findsOneWidget);
            expect(find.text(dates.formatDecimal(2)), findsOneWidget);
          }
          (ProviderScope.containerOf(
                    context,
                    listen: false,
                  ).read(connectedAccountProvider.notifier)
                  as _Participant)
              .expire();
          await tester.pumpAndSettle();
          expect(find.textContaining('345.017'), findsNothing);
          expect(find.text(context.t('offerReceivedLabel')), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
