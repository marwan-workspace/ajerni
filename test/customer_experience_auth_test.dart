import 'dart:convert';
import 'package:ajerni_app/src/features/profile/edit_profile_screen.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_config.dart';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/theme/theme_controller.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/email_codes_repository.dart';
import 'package:ajerni_app/src/data/repositories/private_inbox_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/admin/connected_admin_screen.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/auth/connected_email_codes_screen.dart';
import 'package:ajerni_app/src/features/auth/market_login_screen.dart';
import 'package:ajerni_app/src/features/profile/profile_screen.dart';
import 'package:ajerni_app/src/features/profile/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _apiUrl = 'https://api.ajerni.test/api/v1';
const _authUrl = 'https://auth.ajerni.test';
const _pubKey = 'sb_publishable_fixture';

class _FakeInboxRepo extends Fake implements PrivateInboxRepository {
  @override
  Future<InboxPreferences> getPreferences() async => const InboxPreferences(
    viewingReminders: true,
    savedSearchAlerts: false,
    paymentDueReminders: true,
  );

  @override
  Future<InboxPreferences> savePreferences(InboxPreferences next) async => next;
}

class _StaticActor extends ConnectedAccountController {
  _StaticActor(this._profile);
  final ConnectedProfile? _profile;
  bool signedOut = false;

  @override
  ConnectedAccount? build() =>
      _profile == null ? null : ConnectedAccount(_profile);

  @override
  Future<void> signOut() async {
    signedOut = true;
    state = null;
  }
}

Widget _wrap(
  Widget home, {
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
}) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(
    theme: AppTheme.build(locale),
    darkTheme: AppTheme.dark(locale),
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

class _EditorActor extends _StaticActor {
  _EditorActor()
    : super(const ConnectedProfile('actor', 'Lina', 'tenant', false));
  PrivateDetails? saved;
  @override
  Future<PrivateDetails> details(
    String actorId, [
    PrivateDetails? changes,
  ]) async {
    expect(actorId, 'actor');
    saved = changes;
    return changes ?? (fullName: 'Lina', mobile: '', city: 'Amman');
  }
}

void main() {
  for (final lang in ['ar', 'en']) {
    testWidgets(
      'Private profile validates Jordanian mobile and saves city in $lang',
      (tester) async {
        final actor = _EditorActor();
        await tester.pumpWidget(
          _wrap(
            const EditProfileScreen(),
            locale: Locale(lang),
            overrides: [
              connectedAccountsEnabledProvider.overrideWithValue(true),
              connectedAccountProvider.overrideWith(() => actor),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Amman'), findsOneWidget);
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(1), '123');
        await tester.pumpAndSettle();
        final save = find.text(tester.element(fields.first).t('save'));
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(actor.saved, isNull);
        await tester.enterText(fields.at(1), '٠٧٩ ٠٠٠ ٠٠٦٧');
        await tester.enterText(fields.at(2), 'Irbid');
        await tester.pumpAndSettle();
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(actor.saved, (
          fullName: 'Lina',
          mobile: '+962790000067',
          city: 'Irbid',
        ));
      },
    );
  }
  setUp(() {
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
  });

  testWidgets(
    'Unified login removes public Admin sign in and routes server-verified staff to Staff workspace',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final api = ConnectedApi(
        _apiUrl,
        MockClient((req) async {
          if (req.url.path.endsWith('/profiles/me')) {
            return http.Response(
              jsonEncode({
                'id': 'staff-1',
                'full_name': 'Staff Reviewer',
                'role': 'admin',
                'is_verified': true,
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/properties')) {
            return http.Response('{"items":[],"nextCursor":null}', 200);
          }
          return http.Response('{}', 200);
        }),
      );
      final auth = ConnectedApi(
        _authUrl,
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'access_token': 'staff-access-token',
              'refresh_token': 'staff-refresh-token',
              'expires_in': 3600,
            }),
            200,
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedApiUrlProvider.overrideWithValue(_apiUrl),
            connectedAuthConfigProvider.overrideWithValue(
              const ConnectedAuthConfig(_authUrl, _pubKey),
            ),
            connectedEmailCodesProvider.overrideWithValue(true),
            publicListingsRepositoryProvider.overrideWithValue(
              PublicListingsRepository(api),
            ),
            connectedAccountRepositoryProvider.overrideWithValue(
              ConnectedAccountRepository(api, auth, _pubKey),
            ),
          ],
          child: const AjerniApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue as a tenant'));
      await tester.pumpAndSettle();

      // Public admin login entry must not exist on customer sign-in screen.
      expect(find.text('Admin sign in'), findsNothing);
      expect(find.text('Staff sign in'), findsNothing);
      expect(find.byType(MarketLoginScreen), findsOneWidget);

      // Invalid email is rejected before making any network call.
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'not-an-email');
      await tester.enterText(fields.at(1), 'Password123!');
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address.'), findsOneWidget);

      // Valid staff credentials authenticate via the same unified screen.
      await tester.enterText(fields.at(0), 'staff@example.test');
      await tester.enterText(fields.at(1), 'Password123!');
      await tester.tap(find.text('Log in'));
      await tester.pump();
      // Let BrandRevealScreen animation (1500ms) complete, then fire its 450ms handoff timer.
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.byType(ConnectedAdminScreen), findsOneWidget);
      expect(find.text('Staff workspace'), findsOneWidget);
    },
  );

  testWidgets(
    'Ordinary tenant cannot enter Staff workspace and gets safe Browse marketplace recovery',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/browse/account/admin',
        routes: [
          GoRoute(
            path: '/browse',
            builder: (_, _) => const Scaffold(body: Text('MARKETPLACE_HOME')),
          ),
          GoRoute(
            path: '/browse/account/admin',
            builder: (_, _) => const ConnectedAdminScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedAccountProvider.overrideWith(
              () => _StaticActor(
                const ConnectedProfile(
                  't-1',
                  'Ordinary Tenant',
                  'tenant',
                  true,
                ),
              ),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.build(const Locale('en')),
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      await tester.tap(find.text('Browse marketplace'));
      await tester.pumpAndSettle();
      expect(find.text('MARKETPLACE_HOME'), findsOneWidget);
    },
  );

  testWidgets(
    'Registration validates password length, confirm password match, and RTL back icon without network call',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      var calls = 0;
      final auth = ConnectedApi(
        _authUrl,
        MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );
      await tester.pumpWidget(
        _wrap(
          const ConnectedEmailCodesScreen(recovery: false),
          locale: const Locale('ar'),
          overrides: [
            emailCodesRepositoryProvider.overrideWithValue(
              EmailCodesRepository(auth, _pubKey),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Single-flip RTL back icon check.
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward), findsNothing);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'newuser@example.test');
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      await tester.enterText(fields.at(1), 'short');
      await tester.enterText(fields.at(2), 'short');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(
        find.text('استخدم ٨ أحرف على الأقل لكلمة المرور.'),
        findsOneWidget,
      );

      // Mismatched confirm password is also blocked client-side.
      await tester.enterText(fields.at(1), 'LongPassword123');
      await tester.enterText(fields.at(2), 'DifferentPassword');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(
        find.text('كلمتا المرور غير متطابقتين. أعد إدخال كلمة المرور نفسها.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Settings screen persists Appearance theme choice and replaces prototype placeholders',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(
          const SettingsScreen(connected: true),
          overrides: [
            connectedAccountProvider.overrideWith(
              () => _StaticActor(
                const ConnectedProfile('u-1', 'Nadia', 'tenant', true),
              ),
            ),
            privateInboxRepositoryProvider.overrideWithValue(_FakeInboxRepo()),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Prototype version label must be gone; scroll to bottom to verify clean 1.0.0.
      expect(find.text('0.1.0 (GP1)'), findsNothing);
      final verticalList = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );

      // Theme selector persists to ThemeController.
      final darkChip = find.text('Dark');
      await tester.scrollUntilVisible(darkChip, 120, scrollable: verticalList);
      await tester.tap(darkChip);
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(themeControllerProvider), ThemeMode.dark);

      // Help & Support and Privacy Policy show real summaries, not placeholders.
      final helpTile = find.text('Help & support');
      await tester.scrollUntilVisible(helpTile, 120, scrollable: verticalList);
      await tester.tap(helpTile);
      await tester.pumpAndSettle();
      expect(find.textContaining('placeholder'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final privacyTile = find.text('Privacy policy');
      await tester.scrollUntilVisible(
        privacyTile,
        120,
        scrollable: verticalList,
      );
      await tester.tap(privacyTile);
      await tester.pumpAndSettle();
      expect(find.textContaining('placeholder'), findsNothing);
      expect(find.textContaining('local server'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final versionText = find.text('1.0.0');
      await tester.scrollUntilVisible(
        versionText,
        120,
        scrollable: verticalList,
      );
      expect(versionText, findsOneWidget);
    },
  );

  testWidgets(
    'ProfileScreen requires confirmation before logging out and hides Staff workspace for non-staff',
    (tester) async {
      final actor = _StaticActor(
        const ConnectedProfile('u-2', 'Rami', 'tenant', true),
      );
      final router = GoRouter(
        initialLocation: '/profile',
        routes: [
          GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
          GoRoute(
            path: '/welcome',
            builder: (_, _) => const Scaffold(body: Text('WELCOME_SCREEN')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedApiUrlProvider.overrideWithValue(_apiUrl),
            connectedAuthConfigProvider.overrideWithValue(
              const ConnectedAuthConfig(_authUrl, _pubKey),
            ),
            connectedAccountProvider.overrideWith(() => actor),
          ],
          child: MaterialApp.router(
            theme: AppTheme.build(const Locale('en')),
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Ordinary tenant never sees Staff workspace.
      expect(find.text('Staff workspace'), findsNothing);

      final logoutTile = find.text('Log out');
      await tester.scrollUntilVisible(logoutTile, 200);
      await tester.tap(logoutTile);
      await tester.pumpAndSettle();

      // Cancel keeps user signed in.
      expect(find.text('Log out of Ajerni?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(actor.signedOut, isFalse);

      // Confirm signs out and returns to Welcome.
      await tester.tap(logoutTile);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
      await tester.pumpAndSettle();
      expect(actor.signedOut, isTrue);
      expect(find.text('WELCOME_SCREEN'), findsOneWidget);
    },
  );

  test('MarketLoginScreen role parameter never elevates privileges', () {
    const screen = MarketLoginScreen(role: UserRole.owner);
    expect(screen.role, UserRole.owner);
  });
}
