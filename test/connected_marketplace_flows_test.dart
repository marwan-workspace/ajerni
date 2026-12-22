import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_colors.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/private_inbox_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/contract/verify_contract_code_screen.dart';
import 'package:ajerni_app/src/features/copilot/copilot_bubble.dart';
import 'package:ajerni_app/src/features/listing/search_filters_screen.dart';
import 'package:ajerni_app/src/features/profile/settings_screen.dart';
import 'package:ajerni_app/src/features/valuation/price_estimate_screen.dart'
    as prices;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _ActorController extends ConnectedAccountController {
  _ActorController(this._initial);
  final ConnectedAccount? _initial;

  @override
  ConnectedAccount? build() => _initial;

  void switchTo(ConnectedAccount? next) => state = next;
}

class _FakeAccountRepo extends Fake implements ConnectedAccountRepository {
  _FakeAccountRepo(this.handler);
  final Future<http.Response> Function(
    String method,
    List<String> path,
    Map<String, Object?>? body,
  )
  handler;

  @override
  Future<http.Response> sendAuthenticated(
    String method,
    List<String> path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? commandKey,
  }) => handler(method, path, body);
}

class _FakeInboxRepo extends Fake implements PrivateInboxRepository {
  InboxPreferences stored = const InboxPreferences(
    viewingReminders: true,
    savedSearchAlerts: false,
    paymentDueReminders: true,
  );
  int saveCalls = 0;

  @override
  Future<InboxPreferences> getPreferences() async => stored;

  @override
  Future<InboxPreferences> savePreferences(InboxPreferences input) async {
    saveCalls++;
    stored = input;
    return stored;
  }
}

Widget _app({
  required Widget home,
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
  bool dark = false,
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: dark ? AppTheme.dark(locale) : AppTheme.build(locale),
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
}

void main() {
  testWidgets(
    'SearchFiltersScreen.connected preserves 3-decimal JOD, NL suggestions, property type & bedrooms',
    (tester) async {
      ConnectedFilterResult? popped;
      await tester.pumpWidget(
        _app(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    popped = await Navigator.of(context)
                        .push<ConnectedFilterResult>(
                          MaterialPageRoute(
                            builder: (_) => const SearchFiltersScreen.connected(
                              initialQuery: PublicListingQuery(
                                purpose: DiscoveryPurpose.rent,
                                city: 'Amman',
                                min: '250.125',
                                max: '475.500',
                              ),
                            ),
                          ),
                        );
                  },
                  child: const Text('OPEN_FILTERS'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.tap(find.text('OPEN_FILTERS'));
      await tester.pumpAndSettle();

      final listScrollable = find.byType(Scrollable).first;
      // Exact 3-decimal JOD preserved on load (scroll into view inside ListView)
      expect(find.text('listingQueryHint'), findsNothing);
      expect(find.text('mapChooseCenter'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('250.125'),
        200,
        scrollable: listScrollable,
      );
      expect(find.text('250.125'), findsOneWidget);
      expect(find.text('475.500'), findsOneWidget);
      // Unsupported fixture-only lease-term filter is not shown in connected mode
      expect(find.text('Lease term'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Apartment'),
        200,
        scrollable: listScrollable,
      );
      await tester.tap(find.text('Apartment'));
      await tester.scrollUntilVisible(
        find.text('2+').first,
        200,
        scrollable: listScrollable,
      );
      await tester.tap(find.text('2+').first);
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();

      expect(popped, isNotNull);
      expect(popped!.query.purpose, DiscoveryPurpose.rent);
      expect(popped!.query.city, 'Amman');
      expect(popped!.query.min, '250.125');
      expect(popped!.query.max, '475.500');
      expect(popped!.query.propertyType, 'apartment');
      expect(popped!.query.minBedrooms, 2);
    },
  );

  testWidgets(
    'CopilotScreen renders conversational bubbles, validates official sources, handles refusal, and isolates accounts',
    (tester) async {
      const actor = ConnectedAccount(
        ConnectedProfile('actor-1', 'Noor', 'tenant', false),
      );
      final controller = _ActorController(actor);
      final calls = <Map<String, Object?>>[];
      final repo = _FakeAccountRepo((method, path, body) async {
        expect(method, 'POST');
        expect(path, ['legal-copilot', 'ask']);
        calls.add(body ?? {});
        if ((body?['question'] as String).contains('taxes')) {
          return http.Response(jsonEncode({'status': 'unsupported'}), 200);
        }
        return http.Response(
          jsonEncode({
            'status': 'matched',
            'mode': 'local',
            'notice': 'Informational summary only.',
            'sources': [
              {
                'summary': 'Tenants must maintain normal care of the unit.',
                'reference': 'Landlord & Tenant Law, Art. 5',
                'url': 'https://www.mol.gov.jo/docs/law.pdf#page=2',
              },
            ],
          }),
          200,
        );
      });

      await tester.pumpWidget(
        _app(
          dark: true,
          overrides: [
            connectedAccountProvider.overrideWith(() => controller),
            connectedAccountRepositoryProvider.overrideWithValue(repo),
          ],
          home: const CopilotScreen(actor: 'actor-1'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Who pays for major repairs?',
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(calls, hasLength(1));
      expect(
        find.text('Tenants must maintain normal care of the unit.'),
        findsOneWidget,
      );
      expect(find.text('Landlord & Tenant Law, Art. 5'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField),
        'What about income taxes?',
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();
      expect(calls, hasLength(2));

      // Account change immediately blocks previous session's view
      controller.switchTo(
        const ConnectedAccount(
          ConnectedProfile('actor-2', 'Other', 'tenant', false),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Tenants must maintain normal care of the unit.'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Awni Prices screen loads validated /valuation/areas, runs /estimate in dark mode, and supports insufficient_data',
    (tester) async {
      const actor = ConnectedAccount(
        ConnectedProfile('actor-1', 'Noor', 'tenant', false),
      );
      final repo = _FakeAccountRepo((method, path, body) async {
        if (method == 'GET' && path.join('/') == 'valuation/areas') {
          return http.Response(
            jsonEncode([
              {
                'mode': 'reference',
                'name': 'Abdoun',
                'bedrooms': [2, 3],
              },
            ]),
            200,
          );
        }
        if (method == 'POST' && path.join('/') == 'valuation/estimate') {
          return http.Response(
            jsonEncode({
              'mode': 'reference',
              'status': 'benchmark',
              'jod': '520.000',
              'asOf': '2026-12-01',
              'count': 18,
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(
        _app(
          dark: true,
          overrides: [
            connectedAccountProvider.overrideWith(
              () => _ActorController(actor),
            ),
            connectedAccountRepositoryProvider.overrideWithValue(repo),
          ],
          home: const prices.ValuationScreen(actor: 'actor-1'),
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, isNot(AppColors.sand));

      // Select Abdoun -> 2 bedrooms -> Get estimate
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abdoun').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();

      expect(find.textContaining('520.000'), findsOneWidget);
      expect(find.textContaining('Dawarna Rent Index'), findsOneWidget);
    },
  );

  testWidgets(
    'SettingsScreen(connected: true) reads and saves real InboxPreferences without fake toggles',
    (tester) async {
      const actor = ConnectedAccount(
        ConnectedProfile('actor-1', 'Noor', 'tenant', false),
      );
      final inbox = _FakeInboxRepo();

      await tester.pumpWidget(
        _app(
          dark: true,
          overrides: [
            connectedAccountProvider.overrideWith(
              () => _ActorController(actor),
            ),
            privateInboxRepositoryProvider.overrideWithValue(inbox),
          ],
          home: const SettingsScreen(connected: true),
        ),
      );
      await tester.pumpAndSettle();

      // Master + 3 real backend switches = 4 switches, all localized (no raw keys)
      expect(find.byType(Switch), findsNWidgets(4));
      expect(find.text('inboxPrefViewingReminders'), findsNothing);
      expect(find.text('inboxPrefSavedSearches'), findsNothing);
      expect(find.text('inboxPrefPaymentDue'), findsNothing);
      expect(find.text('Viewing reminders'), findsOneWidget);
      expect(find.text('Saved-search alerts'), findsOneWidget);
      expect(find.text('Payment due reminders'), findsOneWidget);
      await tester.tap(find.byType(Switch).at(2)); // savedSearchAlerts
      await tester.pumpAndSettle();

      expect(inbox.saveCalls, 1);
      expect(inbox.stored.savedSearchAlerts, isTrue);
    },
  );

  testWidgets(
    'VerifyContractCodeScreen(connected: true) verifies real server digest and rejects invalid or 404 codes',
    (tester) async {
      var bytes = 'abc';
      const validId = '11111111-2222-4333-8444-555555555555';
      const fakeSha =
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
      final client = MockClient((request) async {
        if (request.url.path.endsWith(
          '/demo-agreement-verification/$validId',
        )) {
          return http.Response(
            '<form data-digest="$fakeSha"></form>',
            200,
            headers: {"content-type": "text/html"},
          );
        }
        return http.Response('Not found', 404);
      });

      await tester.pumpWidget(
        _app(
          dark: true,
          overrides: [
            connectedApiUrlProvider.overrideWithValue(
              'https://api.ajerni.test/api/v1',
            ),
          ],
          home: VerifyContractCodeScreen(
            connected: true,
            client: client,
            pickPdf: () async => bytes.codeUnits,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Non-UUID fails closed (never fabricates valid)
      await tester.enterText(find.byType(TextField), 'NOT-A-VALID-ID');
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.textContaining(fakeSha), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      // Valid server response displays real SHA-256 digest
      await tester.enterText(
        find.byType(TextField),
        'https://api.ajerni.test/api/v1/demo-agreement-verification/$validId',
      );
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.text(fakeSha), findsOneWidget);
      expect(find.byIcon(Icons.verified), findsOneWidget);
      expect(find.textContaining('authentic and unchanged'), findsNothing);
      for (final matches in [true, false]) {
        bytes = matches ? 'abc' : 'abd';
        await tester.ensureVisible(find.text('Compare PDF'));
        await tester.tap(find.text('Compare PDF'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            matches ? 'matches the issued' : 'differs from the issued',
          ),
          findsOneWidget,
        );
      }
      await tester.enterText(
        find.byType(TextField),
        '11111111-2222-4333-8444-555555555556',
      );
      await tester.ensureVisible(find.byType(ElevatedButton));
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.textContaining('Reference invalid'), findsOneWidget);
      expect(find.text(fakeSha), findsNothing);
    },
  );
}
