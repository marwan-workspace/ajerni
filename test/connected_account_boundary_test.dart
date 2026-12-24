import 'dart:async';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/listing/public_listing_card.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Accounts extends Fake implements ConnectedAccountRepository {
  @override
  Future<ConnectedProfile> signIn(String email, String password) async {
    if (password == 'wrong') throw const ConnectedApiException(401);
    return ConnectedProfile(email, 'Synthetic user', 'tenant', false);
  }

  @override
  Future<PublicListingPage> favorites({String? cursor}) async =>
      const PublicListingPage([], null);

  bool fail = false;
  Completer<void>? wait;
  final writes = <String>[];

  @override
  Future<void> setFavorite(String listingId, {required bool saved}) async {
    writes.add(listingId);
    if (fail) throw const ConnectedApiException(503);
    await wait?.future;
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('the listing heart shows a save confirmed in this session', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
      ],
    );
    addTearDown(container.dispose);
    final actor = container.read(connectedAccountProvider.notifier);
    await actor.signIn('first', 'fixture');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: Scaffold(body: ListingSaveAction(listingId: 'unit')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Save listing'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    await actor.setFavorite('unit', saved: true);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Listing saved'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    await actor.setFavorite('unit', saved: false);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Save listing'), findsOneWidget);
  });

  testWidgets(
    'a confirmed save survives reopening, clears on removal and never crosses sessions',
    (tester) async {
      final repository = _Accounts();
      final container = ProviderContainer(
        overrides: [
          connectedAccountRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final actor = container.read(connectedAccountProvider.notifier);
      await actor.signIn('first', 'fixture');
      Future<void> render(String id) async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              localizationsDelegates: const [AppLocalizations.delegate],
              home: Scaffold(body: ConnectedSaveListingButton(listingId: id)),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await render('unit');
      final save = find.text('Save listing');
      repository.fail = true;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(save, findsOneWidget);
      repository.fail = false;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(save, findsNothing);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(repository.writes, ['unit', 'unit']);
      await render('different');
      expect(save, findsOneWidget);
      await render('unit');
      expect(save, findsNothing);
      await actor.setFavorite('unit', saved: false);
      await tester.pumpAndSettle();
      expect(save, findsOneWidget);
      await actor.setFavorite('unit', saved: true);
      await tester.pumpAndSettle();
      expect(save, findsNothing);
      // Another device removed the item. The next complete read is authoritative.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.build(const Locale('en')),
            localizationsDelegates: const [AppLocalizations.delegate],
            home: const ConnectedFavoritesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No saved listings yet'), findsOneWidget);
      await render('unit');
      expect(save, findsOneWidget);
      await actor.setFavorite('unit', saved: true);
      await tester.pumpAndSettle();
      expect(save, findsNothing);
      await actor.signOut();
      await actor.signIn('next', 'fixture');
      await tester.pumpAndSettle();
      expect(save, findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsNothing);
    },
  );

  testWidgets('a late save cannot announce success or error to the next user', (
    tester,
  ) async {
    final repository = _Accounts()..wait = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        connectedAccountRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final actor = container.read(connectedAccountProvider.notifier);
    await actor.signIn('first', 'fixture');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: Scaffold(body: ConnectedSaveListingButton(listingId: 'unit')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save listing'));
    await tester.pump();
    await tester.tap(find.text('Save listing'));
    expect(repository.writes, ['unit']);
    await actor.signOut();
    await actor.signIn('next', 'fixture');
    repository.wait!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Save listing'), findsOneWidget);
  });

  testWidgets('signing out clears the previous email on a shared phone', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
          connectedSessionRestoreProvider.overrideWith((ref) async {}),
        ],
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: ConnectedAccountScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'first@example.test');
    await tester.enterText(fields.at(1), 'wrong');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(fields.first).controller!.text,
      'first@example.test',
    );
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
    await tester.enterText(fields.at(1), 'fixture');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic user'), findsOneWidget);
    final signOut = find.text('Sign out');
    await tester.scrollUntilVisible(signOut, 300);
    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.first).controller!.text, isEmpty);
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
  });

  for (final unauthorized in [false, true]) {
    test('previous actor response cannot reach or clear the next account '
        '(unauthorized = $unauthorized)', () async {
      final container = ProviderContainer(
        overrides: [
          connectedAccountRepositoryProvider.overrideWithValue(_Accounts()),
        ],
      );
      addTearDown(container.dispose);
      final account = container.read(connectedAccountProvider.notifier);
      await account.signIn('first@example.test', 'fixture');
      final waiting = Completer<String>();
      final request = account.runAuthenticated(() => waiting.future);
      await account.signOut();
      await account.signIn('second@example.test', 'fixture');
      final result = expectLater(
        request,
        throwsA(
          isA<ConnectedApiException>().having((e) => e.status, 'status', 401),
        ),
      );
      if (unauthorized) {
        waiting.completeError(const ConnectedApiException(401));
      } else {
        waiting.complete('previous actor details');
      }
      await result;
      expect(
        container.read(connectedAccountProvider)?.profile?.id,
        'second@example.test',
      );
      expect(await account.runAuthenticated(() async => 'second'), 'second');
    });
  }
}
