import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/ajerni_logo.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _RejectSignIn extends Fake implements ConnectedAccountRepository {
  int attempts = 0;
  @override
  Future<ConnectedProfile> signIn(String email, String password) async {
    attempts++;
    throw const ConnectedApiException(401);
  }
}

void main() {
  for (final ar in [false, true]) {
    testWidgets(
      'protects visible credentials on focus, lifecycle and keyboard submission, Arabic $ar',
      (tester) async {
        final auth = _RejectSignIn();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 700);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final locale = Locale(ar ? 'ar' : 'en');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountRepositoryProvider.overrideWithValue(auth),
              connectedSessionRestoreProvider.overrideWith((ref) async {}),
            ],
            child: MaterialApp(
              locale: locale,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ar ? AppTheme.dark(locale) : AppTheme.build(locale),
              home: const ConnectedAccountScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final email = find.byType(TextField).first;
        final password = find.byType(TextField).at(1);
        final show = find.byTooltip(ar ? 'إظهار كلمة المرور' : 'Show password');
        final hide = find.byTooltip(ar ? 'إخفاء كلمة المرور' : 'Hide password');
        TextField field() => tester.widget<TextField>(password);
        expect(find.byType(AjerniLogo), findsOneWidget);
        expect(field().obscureText, isTrue);
        expect(field().autofillHints, contains(AutofillHints.password));
        expect(
          tester.widget<TextField>(email).autofillHints,
          contains(AutofillHints.username),
        );
        await tester.enterText(email, 'person@example.test');
        await tester.enterText(password, 'synthetic');
        await tester.tap(show);
        await tester.pumpAndSettle();
        expect(hide, findsOneWidget);
        expect(field().obscureText, isFalse);
        await tester.tap(email);
        await tester.pumpAndSettle();
        expect(field().obscureText, isTrue);
        await tester.tap(password);
        await tester.tap(show);
        await tester.pumpAndSettle();
        expect(field().obscureText, isFalse);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pumpAndSettle();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(field().obscureText, isTrue);
        await tester.tap(password);
        await tester.tap(show);
        await tester.pumpAndSettle();
        expect(field().obscureText, isFalse);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(auth.attempts, 1);
        expect(field().obscureText, isTrue);
        expect(field().controller!.text, isEmpty);
        expect(
          tester.widget<TextField>(email).controller!.text,
          'person@example.test',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
