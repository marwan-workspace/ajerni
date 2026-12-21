import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/email_codes_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/auth/connected_email_codes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _StaticAccountController extends ConnectedAccountController {
  _StaticAccountController(this._initial);
  final ConnectedAccount? _initial;

  @override
  ConnectedAccount? build() => _initial;

  void replaceForTest(ConnectedAccount account) => state = account;
}

Widget _host(
  Widget child, {
  required Locale locale,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  ConnectedAccount? account,
}) => ProviderScope(
  overrides: [
    connectedApiUrlProvider.overrideWithValue('https://api.ajerni.test/api/v1'),
    connectedEmailCodesProvider.overrideWithValue(true),
    connectedSessionRestoreProvider.overrideWith((_) async {}),
    connectedAccountProvider.overrideWith(
      () => _StaticAccountController(account),
    ),
  ],
  child: MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: brightness == Brightness.dark
        ? AppTheme.dark(locale)
        : AppTheme.build(locale),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: child,
  ),
);

void main() {
  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final brightness in Brightness.values) {
      testWidgets('sign-in screen renders cleanly at 320px and 200% text '
          '(${locale.languageCode}, ${brightness.name})', (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _host(
            const ConnectedAccountScreen(),
            locale: locale,
            brightness: brightness,
            textScale: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final submit = find.byType(FilledButton).first;
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        await tester.tap(submit.hitTestable());
        await tester.pumpAndSettle();
        final error = find.byIcon(Icons.error_outline);
        await tester.scrollUntilVisible(
          error.hitTestable(),
          100,
          scrollable: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        );
        expect(error.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('signed-in hub isolates lessor shortcuts from tenant accounts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const tenant = ConnectedAccount(
      ConnectedProfile('tenant-1', 'Nadia Haddad', 'tenant', true),
    );
    await tester.pumpWidget(
      _host(
        const ConnectedAccountScreen(),
        locale: const Locale('en'),
        textScale: 2,
        account: tenant,
      ),
    );
    await tester.pump();
    expect(find.text('Nadia Haddad'), findsOneWidget);
    expect(find.text('My listings'), findsNothing);
    expect(tester.takeException(), isNull);

    const lessor = ConnectedAccount(
      ConnectedProfile('lessor-1', 'Tariq Mansour', 'lessor', true),
    );
    final viewContext = tester.element(find.byType(ConnectedAccountScreen));
    final controller =
        ProviderScope.containerOf(
              viewContext,
            ).read(connectedAccountProvider.notifier)
            as _StaticAccountController;
    controller.replaceForTest(lessor);
    await tester.pumpAndSettle();
    expect(find.text('Tariq Mansour'), findsOneWidget);
    final listings = find.text('My listings').hitTestable();
    await tester.scrollUntilVisible(listings, 100);
    expect(listings, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'email codes registration and recovery render at 320px and 200% text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final locale in const [Locale('en'), Locale('ar')]) {
        for (final recovery in const [false, true]) {
          await tester.pumpWidget(
            _host(
              ConnectedEmailCodesScreen(recovery: recovery),
              locale: locale,
              textScale: 2,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
