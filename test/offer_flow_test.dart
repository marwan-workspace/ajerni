// Walks the mock rental journey from Home through Details and Make an
// offer to the Owner screen, verifying the offer the tenant submitted is
// the one the owner sees (handoff section 4: offer / counter-offer flow).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Tenant can send an offer and the owner sees it', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [fixtureModeProvider.overrideWithValue(true)], child: const AjerniApp()));
    await tester.pumpAndSettle();

    // Continue as Tenant from the welcome screen, then log in.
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

    // Home screen shows listings; open the first one.
    expect(find.text('Amman, Jordan'), findsOneWidget);
    await tester.ensureVisible(find.text('Bright apartment in Jubeiha').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bright apartment in Jubeiha').first);
    await tester.pumpAndSettle();

    // Details screen.
    expect(find.text('Property details'), findsOneWidget);
    await tester.tap(find.text('Make an offer'));
    await tester.pumpAndSettle();

    // Make an offer screen; send the prefilled offer.
    expect(find.text('A home on your terms.'), findsOneWidget);
    await tester.tap(find.text('Send offer'));
    await tester.pumpAndSettle();

    // Owner screen shows the offer just submitted.
    expect(find.text('Someone wants your home.'), findsOneWidget);
    expect(find.textContaining('330 JOD', findRichText: true), findsOneWidget);
  });
}
