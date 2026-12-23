import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../widgets/connected_shell.dart';
import 'fixture_router.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/settings_screen.dart';
import '../../features/verify/identity_simulated_screen.dart';
import '../../features/copilot/copilot_bubble.dart';
import '../../features/contract/verify_contract_code_screen.dart';
import '../../features/listing/search_filters_screen.dart';

import '../../features/admin/connected_admin_screen.dart';
import '../../features/auth/market_login_screen.dart';
import '../../data/models/app_user.dart';
import '../widgets/brand_reveal_screen.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../../features/auth/connected_account_screen.dart';
import '../../features/listing/public_discovery_screen.dart';
import '../../features/listing/listing_comparison_screen.dart';
import '../../features/listing/connected_saved_searches_screen.dart';
import '../../features/listing/connected_owner_listings_screen.dart';
import '../../features/notifications/connected_inbox_screen.dart';
import '../../features/offer/connected_rental_offers_screen.dart';
import '../../features/communication/connected_messages_screen.dart';
import '../../features/communication/connected_viewings_screen.dart';
import '../../features/contract/connected_contracts_screen.dart';
import '../../features/rentals/connected_tenancy_screen.dart';
import '../../data/repositories/tenancy_repository.dart';

// Keep the historical journey available to explicit debug builds and tests.
final fixtureModeProvider = Provider<bool>(
  (_) => const bool.fromEnvironment('AJERNI_FIXTURES'),
);

final routerProvider = Provider<GoRouter>((ref) {
  if (ref.watch(connectedApiUrlProvider).isNotEmpty) {
    final router = GoRouter(
      initialLocation: ref.watch(connectedAuthConfigProvider).isEnabled ? '/welcome' : '/browse',
      routes: [
        if (ref.watch(connectedAuthConfigProvider).isEnabled) ...[
          GoRoute(path: '/welcome', builder: (_, _) => const _WelcomeGate()),
          GoRoute(path: '/admin-login', redirect: (_, _) => '/login'),
          GoRoute(path: '/login', builder: (_, state) => MarketLoginScreen(role: state.extra is UserRole ? state.extra as UserRole : UserRole.tenant)),
          GoRoute(path: '/entering', builder: (_, _) => const BrandRevealScreen()),
          GoRoute(path: '/home', redirect: (_, _) => '/browse'),
        ],
        GoRoute(
          path: '/browse',
          builder: (context, state) {
            final selection = state.extra;
            if (selection is! ({String owner, PublicListingQuery filters})) {
              return ConnectedShell(explore: state.uri.queryParameters['explore'] == '1');
            }
            return Consumer(
              builder: (context, ref, _) {
                final profile = ref.watch(connectedAccountProvider)?.profile;
                return profile != null && profile.id == selection.owner
                    ? ConnectedShell(
                        key: ObjectKey(selection.filters),
                        // A lessor may have the owner dashboard as their Home.
                        explore: profile.isLessor,
                        initialQuery: selection.filters,
                      )
                    : const ConnectedShell();
              },
            );
          },
          routes: [
            if (ref.watch(connectedAuthConfigProvider).isEnabled)
              GoRoute(
                path: 'account',
                builder: (context, state) => const ConnectedAccountScreen(),
                routes: [
                  GoRoute(path: 'edit', builder: (_, _) => const _PrivateScreen(child: EditProfileScreen())),
                  if(kDebugMode && const bool.fromEnvironment('AJERNI_DEMO_IDENTITY'))
                    GoRoute(path: 'identity', builder: (_, _) => const _PrivateScreen(child: IdentitySimulatedScreen())),
                  GoRoute(
                    path: 'settings',
                    builder: (_, _) => const _PrivateScreen(
                      child: SettingsScreen(connected: true),
                    ),
                  ),
                  GoRoute(
                    path: 'verify-contract',
                    builder: (_, state) => _PrivateScreen(
                      child: VerifyContractCodeScreen(
                        connected: true,
                        initialCode: state.uri.queryParameters['code'],
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'copilot',
                    builder: (_, _) => Consumer(
                      builder: (context, ref, _) {
                        final actor =
                            ref.watch(connectedAccountProvider)?.profile?.id;
                        return actor == null
                            ? const ConnectedAccountScreen()
                            : CopilotScreen(actor: actor);
                      },
                    ),
                  ),
                  GoRoute(path: 'admin', builder: (_, _) => const ConnectedAdminScreen()),
                  GoRoute(
                    path: 'tenancy/:area',
                    builder: (context, state) => ConnectedTenancyScreen(
                      area: TenancyArea.values.firstWhere(
                        (area) => area.name == state.pathParameters['area'],
                        orElse: () => TenancyArea.maintenance,
                      ),
                      contract: state.uri.queryParameters['contract'],
                    ),
                    routes: [
                      GoRoute(
                        path: ':item',
                        builder: (context, state) => ConnectedTenancyScreen(
                          area: TenancyArea.values.firstWhere(
                            (area) => area.name == state.pathParameters['area'],
                            orElse: () => TenancyArea.maintenance,
                          ),
                          item: state.pathParameters['item'],
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'saved',
                    builder: (context, state) =>
                        const ConnectedFavoritesScreen(),
                  ),
                  GoRoute(
                    path: 'searches',
                    builder: (context, state) =>
                        const ConnectedSavedSearchesScreen(),
                  ),
                  GoRoute(
                    path: 'listings',
                    builder: (context, state) =>
                        const ConnectedOwnerListingsScreen(),
                  ),
                  GoRoute(
                    path: 'contracts',
                    builder: (context, state) =>
                        const ConnectedContractsScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => ConnectedContractsScreen(
                          id: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'notifications',
                    builder: (context, state) => const ConnectedInboxScreen(),
                    routes: [
                      GoRoute(
                        path: 'viewings/:id',
                        builder: (context, state) => ConnectedViewingsScreen(
                          viewingId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'offers',
                    builder: (context, state) =>
                        const ConnectedRentalOffersScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) =>
                            ConnectedRentalOffersScreen(
                              id: state.pathParameters['id'],
                            ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'messages',
                    builder: (context, state) =>
                        const ConnectedMessagesScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => ConnectedMessagesScreen(
                          id: state.pathParameters['id'],
                        ),
                        routes: [
                          GoRoute(
                            path: 'viewings',
                            builder: (context, state) =>
                                ConnectedViewingsScreen(
                                  conversationId: state.pathParameters['id'],
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            GoRoute(
              path: 'filters',
              builder: (context, state) => SearchFiltersScreen.connected(
                initialQuery: state.extra is PublicListingQuery
                    ? state.extra as PublicListingQuery
                    : const PublicListingQuery(),
              ),
            ),
            GoRoute(
              path: 'compare',
              builder: (context, state) => const ListingComparisonScreen(),
            ),
            GoRoute(
              path: ':id',
              builder: (context, state) =>
                  PublicListingDetailScreen(id: state.pathParameters['id']!),
            ),
          ],
        ),
      ],
    );
    ref.onDispose(router.dispose);
    return router;
  }

  final router = kDebugMode && ref.watch(fixtureModeProvider)
      ? fixtureRouter(ref)
      : GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      context.t('configurationUnavailable'),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
  ref.onDispose(router.dispose);
  return router;
});

class _WelcomeGate extends ConsumerWidget {
  const _WelcomeGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restore = ref.watch(connectedSessionRestoreProvider);
    final account = ref.watch(connectedAccountProvider);
    if (restore.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (account != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          final target = account.profile == null
              ? '/browse/account'
              : account.profile!.role == 'admin'
              ? '/browse/account/admin'
              : '/browse';
          context.go(target);
        }
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return const WelcomeScreen(connected: true);
  }
}

class _PrivateScreen extends ConsumerWidget {
  const _PrivateScreen({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(connectedAccountProvider)?.profile?.id;
    if (actor == null) return const ConnectedAccountScreen();
    return KeyedSubtree(key: ValueKey(actor), child: child);
  }
}
