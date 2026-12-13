import '../models/app_user.dart';
import '../mock/dev_admin_credentials.dart';

abstract class AuthRepository {
  Future<AppUser> continueWithPhone(String phone);
  Future<AppUser> continueAsRole(UserRole role);
  Future<AppUser?> signInAdmin(String email, String password);
}

class MockAuthRepository implements AuthRepository {
  @override
  Future<AppUser> continueWithPhone(String phone) async {
    return AppUser(id: 'u_layla', name: 'Layla Haddad', initials: 'LH', phone: phone, role: UserRole.tenant);
  }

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
    if (kDevAdminEnabled &&
        password.trim().isNotEmpty &&
        email.trim().toLowerCase() == kDevAdminEmail &&
        password == kDevAdminPassword) {
      return const AppUser(id: 'u_admin', name: 'Admin', initials: 'AD', phone: '', role: UserRole.admin);
    }
    return null;
  }
}
