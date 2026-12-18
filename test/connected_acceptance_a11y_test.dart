import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/common_widgets.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/listing_moderation_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/moderation/listing_moderation_screen.dart';
import 'package:ajerni_app/src/features/valuation/valuation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TestAccount extends ConnectedAccountController {
  _TestAccount(this._account, {this.savedItems = const []});
  final ConnectedAccount _account;
  final List<PublicListing> savedItems;

  @override
  ConnectedAccount? build() => _account;

  @override
  Future<PublicListingPage> favorites(String? cursor) async =>
      PublicListingPage(savedItems, null);

  @override
  Future<T> runAuthenticated<T>(Future<T> Function() action) => action();
}

class _ModerationFixture extends ListingModerationRepository {
  _ModerationFixture()
    : super(
        ConnectedAccountRepository(
          ConnectedApi(
            'https://api.ajerni.test',
            MockClient((_) async => http.Response('{}', 200)),
          ),
          ConnectedApi(
            'https://auth.ajerni.test',
            MockClient((_) async => http.Response('{}', 200)),
          ),
          'sb_publishable_fixture',
        ),
      );

  @override
  Future<bool> hasAccess() async => true;

  @override
  Future<({List<ModerationItem> items, String? nextCursor})> list(
    ModerationQueue queue,
    String status, {
    String? cursor,
  }) async => (
    items: [
      ModerationItem.fromJson({
        'id': 'case-1',
        'propertyId': 'prop-1',
        'reason': 'misleading_information',
        'status': 'submitted',
        'createdAt': '2026-12-18T10:00:00Z',
      }, queue),
    ],
    nextCursor: null,
  );
}

class _ValuationAccountRepo extends ConnectedAccountRepository {
  _ValuationAccountRepo(this._statusCode, this._body)
    : super(
        ConnectedApi(
          'https://api.ajerni.test',
          MockClient((_) async => http.Response('[]', 200)),
        ),
        ConnectedApi(
          'https://auth.ajerni.test',
          MockClient((_) async => http.Response('{}', 200)),
        ),
        'sb_publishable_fixture',
      );

  final int _statusCode;
  final String _body;

  @override
  Future<http.Response> sendAuthenticated(
    String method,
    List<String> segments, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? commandKey,
  }) async => http.Response(_body, _statusCode);
}

Widget _host(
  Widget child, {
  required Locale locale,
  Brightness brightness = Brightness.light,
  double textScale = 2,
  List<Override> overrides = const [],
}) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: brightness == Brightness.dark
        ? AppTheme.dark(locale)
        : AppTheme.build(locale),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: child,
  ),
);

void main() {
  const account = ConnectedAccount(
    ConnectedProfile('actor-1', 'Rami Khoury', 'tenant', true),
  );

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets(
      'saved listing card renders long mixed title and 3-decimal JOD at 320px '
      'and 200% text (${locale.languageCode})',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        const saved = PublicListing(
          id: 'listing-1',
          title:
              'Bright furnished flat شقة مفروشة ومشمسة مع شرفة near Sweifieh',
          city: 'Amman',
          purpose: PublicListingPurpose.rent,
          monthlyRentJod: '425.125',
        );

        await tester.pumpWidget(
          _host(
            const ConnectedFavoritesScreen(),
            locale: locale,
            brightness: Brightness.dark,
            overrides: [
              connectedAccountProvider.overrideWith(
                () => _TestAccount(account, savedItems: const [saved]),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('425.125'), findsOneWidget);
        expect(find.byIcon(Icons.drive_file_move_outline), findsOneWidget);
        expect(find.byIcon(Icons.bookmark_remove_outlined), findsOneWidget);
      },
    );
  }

  testWidgets(
    'moderation queue uses directional icons and wraps cleanly at 320px/200% RTL',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const ListingModerationScreen(actorId: 'actor-1'),
          locale: const Locale('ar'),
          overrides: [
            connectedAccountProvider.overrideWith(() => _TestAccount(account)),
            listingModerationRepositoryProvider.overrideWithValue(
              _ModerationFixture(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DirectionalIcon), findsOneWidget);
    },
  );

  testWidgets(
    'valuation renders accessible error and empty-data banners at 320px/200%',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const ValuationScreen(actor: 'actor-1'),
          locale: const Locale('en'),
          overrides: [
            connectedAccountProvider.overrideWith(() => _TestAccount(account)),
            connectedAccountRepositoryProvider.overrideWithValue(
              _ValuationAccountRepo(500, '{}'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      // Unmount first: the same screen type would otherwise keep its state.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _host(
          const ValuationScreen(actor: 'actor-1'),
          locale: const Locale('ar'),
          overrides: [
            connectedAccountProvider.overrideWith(() => _TestAccount(account)),
            connectedAccountRepositoryProvider.overrideWithValue(
              _ValuationAccountRepo(200, '[]'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    },
  );
}
