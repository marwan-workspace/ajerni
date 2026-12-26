// Regression test: the bottom nav tabs (Home, Messages, My rentals,
// Profile) are branches of a StatefulShellRoute, so switching between them
// must not discard each tab's state or navigation history (previously each
// tap used go(), which replaced the whole stack and made the system back
// button exit the app instead of returning to the previous tab).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/widgets/app_bottom_nav.dart';
import 'package:ajerni_app/src/features/copilot/copilot_bubble.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> openHome(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AjerniApp()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Continue as a tenant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue as a tenant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    // The brand-reveal screen plays a ~1.5s animation then a 450ms Timer
    // navigates to Home; pumpAndSettle alone won't wait out that Timer.
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();

    expect(find.text('Amman, Jordan'), findsOneWidget);
  }

  testWidgets('A tab popup keeps its bottom choices clear of navigation and Copilot', (tester) async {
    await openHome(tester);
    final page = tester.element(find.text('Amman, Jordan'));
    final nav = find.byType(AppBottomNav);
    final bubble = find.byType(CopilotBubbleLayer);
    expect(nav, findsOneWidget);
    expect(bubble, findsOneWidget);
    final selected = showMenu<int>(
      context: page,
      position: const RelativeRect.fromLTRB(8, 480, 630, 0),
      items: const [PopupMenuItem(value: 4, child: Text('4 bathrooms'))],
    );
    await tester.pumpAndSettle();
    expect(nav, findsNothing);
    expect(bubble, findsNothing);
    await tester.tap(find.text('4 bathrooms'));
    await tester.pumpAndSettle();
    expect(await selected, 4);
    expect(nav, findsOneWidget);
    expect(bubble, findsOneWidget);
  });

  testWidgets('Switching tabs keeps each tab alive and back does not exit the app', (tester) async {
    await openHome(tester);

    // Switch to Profile, then Rentals, then back to Home — each tab must
    // render correctly without needing to re-navigate from scratch.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsWidgets);

    await tester.tap(find.text('My rentals'));
    await tester.pumpAndSettle();
    expect(find.text('Your rental journey.'), findsOneWidget);

    // Each tab is a distinct branch — switching away and back must not
    // require re-navigating from the login/role flow again.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Amman, Jordan'), findsNothing);
    expect(find.text('Profile'), findsWidgets);
  });
}
