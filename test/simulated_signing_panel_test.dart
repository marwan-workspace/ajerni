import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/rental_journey_providers.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/buttons.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/features/contract/connected_sign_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Accounts extends Fake implements ConnectedAccountRepository {}

class _Signing extends Fake implements ContractReviewRepository {
  final requests = <(String, String, String)>[];
  @override
  Future<String> requestSimulatedCode(
    String contract,
    String version,
    String digest,
  ) async {
    requests.add((contract, version, digest));
    return 'challenge-${requests.length}';
  }
}

const _version = {
  'id': 'v2',
  'version': 2,
  'sourceOfferRevision': 1,
  'monthlyRentJod': '347.500',
  'startsOn': '2027-04-01',
};

void main() {
  test(
    'older versions without a preview retain their exact version and rent',
    () {
      final version = ContractVersion.fromJson(_version);
      expect(version.agreementPreview, isNull);
      expect(version.number, 2);
      expect(version.sourceRevision, 1);
      expect(version.monthlyRent, '347.500');
    },
  );

  test('an agreement preview preserves both versions of each clause', () {
    final version = ContractVersion.fromJson({
      ..._version,
      'agreementPreview': {
        'templateId': 'fixture',
        'sections': [
          {
            'en': {'title': 'Utilities', 'body': 'Read meters at handover.'},
            'ar': {
              'title': 'الفواتير',
              'body': 'تُسجّل قراءات العدادات عند التسليم.',
            },
          },
        ],
      },
    });
    final section = version.agreementPreview!.sections.single;
    expect(section.en.body, 'Read meters at handover.');
    expect(section.ar.body, 'تُسجّل قراءات العدادات عند التسليم.');
  });

  testWidgets(
    'consent gates requesting, resending and confirming a signing code',
    (tester) async {
      final signing = _Signing();
      tester.view.physicalSize = const Size(420, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
            contractReviewRepositoryProvider.overrideWithValue(signing),
            rentalContractProvider('lease').overrideWith(
              (_) async => RentalContract.fromJson({
                'id': 'lease',
                'tenantId': 'tenant',
                'lessorId': 'owner',
                'agreementType': 'rental',
                'startsOn': '2027-04-01',
                'status': 'pending_signatures',
                'versions': [_version],
              }),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.build(const Locale('en')),
            localizationsDelegates: const [AppLocalizations.delegate],
            home: const ConnectedSignScreen(
              contractId: 'lease',
              versionId: 'v2',
              digest: 'fixture',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      PrimaryButton action() =>
          tester.widget<PrimaryButton>(find.byType(PrimaryButton));
      TextLinkButton resend() =>
          tester.widget<TextLinkButton>(find.byType(TextLinkButton));
      Future<void> toggle() async {
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
      }

      expect(action().onPressed, isNull);
      await toggle();
      await tester.tap(find.byType(PrimaryButton));
      await tester.pumpAndSettle();
      expect(signing.requests, [('lease', 'v2', 'fixture')]);
      expect(action().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pumpAndSettle();
      expect(action().onPressed, isNotNull);
      await toggle();
      expect(action().onPressed, isNull);
      expect(resend().onPressed, isNull);
      await toggle();
      await tester.tap(find.byType(TextLinkButton));
      await tester.pumpAndSettle();
      expect(signing.requests, [
        ('lease', 'v2', 'fixture'),
        ('lease', 'v2', 'fixture'),
      ]);
      expect(action().onPressed, isNull);
    },
  );
}
