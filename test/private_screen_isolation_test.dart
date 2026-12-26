import 'dart:async';
import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/features/copilot/copilot_bubble.dart';
import 'package:ajerni_app/src/features/listing/connected_listing_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _Accounts extends Fake implements ConnectedAccountRepository {
  final calls = <Map<String, Object?>>[];
  final replies = <Future<http.Response>>[];
  @override
  Future<ConnectedProfile> signIn(String email, String password) async =>
      ConnectedProfile(email, 'Owner', 'lessor', true);
  @override
  Future<http.Response> sendAuthenticated(
    String method,
    List<String> path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? commandKey,
  }) async {
    expect(path, ['legal-copilot', 'ask']);
    expect(method, 'POST');
    calls.add(body!);
    return replies.removeAt(0);
  }
}

Future<AuthController> _open(
  WidgetTester tester,
  _Accounts accounts,
  Widget screen,
) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(600, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      connectedAccountsEnabledProvider.overrideWithValue(true),
      connectedAccountRepositoryProvider.overrideWithValue(accounts),
    ],
  );
  addTearDown(container.dispose);
  final auth = container.read(authControllerProvider.notifier);
  await auth.signIn('first', 'synthetic', role: UserRole.owner);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.build(const Locale('en')),
        localizationsDelegates: const [AppLocalizations.delegate],
        home: Scaffold(body: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

http.Response _reply({
  String status = 'matched',
  String url = 'https://www.mol.gov.jo/fixture.pdf#page=7',
}) => http.Response(
  jsonEncode({
    'status': status,
    'mode': 'local',
    'notice': 'Fixture notice',
    'sources': [
      {
        'reference': 'Fixture article',
        'summary': 'Fixture passage',
        'url': url,
      },
    ],
  }),
  200,
);

Future<void> _ask(WidgetTester tester, String question) async {
  await tester.enterText(find.byType(TextField), question);
  await tester.testTextInput.receiveAction(TextInputAction.send);
  await tester.pump();
}

void main() {
  testWidgets('switching owners removes an unsaved draft and private address', (
    tester,
  ) async {
    final accounts = _Accounts();
    final auth = await _open(
      tester,
      accounts,
      const ConnectedListingEditorScreen(),
    );
    await tester.enterText(find.byType(TextField).first, 'Unpublished home');
    await tester.enterText(find.byType(TextField).at(2), 'Private address');
    expect(find.text('Private address'), findsOneWidget);
    await auth.signIn('second', 'synthetic', role: UserRole.owner);
    await tester.pumpAndSettle();
    expect(find.text('Private address'), findsNothing);
    expect(find.text('Unpublished home'), findsNothing);
    expect(accounts.calls, isEmpty);
  });

  testWidgets(
    'Copilot labels replies, refuses without citations, and rejects lookalike source hosts',
    (tester) async {
      final accounts = _Accounts()
        ..replies.addAll([
          Future.value(_reply()),
          Future.value(_reply(status: 'unsupported')),
          Future.value(
            _reply(
              url: 'https://www.mol.gov.jo.example.test/fixture.pdf#page=7',
            ),
          ),
        ]);
      await _open(tester, accounts, const CopilotChat());
      final context = tester.element(find.byType(CopilotChat));
      await _ask(tester, 'Who handles repairs?');
      await tester.pumpAndSettle();
      expect(find.text('Fixture article'), findsOneWidget);
      expect(find.text('www.mol.gov.jo'), findsOneWidget);
      await _ask(tester, 'ما هو الطقس؟');
      await tester.pumpAndSettle();
      expect(find.text(context.t('rentalLawRefuse')), findsOneWidget);
      expect(find.text('Fixture article'), findsOneWidget);
      await _ask(tester, 'When is handover?');
      await tester.pumpAndSettle();
      expect(find.text(context.t('rentalLawError')), findsOneWidget);
      expect(find.text('www.mol.gov.jo.example.test'), findsNothing);
      expect(accounts.calls.map((e) => e['language']), ['en', 'ar', 'en']);
    },
  );

  testWidgets(
    'an account change clears Copilot history and drops late replies',
    (tester) async {
      final waiting = Completer<http.Response>();
      final accounts = _Accounts()
        ..replies.addAll([Future.value(_reply()), waiting.future]);
      final auth = await _open(tester, accounts, const CopilotChat());
      await _ask(tester, 'Who handles repairs?');
      await tester.pumpAndSettle();
      expect(find.text('Fixture article'), findsOneWidget);
      await _ask(tester, 'Private question');
      await auth.signIn('second', 'synthetic', role: UserRole.owner);
      await tester.pump();
      waiting.complete(_reply());
      await tester.pumpAndSettle();
      expect(find.text('Private question'), findsNothing);
      expect(find.text('Fixture article'), findsNothing);
      expect(find.text('Who handles repairs?'), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    },
  );
}
