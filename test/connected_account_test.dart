import 'dart:async';
import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/email_codes_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _api = 'https://api.ajerni.test/api/v1';
const _auth = 'https://auth.ajerni.test';
const _key = 'sb_publishable_fixture';
const _profile = {
  'id': 'fixture-user',
  'full_name': 'Synthetic tenant',
  'role': 'tenant',
  'is_verified': false,
};
const _listingId = '5ce1280e-7038-48fa-81bc-49988147cb40';

http.Response _session(String name) => http.Response(
  jsonEncode({
    'access_token': 'access-$name',
    'refresh_token': 'refresh-$name',
    'expires_in': 120,
  }),
  200,
);

http.Response _verifiedProfile() => http.Response(jsonEncode(_profile), 200);

void main() {
  for (final ar in [false, true]) {
    testWidgets(
      'account controls work with large text in ${ar ? 'Arabic' : 'English'}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        SharedPreferences.setMockInitialValues({
          'ajerni_locale': ar ? 'ar' : 'en',
        });
        final api = ConnectedApi(
          _api,
          MockClient(
            (_) async => http.Response(
              jsonEncode({'items': [], 'nextCursor': null}),
              200,
            ),
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedApiUrlProvider.overrideWithValue(_api),
              connectedAuthConfigProvider.overrideWithValue(
                const ConnectedAuthConfig(_auth, _key),
              ),
              connectedAccountRepositoryProvider.overrideWithValue(
                ConnectedAccountRepository(api, api, _key),
              ),
              publicListingsRepositoryProvider.overrideWithValue(
                PublicListingsRepository(api),
              ),
            ],
            child: const AjerniApp(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('browse-as-guest')),
        );
        await tester.tap(find.byKey(const ValueKey('browse-as-guest')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(ar ? 'الحساب' : 'Account'));
        await tester.pumpAndSettle();
        final email = find.byType(TextField).first;
        expect(
          Directionality.of(tester.element(email)),
          ar ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(
          tester.widget<TextField>(email).decoration?.labelText,
          isNotEmpty,
        );
        final password = tester.widget<TextField>(find.byType(TextField).at(1));
        expect(password.obscureText, isTrue);
        expect(password.decoration?.labelText, isNotEmpty);
        final submit = find.byType(FilledButton).first;
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
  test('accepts Supabase publishable and legacy anon keys only', () {
    String legacy(String role) {
      final claims = base64Url.encode(utf8.encode(jsonEncode({'role': role})));
      return 'fixture.${claims.replaceAll('=', '')}.fixture';
    }

    expect(isSupabasePublicKey(_key), isTrue);
    expect(isSupabasePublicKey(legacy('anon')), isTrue);
    expect(isSupabasePublicKey(legacy('service_role')), isFalse);
    expect(isSupabasePublicKey('sb_secret_fixture'), isFalse);
    expect(isSupabasePublicKey('fixture.!.fixture'), isFalse);
  });

  test('concurrent authenticated requests share a rotating refresh', () async {
    var now = DateTime.utc(2026, 12, 7);
    final refreshStarted = Completer<void>();
    final releaseRefresh = Completer<http.Response>();
    final grants = <String?>[];
    final favoriteWrites = <String>[];
    final auth = ConnectedApi(
      _auth,
      MockClient((request) async {
        expect(request.headers['apikey'], _key);
        expect(request.url.path, '/auth/v1/token');
        expect(request.headers['authorization'], isNull);
        final grant = request.url.queryParameters['grant_type'];
        grants.add(grant);
        if (grant == 'password') return _session('first');
        expect(jsonDecode(request.body), {'refresh_token': 'refresh-first'});
        refreshStarted.complete();
        return releaseRefresh.future;
      }),
    );
    final api = ConnectedApi(
      _api,
      MockClient((request) async {
        expect(request.headers['apikey'], isNull);
        if (request.url.path.endsWith('/profiles/me')) {
          expect(request.headers['authorization'], 'Bearer access-first');
          return _verifiedProfile();
        }
        expect(request.headers['authorization'], 'Bearer access-rotated');
        expect(request.url.path, '/api/v1/favorites/$_listingId');
        favoriteWrites.add(request.method);
        return http.Response('', 204);
      }),
    );
    final repository = ConnectedAccountRepository(
      api,
      auth,
      _key,
      now: () => now,
    );
    expect(
      (await repository.signIn('fixture@example.test', 'fixture'))?.id,
      _profile['id'],
    );
    now = now.add(const Duration(seconds: 100));
    final save = repository.setFavorite(_listingId, saved: true);
    final remove = repository.setFavorite(_listingId, saved: false);
    await refreshStarted.future;
    releaseRefresh.complete(_session('rotated'));
    await Future.wait([save, remove]);
    expect(grants, ['password', 'refresh_token']);
    expect(favoriteWrites, ['PUT', 'DELETE']);
  });

  test(
    'logout clears state before an outstanding refresh can restore access',
    () async {
      var now = DateTime.utc(2026, 12, 7);
      final refreshStarted = Completer<void>();
      final releaseRefresh = Completer<http.Response>();
      final auth = ConnectedApi(
        _auth,
        MockClient((request) async {
          if (request.url.path.endsWith('logout')) {
            expect(request.url.queryParameters, {'scope': 'local'});
            expect(request.headers['authorization'], 'Bearer access-first');
            return http.Response('', 204);
          }
          if (request.url.queryParameters['grant_type'] == 'password') {
            return _session('first');
          }
          refreshStarted.complete();
          return releaseRefresh.future;
        }),
      );
      final api = ConnectedApi(
        _api,
        MockClient((request) async {
          expect(request.url.path, '/api/v1/profiles/me');
          return _verifiedProfile();
        }),
      );
      final repository = ConnectedAccountRepository(
        api,
        auth,
        _key,
        now: () => now,
      );
      await repository.signIn('fixture@example.test', 'fixture');
      now = now.add(const Duration(seconds: 100));
      final check = expectLater(
        repository.favorites(),
        throwsA(isA<ConnectedApiException>()),
      );
      await refreshStarted.future;
      await repository.signOut();
      releaseRefresh.complete(_session('late'));
      await check;
      await expectLater(
        repository.favorites(),
        throwsA(isA<ConnectedApiException>()),
      );
    },
  );

  testWidgets('signs in, provisions the profile, and keeps favorites private', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    const listing = {
      'id': _listingId,
      'title': 'Synthetic saved listing',
      'city': 'Amman',
      'listingPurpose': 'rent',
    };
    Map<String, Object?>? collection;
    var inCollection = false;
    var details = {'fullName': 'Synthetic tenant', 'mobile': '', 'city': ''};
    final auth = ConnectedApi(
      _auth,
      MockClient((request) async {
        final body = jsonDecode(request.body) as Map;
        expect(body['email'], 'fixture@example.test');
        expect(body['password'], 'fixture-password');
        return _session('first');
      }),
    );
    final api = ConnectedApi(
      _api,
      MockClient((request) async {
        if (request.url.path == '/api/v1/properties') {
          expect(request.headers['authorization'], isNull);
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }
        expect(request.headers['authorization'], 'Bearer access-first');
        if (request.url.path.endsWith('/profiles/me/details')) {
          if (request.method == 'PUT') {
            final body = jsonDecode(request.body);
            expect(body, {
              'fullName': 'Renamed tenant',
              'mobile': '+962790000067',
              'city': 'Amman',
            });
            details = Map<String, String>.from(body as Map);
          } else {
            expect(request.method, 'GET');
          }
          return http.Response(jsonEncode(details), 200);
        }
        if (request.url.path.endsWith('/profiles/me')) {
          if (request.method == 'GET') return http.Response('{}', 404);
          if (request.method == 'PATCH') {
            expect(jsonDecode(request.body), {'fullName': 'Renamed tenant'});
            return http.Response(
              jsonEncode({..._profile, 'full_name': 'Renamed tenant'}),
              200,
            );
          }
          expect(request.method, 'PUT');
          expect(jsonDecode(request.body), {'fullName': 'Synthetic tenant'});
          return _verifiedProfile();
        }
        if (request.url.path.endsWith('/notifications/preferences')) {
          if (request.method == 'PUT') {
            expect(jsonDecode(request.body), {
              'viewingReminders': false,
              'savedSearchAlerts': true,
              'paymentDueReminders': false,
            });
            return http.Response(request.body, 200);
          }
          return http.Response(
            '{"viewingReminders":true,"savedSearchAlerts":true,"paymentDueReminders":true}',
            200,
          );
        }
        if (request.url.path.endsWith('/notifications')) {
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }
        const root = '/api/v1/favorites/collections';
        final path = request.url.path;
        if (path == root) {
          return http.Response(
            jsonEncode({
              'items': [
                if (collection case final current?)
                  {
                    ...current,
                    'listingCount': inCollection ? 1 : 0,
                    'containsListing': inCollection,
                  },
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/listings/$_listingId')) {
          expect(path, '$root/${collection!['id']}/listings/$_listingId');
          expect(request.method, anyOf('PUT', 'DELETE'));
          inCollection = request.method == 'PUT';
          return http.Response('', 204);
        }
        if (path.endsWith('/listings')) {
          expect(path, '$root/${collection!['id']}/listings');
          return http.Response(
            jsonEncode({
              'items': [if (inCollection) listing],
              'nextCursor': null,
            }),
            200,
          );
        }
        if (path.startsWith('$root/') && request.method == 'PUT') {
          collection = {
            'id': request.url.pathSegments.last,
            'name': (jsonDecode(request.body) as Map)['name'],
          };
          return http.Response('', 204);
        }
        expect(path, '/api/v1/favorites');
        expect(request.method, 'GET');
        return http.Response(
          jsonEncode({
            'items': [listing],
            'nextCursor': null,
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(_api),
          connectedAuthConfigProvider.overrideWithValue(
            const ConnectedAuthConfig(_auth, _key),
          ),
          publicListingsRepositoryProvider.overrideWithValue(
            PublicListingsRepository(api),
          ),
          connectedAccountRepositoryProvider.overrideWithValue(
            ConnectedAccountRepository(api, auth, _key),
          ),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('browse-as-guest')));
    await tester.tap(find.byKey(const ValueKey('browse-as-guest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    final formFields = find.byType(TextField);
    await tester.enterText(formFields.at(0), 'fixture@example.test');
    await tester.enterText(formFields.at(1), 'fixture-password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(formFields.first, 'Synthetic tenant');
    await tester.tap(find.text('Create profile'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic tenant'), findsOneWidget);
    expect(find.text('My listings'), findsNothing);
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    expect(formFields, findsNWidgets(3));
    await tester.enterText(formFields.at(0), '  Renamed tenant  ');
    await tester.enterText(formFields.at(1), '0790000067');
    await tester.enterText(formFields.at(2), 'Amman');
    await tester.ensureVisible(find.text('Save'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    expect(find.text('Renamed tenant'), findsOneWidget);
    expect(find.text('+962790000067'), findsOneWidget);
    expect(find.text('Amman'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Renamed tenant'), findsOneWidget);
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Inbox preferences'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Payment due reminders'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, 'Viewing reminders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved listings'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic saved listing'), findsOneWidget);
    await tester.tap(find.byTooltip('Add to collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New collection'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      'Neighborhood shortlist',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neighborhood shortlist'));
    await tester.pumpAndSettle();
    expect(inCollection, true);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neighborhood shortlist'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic saved listing'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove from collection'));
    await tester.pumpAndSettle();
    expect(inCollection, false);
    expect(find.text('No saved listings yet'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Synthetic saved listing'), findsOneWidget);
  });

  testWidgets('corrects a recovery email and signs in with the new password', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    const wrongEmail = 'typo@example.test';
    const email = 'tenant@example.test';
    const newPassword = 'synthetic-new-password';
    final recoveryAddresses = <String>[];
    var passwordChanged = false;
    var recoveryLoggedOut = false;
    final auth = ConnectedApi(
      _auth,
      MockClient((request) async {
        final body = request.body.isEmpty ? null : jsonDecode(request.body);
        expect(request.headers['apikey'], _key);
        switch (request.url.path) {
          case '/auth/v1/recover':
            recoveryAddresses.add(body['email'] as String);
            return http.Response('{}', 200);
          case '/auth/v1/verify':
            expect(body, {
              'type': 'recovery',
              'email': email,
              'token': '123456',
            });
            return http.Response('{"access_token":"recovery-fixture"}', 200);
          case '/auth/v1/user':
            expect(request.method, 'PUT');
            expect(request.headers['authorization'], 'Bearer recovery-fixture');
            expect(body, {'password': newPassword});
            passwordChanged = true;
            return http.Response('{}', 200);
          case '/auth/v1/logout':
            expect(request.headers['authorization'], 'Bearer recovery-fixture');
            expect(request.url.queryParameters['scope'], 'global');
            recoveryLoggedOut = true;
            return http.Response('', 204);
          case '/auth/v1/token':
            expect(request.url.queryParameters['grant_type'], 'password');
            expect(body, {'email': email, 'password': newPassword});
            expect(passwordChanged && recoveryLoggedOut, isTrue);
            return _session('recovered');
          default:
            fail('Unexpected auth route ${request.url.path}');
        }
      }),
    );
    final api = ConnectedApi(
      _api,
      MockClient((request) async {
        if (request.url.path == '/api/v1/profiles/me') {
          expect(request.headers['authorization'], 'Bearer access-recovered');
          return _verifiedProfile();
        }
        expect(request.url.path, '/api/v1/properties');
        return http.Response('{"items":[],"nextCursor":null}', 200);
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(_api),
          connectedAuthConfigProvider.overrideWithValue(
            const ConnectedAuthConfig(_auth, _key),
          ),
          publicListingsRepositoryProvider.overrideWithValue(
            PublicListingsRepository(api),
          ),
          connectedAccountRepositoryProvider.overrideWithValue(
            ConnectedAccountRepository(api, auth, _key),
          ),
          connectedEmailCodesProvider.overrideWithValue(true),
          emailCodesRepositoryProvider.overrideWithValue(
            EmailCodesRepository(auth, _key),
          ),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('browse-as-guest')));
    await tester.tap(find.byKey(const ValueKey('browse-as-guest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, wrongEmail);
    await tester.enterText(fields.at(1), 'old-password');
    await tester.tap(find.text('Forgot password'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.first).controller!.text, wrongEmail);
    await tester.tap(find.text('Send recovery code'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.first).enabled, isFalse);
    await tester.enterText(fields.at(1), '999999');
    await tester.enterText(fields.at(2), 'abandoned-password');
    await tester.enterText(fields.at(3), 'abandoned-password');
    await tester.ensureVisible(find.text('Change email'));
    await tester.tap(find.text('Change email'));
    await tester.pumpAndSettle();
    expect(fields, findsOneWidget);
    expect(tester.widget<TextField>(fields).enabled, isTrue);
    await tester.enterText(fields.first, email);
    await tester.tap(find.text('Send recovery code'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
    expect(tester.widget<TextField>(fields.at(2)).controller!.text, isEmpty);
    expect(tester.widget<TextField>(fields.at(3)).controller!.text, isEmpty);
    await tester.enterText(fields.at(1), '١٢٣٤٥٦');
    await tester.enterText(fields.at(2), newPassword);
    await tester.enterText(fields.at(3), newPassword);
    await tester.ensureVisible(find.text('Save new password'));
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();
    expect(recoveryAddresses, [wrongEmail, email]);
    expect(tester.widget<TextField>(fields.first).controller!.text, email);
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
    await tester.enterText(fields.at(1), newPassword);
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic tenant'), findsOneWidget);
  });

  testWidgets('saves and reopens the applied search through the account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    final queries = <Map<String, String>>[];
    Map<String, dynamic>? saved;
    final auth = ConnectedApi(
      _auth,
      MockClient((_) async => _session('first')),
    );
    final api = ConnectedApi(
      _api,
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/properties') {
          queries.add(request.url.queryParameters);
          expect(request.headers['authorization'], isNull);
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }
        expect(request.headers['authorization'], 'Bearer access-first');
        if (path.endsWith('/profiles/me')) return _verifiedProfile();
        if (request.method == 'PUT' && path.endsWith('/alerts')) {
          expect(request.url.pathSegments[3], saved?['id']);
          saved?['alertsEnabled'] =
              (jsonDecode(request.body) as Map<String, dynamic>)['enabled'];
          return http.Response('', 204);
        }
        if (request.method == 'PUT' &&
            path.startsWith('/api/v1/saved-searches/')) {
          saved = {
            'id': request.url.pathSegments.last,
            'alertsEnabled': false,
            ...jsonDecode(request.body) as Map<String, dynamic>,
          };
          return http.Response('', 204);
        }
        expect(path, '/api/v1/saved-searches');
        return http.Response(
          jsonEncode({
            'items': [saved],
            'nextCursor': null,
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(_api),
          connectedAuthConfigProvider.overrideWithValue(
            const ConnectedAuthConfig(_auth, _key),
          ),
          publicListingsRepositoryProvider.overrideWithValue(
            PublicListingsRepository(api),
          ),
          connectedAccountRepositoryProvider.overrideWithValue(
            ConnectedAccountRepository(api, auth, _key),
          ),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('browse-as-guest')));
    await tester.tap(find.byKey(const ValueKey('browse-as-guest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).at(0),
      'fixture@example.test',
    );
    await tester.enterText(find.byType(TextField).at(1), 'fixture-password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Amman');
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    // Unsaved edits must not replace the last applied filters.
    await tester.enterText(find.byType(TextField).first, 'Irbid');
    await tester.ensureVisible(find.text('Save current search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save current search'));
    await tester.pumpAndSettle();
    final form = find.byType(AlertDialog);
    await tester.enterText(
      find.descendant(of: form, matching: find.byType(TextField)),
      'Amman shortlist',
    );
    await tester.tap(find.descendant(of: form, matching: find.text('Save')));
    await tester.pumpAndSettle();
    expect(saved, containsPair('city', 'Amman'));

    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved searches'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Alerts off'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enable alerts'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Alerts on'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disable alerts'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Alerts off'), findsOneWidget);
    await tester.tap(find.text('Amman shortlist'));
    await tester.pumpAndSettle();
    expect(find.text('Browse listings'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Amman'), findsOneWidget);
    expect(queries.last, {'limit': '20', 'city': 'Amman'});
  });
}
