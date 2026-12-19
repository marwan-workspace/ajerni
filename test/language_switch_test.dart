// Tapping the language switch on the welcome screen flips the UI to Arabic
// and back, and the choice is written to SharedPreferences so it is
// remembered (handoff section 17).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Language switch toggles locale and persists it', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [fixtureModeProvider.overrideWithValue(true)], child: const AjerniApp()));
    await tester.pumpAndSettle();

    // Starts in English.
    expect(find.text('Continue as a tenant'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    // Now in Arabic: the switch label flips to English, and Arabic copy shows.
    expect(find.text('English'), findsOneWidget);
    expect(find.text('المتابعة كمستأجر'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ajerni_locale'), 'ar');

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Continue as a tenant'), findsOneWidget);
    expect(prefs.getString('ajerni_locale'), 'en');
  });
}
