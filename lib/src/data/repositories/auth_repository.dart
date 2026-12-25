import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../mock/dev_admin_credentials.dart';

abstract class AuthRepository {
  Future<AppUser> continueAsRole(UserRole role);
  Future<AppUser?> signInAdmin(String email, String password);
}

class MockAuthRepository implements AuthRepository {
  @override
  Future<AppUser> continueAsRole(UserRole role) async {
    if (role == UserRole.owner) {
      // id matches the ownerId on the seeded mock listings (mock_listings.dart)
      // so "My listings" shows this account's real listing, not an empty state.
      return const AppUser(id: 'u_ahmad', name: 'Ahmad Khaled', initials: 'AK', phone: '+962 7 9999 0000', role: UserRole.owner);
    }
    return const AppUser(id: 'u_layla', name: 'Layla Haddad', initials: 'LH', phone: '+962 7 9999 0001', role: UserRole.tenant);
  }

  @override
  Future<AppUser?> signInAdmin(String email, String password) async {
    // The sample staff login only exists in development builds.
    if (kDebugMode && email.trim().toLowerCase() == kDevAdminEmail && password == kDevAdminPassword) {
      return const AppUser(id: 'u_admin', name: 'Admin', initials: 'AD', phone: '', role: UserRole.admin);
    }
    return null;
  }
}
