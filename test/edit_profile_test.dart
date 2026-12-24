import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/features/profile/edit_profile_screen.dart';
import 'package:ajerni_app/src/features/profile/jordan_mobile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Jordanian numbers are understood however they are written', () {
    for (final raw in [
      '0791234567',
      '079-123 4567',
      '+962791234567',
      '00962 79 123 4567',
      '962791234567',
      '٠٧٩١٢٣٤٥٦٧',
      '791234567',
      '+9620791234567',
    ]) {
      expect(isJordanMobile(raw), isTrue, reason: raw);
      expect(internationalMobile(raw), '+962791234567', reason: raw);
      expect(formatJordanMobile(raw), '0791 234 567', reason: raw);
    }
    for (final raw in ['', '0761234567', '079123456', '07912345678', '065551234', 'abc']) {
      expect(isJordanMobile(raw), isFalse, reason: raw);
    }
    expect(internationalMobile(''), '');
  });

  test('typing and editing keep the cursor in place', () {
    const formatter = JordanMobileFormatter();
    var value = TextEditingValue.empty;
    for (final key in '+962791234567'.split('')) {
      value = formatter.formatEditUpdate(
        value,
        TextEditingValue(
          text: value.text + key,
          selection: TextSelection.collapsed(offset: value.text.length + 1),
        ),
      );
    }
    expect(value.text, '0791 234 567');

    // Delete the 2 in the middle: the cursor stays before the 3.
    value = formatter.formatEditUpdate(
      value,
      const TextEditingValue(text: '0791 34 567', selection: TextSelection.collapsed(offset: 5)),
    );
    expect(value.text, '0791 345 67');
    expect(value.selection.baseOffset, 5);
  });

  Future<ProviderContainer> open(WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (c, s) => TextButton(onPressed: () => c.push('/edit'), child: const Text('open')),
        ),
        GoRoute(path: '/edit', builder: (c, s) => const EditProfileScreen()),
      ],
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(authControllerProvider.notifier).continueAsRole(UserRole.tenant);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.build(const Locale('en')),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return container;
  }

  Finder field(String label) => find.widgetWithText(TextField, label);
  bool canSave(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Save changes')).onPressed != null;

  testWidgets('Save wakes up only for a valid change, then stores it', (tester) async {
    final container = await open(tester);
    expect(canSave(tester), isFalse);

    await tester.enterText(field('Full name'), ' ');
    await tester.pump();
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(canSave(tester), isFalse);

    await tester.enterText(field('Full name'), 'Layla Haddad Nasser');
    await tester.enterText(field('Phone number'), '0791234567');
    await tester.pump();
    expect(canSave(tester), isTrue);

    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.byType(EditProfileScreen), findsNothing);
    final user = container.read(authControllerProvider);
    expect((user.name, user.initials, user.phone), ('Layla Haddad Nasser', 'LN', '0791 234 567'));
  });

  testWidgets('leaving with edits asks first; leaving without edits does not', (tester) async {
    await open(tester);
    await tester.enterText(field('Full name'), 'Someone Else');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Someone Else'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(EditProfileScreen), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.byType(EditProfileScreen), findsNothing);
  });

  testWidgets('the page closes after saving in the real app', (tester) async {
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AjerniApp()));
    await tester.pump(const Duration(seconds: 1));
    await container.read(authControllerProvider.notifier).continueAsRole(UserRole.tenant);
    final router = container.read(routerProvider)..go('/profile');
    await settle();
    router.push('/edit-profile');
    await settle();

    await tester.enterText(field('Full name'), 'Layla Nasser');
    await tester.pump();
    await tester.tap(find.text('Save changes'));
    await settle();
    expect(find.byType(EditProfileScreen), findsNothing);
    expect(find.text('Layla Nasser'), findsOneWidget);
  });
}
