import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/auth/simulated_verification_screen.dart';
import 'package:ajerni_app/src/features/auth/demo_source_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _actor = 'fixture-actor';
const _listing = '7c0d04d5-586a-46e6-b3ba-4d76af662010';
const _caseId = '9a7e4cb4-f9b6-4b07-90a8-fab12ddec755';

class _FixtureAccount extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile(_actor, 'Synthetic staff', 'admin', false),
  );
}

http.Response _json(Map<String, Object?> data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json'},
);

Future<void> _mount(
  WidgetTester tester,
  Widget screen,
  http.Response Function(http.Request) respond, {
  Locale locale = const Locale('en'),
}) async {
  final api = MockClient((request) async {
    expect(request.headers['authorization'], 'Bearer fixture-access');
    if (request.url.path.endsWith('/profiles/me')) {
      return _json({
        'id': _actor,
        'full_name': 'Synthetic actor',
        'role': 'admin',
        'is_verified': false,
      });
    }
    return respond(request);
  });
  final auth = MockClient(
    (_) async => _json({
      'access_token': 'fixture-access',
      'refresh_token': 'fixture-refresh',
      'expires_in': 3600,
    }),
  );
  addTearDown(api.close);
  addTearDown(auth.close);

  final account = ConnectedAccountRepository(
    ConnectedApi('https://api.ajerni.test/api/v1', api),
    ConnectedApi('https://auth.ajerni.test', auth),
    'sb_publishable_fixture',
  );
  await account.signIn('fixture@example.test', 'fixture-password');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        connectedAccountProvider.overrideWith(_FixtureAccount.new),
        connectedAccountRepositoryProvider.overrideWithValue(account),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'fictional lookup cites a passage then clears it for an unsupported question',
    (tester) async {
      await _mount(tester, const DemoSourceScreen(actorId: _actor), (request) {
        expect(request.url.path, '/api/v1/demo-copilot/lookup');
        expect(request.method, 'POST');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['language'] == 'ar') {
          return _json({'synthetic': true, 'status': 'insufficient_evidence'});
        }
        expect(body['question'], 'Where can I see my rent receipt?');
        return _json({
          'synthetic': true,
          'status': 'matched',
          'source': {
            'sourceId': 'fictional-demo-handbook',
            'section': 'A',
            'version': 'fixture-1',
            'excerpt': 'A sample rent receipt.',
          },
        });
      });
      await tester.tap(find.text('Where can I see my rent receipt?'));
      await tester.pump();
      await tester.tap(find.text('Find a passage'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Section A · fixture-1'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'سؤال');
      await tester.pump();
      expect(find.text('A sample rent receipt.'), findsNothing);
      await tester.tap(find.text('Find a passage'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No clear match'), findsOneWidget);
    },
  );

  test('fixture entry only permits a local HTTP debug API', () {
    expect(isLocalSourceDemo('http://10.0.2.2:3000/api/v1'), isTrue);
    expect(isLocalSourceDemo('https://api.example.com'), isFalse);
    expect(isLocalSourceDemo('http://localhost.example.com'), isFalse);
  });

  testWidgets('Arabic review screens distinguish status and queue refresh', (
    tester,
  ) async {
    await _mount(
      tester,
      const SimulatedVerificationScreen.identity(actor: _actor),
      (_) => _json({'request': null, 'canReview': false}),
      locale: const Locale('ar'),
    );
    final action = find.text('تحديث حالة الطلب');
    expect(action, findsOneWidget);
    expect(Directionality.of(tester.element(action)), TextDirection.rtl);
    await _mount(
      tester,
      const SimulatedVerificationScreen.ownershipQueue(actor: _actor),
      (_) => _json({'items': []}),
      locale: const Locale('ar'),
    );
    expect(find.text('تحديث قائمة المراجعة'), findsOneWidget);
  });

  testWidgets('a denied refresh clears the previous ownership result', (
    tester,
  ) async {
    var reads = 0;
    await _mount(
      tester,
      const SimulatedVerificationScreen.ownership(
        actor: _actor,
        listingId: _listing,
      ),
      (request) {
        expect(request.method, 'GET');
        reads++;
        if (reads == 2) return http.Response('{}', 404);
        return _json({
          'request': {
            'id': _caseId,
            'scenario': 'sample_match',
            'status': 'demo_approved',
          },
        });
      },
    );
    expect(find.text('Demo case approved'), findsOneWidget);
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('The demo is unavailable'), findsOneWidget);
    expect(find.text('Demo case approved'), findsNothing);
    expect(find.text('Matching synthetic evidence'), findsNothing);
    expect(find.text('Submit demo evidence'), findsNothing);
    await tester.tap(find.text('Refresh status'));
    await tester.pumpAndSettle();
    expect(reads, 3);
    expect(find.text('Demo case approved'), findsOneWidget);
    expect(find.textContaining('The demo is unavailable'), findsNothing);
  });

  testWidgets('identity refresh drops cases when an assignment ends', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var assigned = true;
    var queueReads = 0;
    await _mount(
      tester,
      const SimulatedVerificationScreen.identity(actor: _actor),
      (request) {
        expect(request.method, 'GET');
        if (request.url.path == '/api/v1/demo-identity/me') {
          return _json({'request': null, 'canReview': assigned});
        }
        expect(request.url.path, '/api/v1/demo-identity/reviews');
        queueReads++;
        return _json({
          'items': [
            {
              'id': _caseId,
              'scenario': 'sample_incomplete',
              'status': 'pending',
            },
          ],
        });
      },
    );
    expect(queueReads, 1);
    // Incomplete evidence can only be declined, even by assigned staff.
    expect(find.text('Approve demo case'), findsNothing);
    expect(find.text('Decline demo case'), findsOneWidget);
    assigned = false;
    final refresh = find.text('Refresh status');
    await tester.ensureVisible(refresh);
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(find.text('Assigned demo review queue'), findsNothing);
    expect(find.text('Approve demo case'), findsNothing);
    expect(find.text('Decline demo case'), findsNothing);
    expect(find.text('Submit demo evidence'), findsOneWidget);
    expect(queueReads, 1);
  });

  testWidgets('owner submits a synthetic case for the selected listing', (
    tester,
  ) async {
    var submitted = false;
    await _mount(
      tester,
      const SimulatedVerificationScreen.ownership(
        actor: _actor,
        listingId: _listing,
      ),
      (request) {
        expect(request.url.path, '/api/v1/demo-ownership/listings/$_listing');
        if (request.method == 'GET') {
          return _json({
            'request': submitted
                ? {
                    'id': _caseId,
                    'scenario': 'sample_match',
                    'status': 'pending',
                  }
                : null,
          });
        }
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'scenario': 'sample_match'});
        expect(submitted, false);
        submitted = true;
        return _json({'id': _caseId});
      },
    );

    expect(find.text('Simulated ownership review'), findsOneWidget);
    expect(find.text('Refresh status'), findsOneWidget);
    await tester.tap(find.text('Submit demo evidence'));
    await tester.pumpAndSettle();
    expect(find.text('Awaiting demo review'), findsOneWidget);
    expect(find.text('Approve demo case'), findsNothing);
  });

  testWidgets(
    'ownership reviewer sees the assigned queue and records a decision',
    (tester) async {
      var approved = false;
      await _mount(
        tester,
        const SimulatedVerificationScreen.ownershipQueue(actor: _actor),
        (request) {
          const queue = '/api/v1/demo-ownership/reviews';
          if (request.method == 'GET') {
            expect(request.url.path, queue);
            return _json({
              'items': [
                if (!approved)
                  {
                    'id': _caseId,
                    'listingId': _listing,
                    'scenario': 'sample_match',
                  },
              ],
            });
          }
          expect(request.method, 'PUT');
          expect(request.url.path, '$queue/$_caseId');
          expect(jsonDecode(request.body), {'decision': 'demo_approved'});
          expect(approved, false);
          approved = true;
          return _json({'status': 'demo_approved'});
        },
      );

      expect(find.text('Ownership review queue'), findsOneWidget);
      expect(find.text('Refresh queue'), findsOneWidget);
      expect(find.text('Submit demo evidence'), findsNothing);
      expect(find.text('Listing reference 7c0d04d5'), findsOneWidget);
      await tester.tap(find.text('Approve demo case'));
      await tester.pumpAndSettle();
      expect(find.text('No demo cases to review.'), findsOneWidget);
    },
  );
}
