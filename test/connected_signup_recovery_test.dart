import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/email_codes_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'sb_publishable_fixture';
const _email = 'fixture@example.test';

Future<void> _open(
  WidgetTester tester,
  MockClient client, {
  bool ar = false,
  bool recover = false,
}) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({'ajerni_locale': ar ? 'ar' : 'en'});
  const url = 'https://api.ajerni.test/api/v1';
  const authUrl = 'https://auth.ajerni.test';
  final api = ConnectedApi(
    url,
    MockClient(
      (_) async => http.Response('{"items":[],"nextCursor":null}', 200),
    ),
  );
  final auth = ConnectedApi(authUrl, client);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        connectedApiUrlProvider.overrideWithValue(url),
        connectedAuthConfigProvider.overrideWithValue(
          const ConnectedAuthConfig(authUrl, _key),
        ),
        publicListingsRepositoryProvider.overrideWithValue(
          PublicListingsRepository(api),
        ),
        connectedAccountRepositoryProvider.overrideWithValue(
          ConnectedAccountRepository(api, auth, _key),
        ),
        connectedEmailCodesProvider.overrideWithValue(true),
        emailCodesRepositoryProvider.overrideWithValue(
          EmailCodesRepository(auth, _key),
        ),
      ],
      child: const AjerniApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const ValueKey('browse-as-guest')));
  await tester.tap(find.byKey(const ValueKey('browse-as-guest')));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip(ar ? 'الحساب' : 'Account'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, _email);
  await tester.tap(
    find.text(
      recover
          ? 'Forgot password'
          : ar
          ? 'إنشاء حساب'
          : 'Create account',
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final ar in [false, true]) {
    testWidgets('demo registration notice and fresh email choice, ar=$ar', (
      tester,
    ) async {
      final requests = <http.Request>[];
      await _open(
        tester,
        MockClient((r) async {
          requests.add(r);
          return http.Response('{}', 200);
        }),
        ar: ar,
      );
      final submit = find.byType(FilledButton);
      final resume = find.text(ar ? 'لدي رمز بالفعل' : 'I already have a code');
      final fields = find.byType(TextField);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(
                TextButton,
                ar ? 'لدي رمز بالفعل' : 'I already have a code',
              ),
            )
            .onPressed,
        isNull,
      );
      expect(requests, isEmpty);
      final notice = find.byType(Checkbox);
      await tester.tap(notice);
      await tester.pumpAndSettle();
      await tester.enterText(fields.at(1), 'SyntheticPassword90');
      await tester.enterText(fields.at(2), 'MismatchedPassword1');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      await tester.enterText(fields.at(2), 'SyntheticPassword90');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(requests.single.url.path, '/auth/v1/signup');
      expect(jsonDecode(requests.single.body), {
        'email': _email,
        'password': 'SyntheticPassword90',
      });
      expect(notice, findsNothing);
      await tester.tap(
        find.text(ar ? 'تغيير البريد الإلكتروني' : 'Change email'),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(notice).value, isFalse);
      expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
      expect(tester.widget<TextField>(fields.at(2)).controller!.text, isEmpty);
      await tester.tap(notice);
      await tester.pumpAndSettle();
      await tester.ensureVisible(resume);
      await tester.tap(resume);
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
      expect(requests, hasLength(1));
    });
  }

  for (final lost in [false, true]) {
    testWidgets(
      lost
          ? 'lost password response after verification suggests sign-in first'
          : 'password rejected after code verification needs a new code',
      (tester) async {
        final calls = <String>[];
        await _open(
          tester,
          MockClient((request) async {
            final action = request.url.pathSegments.last;
            calls.add(action);
            switch (action) {
              case 'recover':
                return http.Response('{}', 200);
              case 'verify':
                expect(jsonDecode(request.body)['token'], '123456');
                return http.Response('{"access_token":"temporary"}', 200);
              case 'user':
                if (lost) throw http.ClientException('response lost');
                return http.Response('{}', 422);
              case 'logout':
                expect(request.url.queryParameters['scope'], 'local');
                return http.Response('', 204);
              default:
                fail('Unexpected request');
            }
          }),
          recover: true,
        );
        expect(find.byType(Checkbox), findsNothing);
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(1), '123456');
        await tester.enterText(fields.at(2), 'short');
        await tester.enterText(fields.at(3), 'short');
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(calls, [
          'recover',
        ], reason: 'Do not spend an OTP on a short password');
        expect(
          find.text('Use at least 8 characters for your password.'),
          findsOneWidget,
        );
        await tester.enterText(
          fields.at(1),
          '\u0661\u0662\u0663\u0664\u0665\u0666',
        );
        await tester.enterText(fields.at(2), 'LongEnough!42');
        await tester.enterText(fields.at(3), 'LongEnough!42');
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(calls, ['recover', 'verify', 'user', 'logout']);
        expect(fields, findsOneWidget);
        expect(tester.widget<TextField>(fields).controller!.text, _email);
        expect(find.textContaining('new code'), findsOneWidget);
        expect(
          find.textContaining(lost ? 'Try signing in' : 'was rejected'),
          findsOneWidget,
        );
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(calls.last, 'recover');
        expect(
          tester.widget<TextField>(fields.at(1)).controller!.text,
          isEmpty,
        );
        expect(
          tester.widget<TextField>(fields.at(2)).controller!.text,
          isEmpty,
        );
        expect(
          tester.widget<TextField>(fields.at(3)).controller!.text,
          isEmpty,
        );
      },
    );
  }
}
