import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';
import 'package:ajerni_app/src/core/widgets/connected_shell.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/listing/public_discovery_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Owner extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('owner', 'Synthetic', 'lessor', true),
  );
}

void main() {
  testWidgets(
    'saved search opens Explore for its owner only and Back returns home',
    (tester) async {
      SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
      const base = 'https://api.ajerni.test/api/v1';
      final requests = <Uri>[];
      final api = ConnectedApi(
        base,
        MockClient((request) async {
          requests.add(request.url);
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }),
      );
      final container = ProviderContainer(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(base),
          connectedApiProvider.overrideWithValue(api),
          connectedAuthConfigProvider.overrideWithValue(
            const ConnectedAuthConfig(
              'https://auth.ajerni.test',
              'sb_publishable_fixture',
            ),
          ),
          connectedAccountProvider.overrideWith(_Owner.new),
          connectedSessionRestoreProvider.overrideWith((_) async {}),
        ],
      );
      addTearDown(container.dispose);
      final router = container.read(routerProvider);
      const filters = PublicListingQuery(city: 'Amman', max: '350.125');
      router.go('/browse', extra: (owner: 'owner', filters: filters));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AjerniApp(),
        ),
      );
      await tester.pumpAndSettle();
      ConnectedShell shell() =>
          tester.widget<ConnectedShell>(find.byType(ConnectedShell));
      expect(shell().explore, isTrue);
      expect(find.byType(PublicDiscoveryScreen), findsOneWidget);
      expect(
        requests.any(
          (uri) =>
              uri.queryParameters['city'] == 'Amman' &&
              uri.queryParameters.containsValue('350.125'),
        ),
        isTrue,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(shell().explore, isFalse);
      expect(shell().initialQuery.city, isEmpty);
      requests.clear();
      router.go('/browse', extra: (owner: 'someone-else', filters: filters));
      await tester.pumpAndSettle();
      expect(shell().initialQuery.city, isEmpty);
      expect(
        requests.any((uri) => uri.queryParameters.containsValue('Amman')),
        isFalse,
      );
    },
  );
}
