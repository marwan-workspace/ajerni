import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/contract/simulated_signing_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Account extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('actor', 'Demo actor', 'tenant', false),
  );
}

class _Signing extends Fake implements ContractReviewRepository {
  int requests = 0;
  bool signed = false;
  int activations = 0;

  @override
  Future<void> activateSimulatedTenancy(
    String contract,
    String version,
    String digest,
  ) async {
    expect((contract, version, digest), ('contract', 'version', 'digest'));
    activations++;
  }

  @override
  Future<SimulatedSigningStatus> simulatedSigningStatus(
    String contract,
    String version,
  ) async => (yours: signed, other: signed);

  @override
  Future<String> requestSimulatedCode(
    String contract,
    String version,
    String digest,
  ) async {
    expect((contract, version, digest), ('contract', 'version', 'digest'));
    requests++;
    return 'challenge';
  }

  @override
  Future<SimulatedSigningStatus> confirmSimulatedSignature(
    String contract,
    String version,
    String digest,
    String challenge,
    String code,
  ) async {
    expect(
      (contract, version, digest, challenge, code),
      ('contract', 'version', 'digest', 'challenge', '012345'),
    );
    return (yours: true, other: true);
  }
}

void main() {
  testWidgets('activation posts the displayed signed version then refreshes', (
    tester,
  ) async {
    final signing = _Signing()..signed = true;
    var refreshes = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedAccountProvider.overrideWith(_Account.new),
          contractReviewRepositoryProvider.overrideWithValue(signing),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: Scaffold(
            body: SimulatedSigningPanel(
              contract: 'contract',
              version: 'version',
              digest: 'digest',
              actor: 'actor',
              onActivated: () => refreshes++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activate tenancy'));
    await tester.pumpAndSettle();
    expect(signing.activations, 1);
    expect(refreshes, 1);
  });

  testWidgets(
    'requires consent before both requesting and confirming a demo code',
    (tester) async {
      final signing = _Signing();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedAccountProvider.overrideWith(_Account.new),
            contractReviewRepositoryProvider.overrideWithValue(signing),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: Scaffold(
              body: SimulatedSigningPanel(
                contract: 'contract',
                version: 'version',
                digest: 'digest',
                actor: 'actor',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final request = find.widgetWithText(
        OutlinedButton,
        'Send signing code',
      );
      expect(tester.widget<OutlinedButton>(request).onPressed, isNull);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(request);
      await tester.pumpAndSettle();
      expect(signing.requests, 1);
      await tester.enterText(find.byType(TextField), '٠١٢٣٤٥');
      await tester.pumpAndSettle();

      final confirm = find.widgetWithText(
        FilledButton,
        'Confirm signature',
      );
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(
        find.text('Both parties signed this version. It is not legally binding.'),
        findsOneWidget,
      );
      expect(find.text('Activate tenancy'), findsNothing);
    },
  );
}
