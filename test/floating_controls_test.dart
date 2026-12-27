// The floating menu, action bar and Copilot bubble must stay readable on a
// narrow phone and must not sit on top of what someone is filling in.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/app_bottom_nav.dart';
import 'package:ajerni_app/src/core/widgets/app_shell.dart';
import 'package:ajerni_app/src/core/widgets/sticky_action_bar.dart';

import 'support/app_fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  Widget app(Widget body, {String language = 'en'}) => MaterialApp(
    theme: AppTheme.build(Locale(language)),
    locale: Locale(language),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: body),
  );

  for (final language in ['en', 'ar']) {
    testWidgets(
      'Menu labels keep their size on a 320 wide phone in $language',
      (tester) async {
        tester.view.physicalSize = const Size(320, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          app(
            Align(
              alignment: Alignment.bottomCenter,
              child: AppBottomNav(currentIndex: 0, onTap: (_) {}),
            ),
            language: language,
          ),
        );
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(AppBottomNav));
        for (final tab in AppBottomNav.tabs) {
          final label = find.text(context.t(tab.labelKey));
          // The drawn width against the laid-out width shows any shrinking.
          final scale =
              tester.getRect(label).width / tester.getSize(label).width;
          expect(scale, greaterThan(0.95), reason: tab.labelKey);
          final target = find.ancestor(
            of: label,
            matching: find.byType(InkWell),
          );
          expect(
            tester.getSize(target).width,
            greaterThanOrEqualTo(44),
            reason: tab.labelKey,
          );
        }
      },
    );
  }

  testWidgets(
    'Copilot steps aside while part of the Prices form is below the fold',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prices = AppBottomNav.tabs.indexOf(NavTab.valuation);
      Future<void> showForm(double height) async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: app(
              CopilotClearance(
                tab: prices,
                child: ListView(children: [SizedBox(height: height)]),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await showForm(200);
      expect(container.read(copilotCoversProvider(prices)), isFalse);
      // Choosing a neighborhood adds fields without any scrolling.
      await showForm(1500);
      expect(container.read(copilotCoversProvider(prices)), isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(container.read(copilotCoversProvider(prices)), isFalse);
    },
  );

  testWidgets('Copilot hides going down a list and returns going up', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: app(
          CopilotClearance(
            tab: 0,
            child: ListView(children: const [SizedBox(height: 4000)]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(copilotCoversProvider(0)), isFalse);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(container.read(copilotCoversProvider(0)), isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(container.read(copilotCoversProvider(0)), isFalse);
  });

  testWidgets(
    'The action bar clears system buttons without empty space inside',
    (tester) async {
      await tester.pumpWidget(
        app(
          const MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(bottom: 48)),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: StickyActionBar(
                child: SizedBox(key: ValueKey('actions'), height: 52),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gap =
          tester.getRect(find.byType(StickyActionBar)).bottom -
          tester.getRect(find.byKey(const ValueKey('actions'))).bottom;
      // 48 for the system buttons, then the bar's own padding and border.
      expect(gap, closeTo(48 + 16 + 1.2, 0.5));
    },
  );
}
