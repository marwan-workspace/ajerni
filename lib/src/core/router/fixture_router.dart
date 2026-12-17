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

GoRouter fixtureRouter(Ref ref) {
  return GoRouter(
    initialLocation: '/welcome',
    routes: [
      GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
      GoRoute(
        path: '/login',
        builder: (c, s) =>
            LoginScreen(role: (s.extra as UserRole?) ?? UserRole.tenant),
      ),
      if (kDevAdminEnabled)
        GoRoute(
          path: '/admin-login',
          builder: (c, s) => const AdminLoginScreen(),
        ),
      GoRoute(path: '/entering', builder: (c, s) => const BrandRevealScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (c, s) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/notifications',
                builder: (c, s) => const NotificationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rentals',
                builder: (c, s) => const RentalsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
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
        builder: (c, s) => const CreateListingScreen(),
      ),
      GoRoute(
        path: '/edit-listing/:id',
        builder: (c, s) =>
            CreateListingScreen(listingId: s.pathParameters['id']!),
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
        builder: (c, s) => const MyListingsScreen(),
      ),
      GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
      if (kDevAdminEnabled)
        GoRoute(
          path: '/admin',
          redirect: (_, _) =>
              ref.read(authControllerProvider).role == UserRole.admin
              ? null
              : '/admin-login',
          builder: (c, s) => const AdminHomeScreen(),
        ),
    ],
  );
}
