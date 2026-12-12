import 'package:flutter/widgets.dart' show ObjectKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_controller.dart';
import '../widgets/app_shell.dart';
import '../widgets/brand_reveal_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/admin_login_screen.dart';
import '../../data/mock/dev_admin_credentials.dart';
import '../../data/models/app_user.dart';
import '../../features/home/home_screen.dart';
import '../../features/listing/listing_details_screen.dart';
import '../../features/listing/create_listing_screen.dart';
import '../../features/listing/search_filters_screen.dart';
import '../../features/offer/make_offer_screen.dart';
import '../../features/offer/owner_offer_screen.dart';
import '../../features/offer/counter_offer_screen.dart';
import '../../features/verify/verify_identity_screen.dart';
import '../../features/contract/create_contract_from_listing_screen.dart';
import '../../features/contract/review_contract_screen.dart';
import '../../features/contract/sign_contract_screen.dart';
import '../../features/contract/signed_contract_screen.dart';
import '../../features/contract/verify_contract_code_screen.dart';
import '../../features/rentals/rentals_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/my_listings_screen.dart';
import '../../features/profile/settings_screen.dart';
import '../../features/admin/admin_home_screen.dart';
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

/// Tab roots (Home, Messages, My rentals, Profile) live inside a
/// [StatefulShellRoute] so each keeps its own back stack. Every other
/// screen — the rental journey, listing flows, admin — is a top-level
/// route pushed on the root navigator, which is why it correctly covers
/// the floating tab bar and pops back to the right tab.
final routerProvider = Provider<GoRouter>((ref) {
  if (ref.watch(connectedApiUrlProvider).isNotEmpty) {
    final router = GoRouter(
      initialLocation: '/browse',
      routes: [
        GoRoute(
          path: '/browse',
          builder: (context, state) {
            final selection = state.extra;
            if (selection is! ({String owner, PublicListingQuery filters})) {
              return const PublicDiscoveryScreen();
            }
            return Consumer(
              builder: (context, ref, _) {
                final owner = ref.watch(connectedAccountProvider)?.profile?.id;
                return owner == selection.owner
                    ? PublicDiscoveryScreen(
                        key: ObjectKey(selection.filters),
                        initialQuery: selection.filters,
                      )
                    : const PublicDiscoveryScreen();
              },
            );
          },
          routes: [
            if (ref.watch(connectedAuthConfigProvider).isEnabled)
              GoRoute(
                path: 'account',
                builder: (context, state) => const ConnectedAccountScreen(),
                routes: [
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
                    builder: (context, state) => const ConnectedFavoritesScreen(),
                  ),
                  GoRoute(
                    path: 'searches',
                    builder: (context, state) => const ConnectedSavedSearchesScreen(),
                  ),
                  GoRoute(
                    path: 'listings',
                    builder: (context, state) =>
                        const ConnectedOwnerListingsScreen(),
                  ),
                  GoRoute(
                    path: 'contracts',
                    builder: (context, state) => const ConnectedContractsScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => ConnectedContractsScreen(id: state.pathParameters['id']),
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
                    builder: (context, state) => const ConnectedRentalOffersScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) =>
                            ConnectedRentalOffersScreen(id: state.pathParameters['id']),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'messages',
                    builder: (context, state) => const ConnectedMessagesScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) =>
                            ConnectedMessagesScreen(id: state.pathParameters['id']),
                        routes: [
                          GoRoute(
                            path: 'viewings',
                            builder: (context, state) => ConnectedViewingsScreen(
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
  return GoRouter(
    initialLocation: '/welcome',
    routes: [
      GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
      GoRoute(
        path: '/login',
        builder: (c, s) => LoginScreen(role: (s.extra as UserRole?) ?? UserRole.tenant),
      ),
      if (kDevAdminEnabled)
        GoRoute(path: '/admin-login', builder: (c, s) => const AdminLoginScreen()),
      GoRoute(path: '/entering', builder: (c, s) => const BrandRevealScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (c, s) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/notifications', builder: (c, s) => const NotificationsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/rentals', builder: (c, s) => const RentalsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (c, s) => const ProfileScreen()),
          ]),
        ],
      ),
      GoRoute(path: '/details/:id', builder: (c, s) => ListingDetailsScreen(listingId: s.pathParameters['id']!)),
      GoRoute(path: '/make-offer/:id', builder: (c, s) => MakeOfferScreen(listingId: s.pathParameters['id']!)),
      GoRoute(path: '/create-contract/:id', builder: (c, s) => CreateContractFromListingScreen(listingId: s.pathParameters['id']!)),
      GoRoute(path: '/owner-offer', builder: (c, s) => const OwnerOfferScreen()),
      GoRoute(path: '/counter-offer', builder: (c, s) => const CounterOfferScreen()),
      GoRoute(path: '/verify', builder: (c, s) => const VerifyIdentityScreen()),
      GoRoute(path: '/review', builder: (c, s) => const ReviewContractScreen()),
      GoRoute(path: '/sign', builder: (c, s) => const SignContractScreen()),
      GoRoute(path: '/signed', builder: (c, s) => const SignedContractScreen()),
      GoRoute(path: '/create-listing', builder: (c, s) => const CreateListingScreen()),
      GoRoute(path: '/edit-listing/:id', builder: (c, s) => CreateListingScreen(listingId: s.pathParameters['id']!)),
      GoRoute(path: '/search-filters', builder: (c, s) => const SearchFiltersScreen()),
      GoRoute(path: '/verify-contract', builder: (c, s) => const VerifyContractCodeScreen()),
      GoRoute(path: '/edit-profile', builder: (c, s) => const EditProfileScreen()),
      GoRoute(path: '/my-listings', builder: (c, s) => const MyListingsScreen()),
      GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
      if (kDevAdminEnabled)
        GoRoute(
          path: '/admin',
          redirect: (_, _) => ref.read(authControllerProvider).role == UserRole.admin
              ? null
              : '/admin-login',
          builder: (c, s) => const AdminHomeScreen(),
        ),
    ],
  );
});
