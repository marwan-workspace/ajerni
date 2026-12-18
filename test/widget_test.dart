// Smoke test for the welcome -> login flow: the welcome screen shows the
// tenant/owner continue buttons, and picking one opens the clean login
// screen with its identifier/password fields, Log in and optional debug admin link.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';
import 'package:ajerni_app/src/data/mock/dev_admin_credentials.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Welcome screen shows continue buttons; picking one opens the login form', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [fixtureModeProvider.overrideWithValue(true)], child: const AjerniApp()));
    await tester.pumpAndSettle();

    expect(find.text('Continue as a tenant'), findsOneWidget);
    expect(find.text('Continue as an owner'), findsOneWidget);

    await tester.tap(find.text('Continue as a tenant'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Sign up'), findsOneWidget);
    expect(
      find.text('Admin sign in'),
      kDevAdminEnabled ? findsOneWidget : findsNothing,
    );
  });
}
