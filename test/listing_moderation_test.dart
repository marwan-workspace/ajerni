import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/listing_moderation_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/moderation/listing_moderation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

class _StaffAccount extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('reviewer', 'Fixture reviewer', 'tenant', false),
  );

  @override
  Future<void> signOut() async => state = null;

  void switchToOtherAccount() {
    state = const ConnectedAccount(
      ConnectedProfile('other', 'Unrelated account', 'tenant', false),
    );
  }

  void signBackIn() => state = build();
}

class _Cases extends ListingModerationRepository {
  _Cases({required this.allowed})
    : super(
        ConnectedAccountRepository(
          ConnectedApi(
            'https://api.example.test',
            MockClient(
              (_) async => throw StateError('Unexpected network request'),
            ),
          ),
          ConnectedApi(
            'https://auth.example.test',
            MockClient(
              (_) async => throw StateError('Unexpected network request'),
            ),
          ),
          'sb_publishable_fixture',
        ),
      );

  final bool allowed;
  int signalReads = 0;

  @override
  Future<List<FalseListingSignal>> falseListingSignals() async {
    if (++signalReads > 1) throw const ConnectedApiException(403);
    return [
      FalseListingSignal.fromJson({
        'first': {'id': 'first', 'title': 'First rental', 'city': 'Amman'},
        'second': {'id': 'second', 'title': 'Second rental', 'city': 'Irbid'},
      }),
    ];
  }

  final decisions = <(ModerationQueue, String, String, String)>[];

  @override
  Future<bool> hasAccess() async => allowed;

  @override
  Future<({List<ModerationItem> items, String? nextCursor})> list(
    ModerationQueue queue,
    String status, {
    String? cursor,
  }) async => (
    items: [
      if (queue == ModerationQueue.appeals)
        ModerationItem.fromJson({
          'reportId': 'appeal',
          'propertyId': 'd12ca0fd-39b3-484b-b293-a8d6f9f2c5f7',
          'reportReason': 'other',
          'reportDetails': 'The listing description has changed.',
          'grounds': '٢. يرجى مراجعة الصور.',
          'dismissalRationale': 'No discrepancy found.',
          'status': status,
          'createdAt': '2026-12-08T08:00:00Z',
        }, queue),
      if (decisions.length < 2 && queue == ModerationQueue.reports)
        ModerationItem.fromJson({
          'id': 'report',
          'propertyId': 'listing',
          'reason': 'other',
          'details': 'Private fixture details',
          'status': status,
          'createdAt': '2026-12-08T08:00:00Z',
        }, queue),
    ],
    nextCursor: null,
  );

  @override
  Future<void> decide(
    ModerationQueue queue,
    String id,
    String decision,
    String rationale,
  ) async {
    decisions.add((queue, id, decision, rationale));
    if (decisions.length == 1) throw const ConnectedApiException(503);
  }
}

void main() {
  Future<void> show(WidgetTester tester, _Cases repository) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedAccountProvider.overrideWith(_StaffAccount.new),
          listingModerationRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: AppTheme.build(const Locale('en')),
          localizationsDelegates: const [AppLocalizations.delegate],
          home: const Scaffold(body: ListingModerationTile()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('appeal separates evidence and decision fields above keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester, _Cases(allowed: true));
    for (final label in ['Listing moderation', 'Appeals', 'Other']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(
      tester.widget<Text>(find.text('٢. يرجى مراجعة الصور.')).textDirection,
      TextDirection.rtl,
    );
    expect(
      tester.widget<Text>(find.text('No discrepancy found.')).textDirection,
      TextDirection.ltr,
    );
    final decision = find.byType(DropdownButtonFormField<String>);
    final reason = find.byType(TextFormField);
    expect(
      tester.getTopLeft(decision).dy -
          tester.getBottomLeft(find.text('No discrepancy found.')).dy,
      greaterThanOrEqualTo(20),
    );
    expect(
      tester.getTopLeft(reason).dy - tester.getBottomLeft(decision).dy,
      greaterThanOrEqualTo(16),
    );
    await tester.enterText(reason, 'تمت المراجعة.');
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).textDirection,
      TextDirection.rtl,
    );
    await tester.enterText(reason, 'Review complete');
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).textDirection,
      TextDirection.ltr,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 310);
    await tester.pumpAndSettle();
    await tester.ensureVisible(reason);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('Record decision')).dy,
      lessThan(490),
    );
    expect(find.text('Review complete'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the entry only for a server-assigned reviewer', (
    tester,
  ) async {
    await show(tester, _Cases(allowed: false));
    expect(find.text('Listing moderation'), findsNothing);
  });

  testWidgets(
    'sign-out hides open private details even after the queue is disposed',
    (tester) async {
      final repository = _Cases(allowed: true);
      await show(tester, repository);
      await tester.tap(find.text('Listing moderation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      expect(find.text('Private fixture details'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AlertDialog)),
        listen: false,
      );
      await container.read(connectedAccountProvider.notifier).signOut();
      await tester.pumpAndSettle();
      // A new login rebuilds the dialog after the underlying list has unmounted.
      final account = container.read(connectedAccountProvider.notifier);
      (account as _StaffAccount).switchToOtherAccount();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Private fixture details'), findsNothing);
      expect(find.text('Record decision'), findsNothing);
      expect(repository.decisions, isEmpty);
    },
  );

  testWidgets(
    'a returning reviewer must regain access before seeing previous signals',
    (tester) async {
      final repository = _Cases(allowed: true);
      await show(tester, repository);
      await tester.tap(find.text('Listing moderation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('False Listings Detection'));
      await tester.pumpAndSettle();
      expect(find.text('First rental'), findsOneWidget);
      expect(find.byTooltip('Refresh queue'), findsOneWidget);
      final account =
          ProviderScope.containerOf(
                tester.element(find.text('First rental')),
                listen: false,
              ).read(connectedAccountProvider.notifier)
              as _StaffAccount;
      await account.signOut();
      await tester.pumpAndSettle();
      expect(find.text('First rental'), findsNothing);
      account.signBackIn();
      await tester.pumpAndSettle();
      expect(repository.signalReads, 2);
      expect(find.text('First rental'), findsNothing);
      expect(find.text('Listing signals could not load.'), findsOneWidget);
    },
  );

  testWidgets('staff can retry an identical decision and refresh the queue', (
    tester,
  ) async {
    final repository = _Cases(allowed: true);
    await show(tester, repository);
    await tester.tap(find.text('Listing moderation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    expect(find.text('Private fixture details'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escalated').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      '  Requires a second look.  ',
    );
    await tester.tap(find.text('Record decision'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry decision'));
    await tester.pumpAndSettle();
    expect(
      repository.decisions,
      List.filled(2, (
        ModerationQueue.reports,
        'report',
        'escalated',
        'Requires a second look.',
      )),
    );
    expect(find.text('Private fixture details'), findsNothing);
    expect(find.text('There are no cases with this status.'), findsOneWidget);
  });
}
