import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/contract/connected_contracts_screen.dart';
import 'package:ajerni_app/src/features/contract/lease_renewal_panel.dart';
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
      RentalContract.fromJson({
        'id': 'opaque-id-hidden',
        'tenantId': 'tenant',
        'lessorId': 'lessor',
        'status': 'active',
        'agreementType': 'rent',
        'monthlyRentJod': '345.017',
        'startsOn': '2026-12-17',
        'endsOn': '2027-12-17',
      }),
    ],
    nextCursor: null,
  );
}

class _Revisions extends _Contracts {
  _Revisions(this.active);

  static const earlierNote = 'Please update the monthly rent.';
  static const currentNote = 'The revised monthly rent works for me.';

  final bool active;
  @override
  Future<LeaseRenewalState> renewal(String id) async =>
      LeaseRenewalState.fromJson({'canPropose': true, 'canRespond': false});

  @override
  Future<RentalContract> get(String id) async => RentalContract.fromJson({
    'id': id,
    'tenantId': 'tenant',
    'lessorId': 'owner',
    'status': active ? 'active' : 'draft',
    'endsOn': '2028-01-01',
    'agreementType': 'rent',
    'startsOn': '2027-01-01',
    'versions': [
      for (final version in [1, 2])
        {
          'id': 'version-$version',
          'version': version,
          'sourceOfferRevision': 3,
          'startsOn': '2027-01-01',
          'monthlyRentJod': version == 1 ? '315.250' : '315.251',
        },
    ],
  });

  @override
  Future<ContractReviews> reviews(String id, String version) async {
    final (state, decision, note) = switch (version) {
      'version-1' => ('changes_requested', 'changes_requested', earlierNote),
      'version-2' => ('one_approved', 'approved', currentNote),
      _ => throw ArgumentError.value(version, 'version'),
    };
    return ContractReviews.fromJson({
      'state': state,
      'reviews': [
        {
          'id': 'review-$version',
          'reviewerId': 'owner',
          'decision': decision,
          'note': note,
        },
      ],
    });
  }
}

void main() {
  for (final active in [false, true]) {
    for (final ar in [false, true]) {
      testWidgets(
        'shows version-specific reviews and only allows actions on current terms, '
        'active $active, Arabic $ar',
        (tester) async {
          final locale = Locale(ar ? 'ar' : 'en');
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                connectedAccountProvider.overrideWith(_Participant.new),
                contractReviewRepositoryProvider.overrideWithValue(
                  _Revisions(active),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.build(locale),
                locale: locale,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                supportedLocales: AppLocalizations.supportedLocales,
                home: const ConnectedContractsScreen(id: 'draft'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final context = tester.element(find.byType(ConnectedContractsScreen));
          final draftActions = [
            for (final label in [
              'contractProposeRevision',
              'contractDecision_approved',
              'contractDecision_changes_requested',
            ])
              find.widgetWithText(OutlinedButton, context.t(label)),
          ];
          final renewalAction = find.widgetWithText(
            OutlinedButton,
            context.t('leaseRenewalPropose'),
          );
          final renewalPanel = find.byType(LeaseRenewalPanel);
          final historyNotice = find.text(context.t('contractHistoryNotice'));

          void expectCurrentVersion() {
            expect(historyNotice, findsNothing);
            expect(
              find.text(
                '${context.t('contractTermsApproved')}\n${_Revisions.currentNote}',
              ),
              findsOneWidget,
            );
            expect(find.textContaining(_Revisions.earlierNote), findsNothing);
            for (final action in draftActions) {
              expect(action, active ? findsNothing : findsOneWidget);
              if (!active) {
                expect(
                  tester.widget<OutlinedButton>(action).onPressed,
                  isNotNull,
                );
              }
            }
            expect(renewalPanel, active ? findsOneWidget : findsNothing);
            expect(renewalAction, active ? findsOneWidget : findsNothing);
            if (active) {
              expect(
                tester.widget<OutlinedButton>(renewalAction).onPressed,
                isNotNull,
              );
            }
          }

          expectCurrentVersion();
          await tester.tap(find.byType(DropdownButton<String>));
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(context.t('contractVersion', {'version': 1})).last,
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('315.250'), findsOneWidget);
          expect(find.textContaining('315.251'), findsNothing);
          for (final action in draftActions) {
            expect(action, findsNothing);
          }
          expect(renewalPanel, findsNothing);
          expect(
            find.text(
              '${context.t('contractReviewState_changes_requested')}\n${_Revisions.earlierNote}',
            ),
            findsOneWidget,
          );
          expect(find.textContaining(_Revisions.currentNote), findsNothing);
          expect(
            find.text(
              context.t('contractSourceOfferRevision', {'revision': 3}),
            ),
            findsOneWidget,
          );
          expect(historyNotice, findsOneWidget);
          await tester.tap(find.byType(DropdownButton<String>));
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(context.t('contractVersion', {'version': 2})).last,
          );
          await tester.pumpAndSettle();
          expectCurrentVersion();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  for (final ar in [false, true]) {
    testWidgets(
      'contract summary shows the terms, hides IDs and clears on expiry, Arabic $ar',
      (tester) async {
        tester.view.physicalSize = const Size(320, 780);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final locale = Locale(ar ? 'ar' : 'en');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountProvider.overrideWith(_Participant.new),
              contractReviewRepositoryProvider.overrideWithValue(_Contracts()),
            ],
            child: MaterialApp(
              theme: ar ? AppTheme.dark(locale) : AppTheme.build(locale),
              locale: locale,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const ConnectedContractsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(ConnectedContractsScreen));
        final dates = MaterialLocalizations.of(context);
        expect(find.text(ar ? 'نشط' : 'Active'), findsOneWidget);
        expect(find.textContaining('345.017'), findsOneWidget);
        expect(
          find.textContaining(dates.formatShortDate(DateTime(2026, 12, 17))),
          findsOneWidget,
        );
        expect(
          find.textContaining(dates.formatShortDate(DateTime(2027, 12, 17))),
          findsOneWidget,
        );
        expect(find.textContaining('opaque'), findsNothing);
        expect(tester.takeException(), isNull);
        (ProviderScope.containerOf(
                  context,
                  listen: false,
                ).read(connectedAccountProvider.notifier)
                as _Participant)
            .expire();
        await tester.pumpAndSettle();
        expect(find.textContaining('345.017'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
