import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/features/contract/agreement_preview_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _version = {
  'id': 'fixture-version',
  'version': 1,
  'sourceOfferRevision': 2,
  'monthlyRentJod': '347.500',
  'startsOn': '2027-04-01',
};

void main() {
  test('preserves older agreement versions without a preview', () {
    expect(ContractVersion.fromJson(_version).agreementPreview, isNull);
  });

  testWidgets(
    'switches between versioned Arabic and English contract wording',
    (tester) async {
      final version = ContractVersion.fromJson({
        ..._version,
        'agreementPreview': {
          'templateId': 'fixture-preview',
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
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: Scaffold(
            body: ListView(
              children: [
                AgreementPreviewPanel(preview: version.agreementPreview!),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bilingual agreement draft'));
      await tester.pumpAndSettle();
      expect(find.text('Read meters at handover.'), findsOneWidget);

      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      final arabic = find.text('تُسجّل قراءات العدادات عند التسليم.');
      expect(arabic, findsOneWidget);
      expect(Directionality.of(tester.element(arabic)), TextDirection.rtl);
      expect(find.text('Read meters at handover.'), findsNothing);
    },
  );
}
