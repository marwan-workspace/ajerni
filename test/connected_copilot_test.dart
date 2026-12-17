import 'dart:async';
import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/auth/rental_law_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _Account extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('one', 'Synthetic', 'renter', false),
  );
  void switchAccount() => state = const ConnectedAccount(
    ConnectedProfile('two', 'Synthetic', 'renter', false),
  );
}

class _Responses extends Fake implements ConnectedAccountRepository {
  _Responses(this.respond);
  final Future<http.Response> Function() respond;
  @override
  Future<http.Response> sendAuthenticated(
    String method,
    List<String> path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? commandKey,
  }) => respond();
}

http.Response _reply({
  String url = 'https://www.mol.gov.jo/example.pdf#page=151',
}) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'status': 'matched',
      'mode': 'gemini-ranked',
      'notice': 'General information only.',
      'sources': [
        {
          'reference': 'Article 695',
          'summary': 'Synthetic summary',
          'url': url,
        },
      ],
    }),
  ),
  200,
  headers: {'content-type': 'application/json'},
);

Future<_Account> _mount(
  WidgetTester tester,
  Future<http.Response> Function() respond, {
  bool arabic = false,
}) async {
  final account = _Account();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        connectedAccountProvider.overrideWith(() => account),
        connectedAccountRepositoryProvider.overrideWithValue(
          _Responses(respond),
        ),
      ],
      child: MaterialApp(
        locale: Locale(arabic ? 'ar' : 'en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: const RentalLawScreen(actor: 'one'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return account;
}

Future<void> _ask(WidgetTester tester) async {
  final field = find.byType(TextField);
  await tester.ensureVisible(field.first);
  await tester.enterText(field.first, 'Who handles routine rental repairs?');
  await tester.pumpAndSettle();
  final button = find.byType(FilledButton);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

void main() {
  testWidgets('Rejects misleading citations and retries the same question', (
    tester,
  ) async {
    int attempts = 0;
    await _mount(
      tester,
      () async => attempts++ == 0
          ? _reply(
              url: 'https://other.test@www.mol.gov.jo/example.pdf#page=151',
            )
          : _reply(),
    );
    await _ask(tester);
    await tester.pumpAndSettle();
    expect(find.text('Synthetic summary'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Article 695'), findsOneWidget);
    expect(find.text('www.mol.gov.jo'), findsOneWidget);
    expect(find.textContaining('Gemini'), findsNothing);
    expect(attempts, 2);
  });
  testWidgets('A late result is discarded when the session changes', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final actor = await _mount(tester, () => pending.future);
    await _ask(tester);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    actor.switchAccount();
    await tester.pump();
    pending.complete(_reply());
    await tester.pumpAndSettle();
    expect(find.text('Synthetic summary'), findsNothing);
    expect(find.text('Who handles routine rental repairs?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Arabic at 200% keeps English citations left-to-right', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _mount(tester, () async => _reply(), arabic: true);
    await _ask(tester);
    await tester.pumpAndSettle();
    final summary = find.text('Synthetic summary');
    await tester.ensureVisible(summary);
    expect(Directionality.of(tester.element(summary)), TextDirection.ltr);
    expect(tester.takeException(), isNull);
  });
}
