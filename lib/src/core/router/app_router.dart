import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';
import '../widgets/app_shell.dart';
import '../widgets/brand_reveal_screen.dart';
import '../widgets/buttons.dart';
import '../widgets/common_widgets.dart';
import '../widgets/members_only.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/admin_login_screen.dart';
import '../../features/auth/connected_email_codes_screen.dart';
import '../../data/models/app_user.dart';
import '../../features/home/home_screen.dart';
import '../../features/listing/listing_details_screen.dart';
import '../../features/listing/create_listing_screen.dart';
import '../../features/listing/connected_listing_editor_screen.dart';
import '../../features/listing/connected_my_listings_screen.dart';
import '../../data/repositories/connected_accounts.dart';
import '../../data/repositories/tenancy_repository.dart' show TenancyArea;
import '../../features/listing/search_filters_screen.dart';
import '../../features/offer/make_offer_screen.dart';
import '../../features/offer/owner_offer_screen.dart';
import '../../features/offer/counter_offer_screen.dart';
import '../../features/offer/offer_screen.dart';
import '../../features/verify/verify_identity_screen.dart';
import '../../features/contract/create_contract_from_listing_screen.dart';
import '../../features/contract/review_contract_screen.dart';
import '../../features/contract/contract_screen.dart';
import '../../features/contract/connected_sign_screen.dart';
import '../../features/contract/property_history_screen.dart';
import '../../features/contract/sign_contract_screen.dart';
import '../../features/contract/signed_contract_screen.dart';
import '../../features/contract/verify_contract_code_screen.dart';
import '../../features/rentals/rentals_screen.dart';
import '../../features/rentals/tenancy_item_screen.dart';
import '../../features/rentals/tenancy_list_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/messages/messages_screen.dart';
import '../../features/messages/conversation_screen.dart';
import '../../features/messages/viewings_screen.dart';
import '../../features/profile/info_screens.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/my_listings_screen.dart';
import '../../features/copilot/copilot_bubble.dart';
import '../../features/notifications/inbox_screen.dart';
import '../../features/verify/identity_demo_screen.dart';
import '../../features/profile/saved_listings_screen.dart';
import '../../features/profile/saved_searches_screen.dart';
import '../../features/profile/settings_screen.dart';
import '../../features/valuation/price_estimate_screen.dart';
import '../../features/admin/admin_home_screen.dart';
import '../../features/admin/connected_admin_tabs.dart' show ConversationReportQueueScreen;
import '../../features/listing/compare_homes_screen.dart';
import '../../features/moderation/my_reports_screen.dart';
import '../../features/verify/ownership_checks_screen.dart';

/// Tab roots (Home, Messages, My rentals, Prices, Profile) live inside a
/// [StatefulShellRoute] so each keeps its own back stack. Every other
/// screen — the rental journey, listing flows, admin — is a top-level
/// route pushed on the root navigator, which is why it correctly covers
/// the floating tab bar and pops back to the right tab.
final routerProvider = Provider<GoRouter>((ref) {
  // Re-runs the redirect when someone signs in or out or changes role (e.g. a
  // saved session restored on launch). Not for a new name or phone number: a
  // refresh while Edit profile closes would open it again.
  final authChanges = ValueNotifier(0);
  // A retained route must never merge the previous account's cached pages
  // with a new account's refresh, or carry them to another record.
  Widget privatePage(GoRouterState route, Widget child) => Consumer(
    builder: (_, ref, child) {
      final actor = ref.watch(authControllerProvider.select((user) => user.id));
      return KeyedSubtree(key: ValueKey((actor, route.matchedLocation)), child: child!);
    },
    child: child,
  );
  final tabMenus = <_TabMenuObserver>[];
  StatefulShellBranch tab({required List<RouteBase> routes}) {
    final menu = _TabMenuObserver();
    tabMenus.add(menu);
    return StatefulShellBranch(routes: routes, observers: [menu]);
  }

  ref.listen(authControllerProvider.select((user) => (user.id, user.role)), (_, _) => authChanges.value++);
  final router = GoRouter(
    initialLocation: '/welcome',
    refreshListenable: authChanges,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      const open = {'/welcome', '/login', '/admin-login', '/signup', '/forgot-password'};
      if (auth.role == UserRole.guest &&
          ref.read(authControllerProvider.notifier).isConnected &&
          !open.contains(state.matchedLocation)) {
        // A rejected session signs the person out; send them back to the start.
        if (!ref.read(guestBrowsingProvider)) return '/welcome';
        // Someone looking around is asked to log in only for private pages.
        const browsing = {
          '/home', '/notifications', '/rentals', '/valuation', '/profile', //
          '/search-filters', '/help', '/privacy',
        };
        if (!browsing.contains(state.matchedLocation) && !state.matchedLocation.startsWith('/details/')) {
          return '/login';
        }
      }
      // Staff screens stay with staff; the backend checks every queue again.
      if (state.matchedLocation.startsWith('/admin') &&
          state.matchedLocation != '/admin-login' &&
          auth.role != UserRole.admin) {
        return '/welcome';
      }
      if (state.matchedLocation != '/welcome') return null;
      return switch (auth.role) {
        UserRole.guest => null,
        UserRole.admin => '/admin',
        _ => '/home',
      };
    },
    errorBuilder: (context, state) => Scaffold(
      body: EmptyState(
        icon: Icons.explore_off_outlined,
        title: context.t('pageNotFound'),
        action: SecondaryButton(
          label: context.t('goHome'),
          expand: false,
          onPressed: () => context.go('/welcome'),
        ),
      ),
    ),
    routes: [
      GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
      GoRoute(
        path: '/login',
        builder: (c, s) =>
            LoginScreen(role: (s.extra as UserRole?) ?? UserRole.tenant),
      ),
      GoRoute(
        path: '/admin-login',
        builder: (c, s) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (c, s) => ConnectedEmailCodesScreen(
          recovery: false,
          initialEmail: (s.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (c, s) => ConnectedEmailCodesScreen(
          recovery: true,
          initialEmail: (s.extra as String?) ?? '',
        ),
      ),
      GoRoute(path: '/entering', builder: (c, s) => const BrandRevealScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => ValueListenableBuilder<bool>(
          valueListenable: tabMenus[navigationShell.currentIndex].visible,
          builder: (context, menuOpen, _) => AppShell(navigationShell: navigationShell, menuOpen: menuOpen),
        ),
        branches: [
          tab(
            routes: [
              GoRoute(path: '/home', builder: (c, s) => const HomeScreen()),
            ],
          ),
          tab(
            routes: [
              GoRoute(
                path: '/notifications',
                builder: (c, s) => ref.read(connectedAccountsEnabledProvider)
                    ? MembersOnly(
                        icon: Icons.chat_bubble_outline,
                        reason: 'guestMessages',
                        child: privatePage(s, const ConnectedMessagesScreen()),
                      )
                    : const NotificationsScreen(),
              ),
            ],
          ),
          tab(
            routes: [
              GoRoute(
                path: '/rentals',
                builder: (c, s) => const MembersOnly(
                  icon: Icons.description_outlined,
                  reason: 'guestRentals',
                  child: RentalsScreen(),
                ),
              ),
            ],
          ),
          tab(
            routes: [
              GoRoute(
                path: '/valuation',
                builder: (c, s) => const MembersOnly(
                  icon: Icons.insights_outlined,
                  reason: 'guestPrices',
                  child: ValuationScreen(),
                ),
              ),
            ],
          ),
          tab(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (c, s) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/details/:id',
        builder: (c, s) =>
            ListingDetailsScreen(listingId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/make-offer/:id',
        builder: (c, s) => MakeOfferScreen(listingId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/create-contract/:id',
        builder: (c, s) =>
            CreateContractFromListingScreen(listingId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/owner-offer',
        builder: (c, s) => const OwnerOfferScreen(),
      ),
      GoRoute(
        path: '/counter-offer',
        builder: (c, s) => const CounterOfferScreen(),
      ),
      GoRoute(path: '/verify', builder: (c, s) => const VerifyIdentityScreen()),
      GoRoute(path: '/review', builder: (c, s) => const ReviewContractScreen()),
      GoRoute(path: '/sign', builder: (c, s) => const SignContractScreen()),
      GoRoute(path: '/signed', builder: (c, s) => const SignedContractScreen()),
      GoRoute(
        path: '/create-listing',
        builder: (c, s) => ref.read(connectedAccountsEnabledProvider)
            ? const ConnectedListingEditorScreen()
            : const CreateListingScreen(),
      ),
      GoRoute(
        path: '/edit-listing/:id',
        builder: (c, s) => ref.read(connectedAccountsEnabledProvider)
            ? ConnectedListingEditorScreen(listingId: s.pathParameters['id']!)
            : CreateListingScreen(listingId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/search-filters',
        builder: (c, s) => const SearchFiltersScreen(),
      ),
      GoRoute(
        path: '/verify-contract',
        builder: (c, s) => const VerifyContractCodeScreen(),
      ),
      GoRoute(
        path: '/edit-profile',
        builder: (c, s) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/my-listings',
        builder: (c, s) => ref.read(connectedAccountsEnabledProvider)
            ? const ConnectedMyListingsScreen()
            : const MyListingsScreen(),
      ),
      GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
      GoRoute(path: '/help', builder: (c, s) => const HelpScreen()),
      GoRoute(path: '/privacy', builder: (c, s) => const PrivacyScreen()),
      GoRoute(path: '/copilot', builder: (c, s) => const CopilotScreen()),
      GoRoute(path: '/inbox', builder: (c, s) => privatePage(s, const InboxScreen())),
      GoRoute(
        path: '/conversation/:id',
        builder: (c, s) => privatePage(s, ConversationScreen(conversationId: s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/conversation/:id/viewings',
        builder: (c, s) => privatePage(s, ViewingsScreen(conversationId: s.pathParameters['id']!)),
      ),
      GoRoute(path: '/viewings/:id', builder: (c, s) => privatePage(s, ViewingScreen(viewingId: s.pathParameters['id']!))),
      GoRoute(path: '/offers/:id', builder: (c, s) => privatePage(s, OfferScreen(offerId: s.pathParameters['id']!))),
      GoRoute(path: '/contracts/:id', builder: (c, s) => privatePage(s, ContractScreen(contractId: s.pathParameters['id']!))),
      GoRoute(
        path: '/contracts/:id/history',
        builder: (c, s) => PropertyHistoryScreen(contractId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/contracts/:id/sign/:version/:digest',
        builder: (c, s) => ConnectedSignScreen(
          contractId: s.pathParameters['id']!,
          versionId: s.pathParameters['version']!,
          digest: s.pathParameters['digest']!,
        ),
      ),
      GoRoute(
        path: '/contracts/:id/tenancy/:area',
        builder: (c, s) => privatePage(s, TenancyListScreen(
          contractId: s.pathParameters['id']!,
          area: TenancyArea.values.byName(s.pathParameters['area']!),
        )),
      ),
      GoRoute(
        path: '/tenancy/:area/:id',
        builder: (c, s) => privatePage(s, TenancyItemScreen(
          area: TenancyArea.values.byName(s.pathParameters['area']!),
          itemId: s.pathParameters['id']!,
        )),
      ),
      GoRoute(path: '/identity', builder: (c, s) => const IdentityDemoScreen()),
      GoRoute(path: '/saved-searches', builder: (c, s) => const SavedSearchesScreen()),
      GoRoute(path: '/saved-listings', builder: (c, s) => const SavedListingsScreen()),
      GoRoute(path: '/ownership', builder: (c, s) => const OwnershipChecksScreen()),
      GoRoute(
        path: '/ownership/:id',
        builder: (c, s) => IdentityDemoScreen.ownership(listingId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/compare', builder: (c, s) => const CompareHomesScreen()),
      GoRoute(path: '/reports', builder: (c, s) => const MyReportsScreen()),
      GoRoute(path: '/admin', builder: (c, s) => const AdminHomeScreen()),
      GoRoute(path: '/admin/identity', builder: (c, s) => const IdentityDemoScreen(reviewOnly: true)),
      GoRoute(path: '/admin/ownership', builder: (c, s) => const IdentityDemoScreen.ownershipQueue()),
      GoRoute(path: '/admin/conversation-reports', builder: (c, s) => const ConversationReportQueueScreen()),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    authChanges.dispose();
    for (final menu in tabMenus) {
      menu.visible.dispose();
    }
  });
  return router;
});

// A dropdown opens inside the tab navigator, below the shared floating controls.
class _TabMenuObserver extends NavigatorObserver {
  final visible = ValueNotifier(false);

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    final open = topRoute is PopupRoute;
    if (open != visible.value) visible.value = open;
  }
}
