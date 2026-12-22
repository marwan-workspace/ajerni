import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/connected_account_config.dart';
import 'repository_providers.dart';
import '../../features/auth/connected_account_screen.dart';

enum SignInOutcome { signedIn, needsProfile }

/// Staff accounts only sign in through Admin sign in, and the other
/// sign-ins refuse them.
class WrongAccountType implements Exception {
  const WrongAccountType(this.actual);
  final UserRole actual;
}

UserRole roleFromBackend(String role) => switch (role) {
  'lessor' => UserRole.owner,
  'admin' => UserRole.admin,
  _ => UserRole.tenant,
};

class AuthController extends StateNotifier<AppUser> {
  final AuthRepository _repo;
  final Ref _ref;
  int _generation = 0;
  AuthController(this._repo, this._ref) : super(AppUser.guest);

  void _clearPendingProfile() => state = AppUser.guest;

  void syncProfile(ConnectedProfile? profile) {
    if (profile == null) {
      _generation++;
      state = AppUser.guest;
      return;
    }
    state = _userFrom(profile, state.id == profile.id ? state.role : null);
  }

  /// True when signing in goes to the real backend instead of the mocks.
  bool get isConnected => _ref.read(connectedAccountsEnabledProvider);

  ConnectedAccountRepository get _account =>
      _ref.read(connectedAccountRepositoryProvider);

  Future<void> continueWithPhone(String phone) async {
    if (isConnected) throw const ConnectedApiException(401);
    state = await _repo.continueWithPhone(phone);
  }

  Future<void> continueAsRole(UserRole role) async {
    if (isConnected) throw const ConnectedApiException(401);
    state = await _repo.continueAsRole(role);
  }

  /// Signs in with the backend. One account serves both sides, so [role] only
  /// picks the interface (tenant or owner); it can be switched from Profile.
  /// Staff accounts must use the admin sign-in: a mismatch signs out and
  /// throws [WrongAccountType]. Bad credentials or network errors throw
  /// ConnectedApiException.
  Future<SignInOutcome> signIn(
    String email,
    String password, {
    required UserRole role,
  }) async {
    final generation = ++_generation;
    final controller = _ref.read(connectedAccountProvider.notifier);
    await controller.signIn(email, password);
    final profile = _ref.read(connectedAccountProvider)?.profile;
    // A sign-out started meanwhile wins over this late response.
    if (generation != _generation) throw const ConnectedApiException(401);
    // Accounts without a profile get the tenant role once provisioned.
    final actual = profile == null
        ? UserRole.tenant
        : roleFromBackend(profile.role);
    if ((actual == UserRole.admin) != (role == UserRole.admin)) {
      await controller.signOut();
      throw WrongAccountType(actual);
    }
    if (profile == null) return SignInOutcome.needsProfile;
    state = _userFrom(profile, role);
    return SignInOutcome.signedIn;
  }

  /// Creates the Ajerni profile for a freshly registered account.
  Future<void> provision(String fullName) async {
    final generation = _generation;
    await _ref.read(connectedAccountProvider.notifier).provision(fullName);
    final profile = _ref.read(connectedAccountProvider)?.profile;
    if (generation != _generation || profile == null) {
      throw const ConnectedApiException(401);
    }
    state = _userFrom(profile);
  }

  /// Saves the display name on the backend. The phone number has no backend
  /// field, so it stays a local-only detail.
  Future<void> renameProfile(String fullName) =>
      _ref.read(connectedAccountProvider.notifier).rename(state.id, fullName);

  /// Abandons a sign-in that stopped at profile creation.
  Future<void> cancelSignIn() {
    _generation++;
    return _ref.read(connectedAccountProvider.notifier).signOut();
  }

  /// Reopens the saved session on launch, if there is one.
  Future<void> restore() async {
    if (!isConnected) return;
    await _ref.read(connectedAccountProvider.notifier).restore();
  }

  /// Runs a private backend call. If the server rejects the session (401)
  /// the person is signed out locally so the app returns to the welcome screen.
  Future<T> authenticated<T>(
    Future<T> Function(ConnectedAccountRepository account) action,
  ) async {
    final generation = _generation;
    try {
      return await _ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => action(_account));
    } on ConnectedApiException catch (error) {
      if (error.status == 401 && generation == _generation) logOut();
      rethrow;
    }
  }

  Future<bool> signInAdmin(String email, String password) async {
    if (isConnected) {
      try {
        await signIn(email, password, role: UserRole.admin);
        return true;
      } on WrongAccountType {
        return false;
      }
    }
    final user = await _repo.signInAdmin(email, password);
    if (user != null) {
      state = user;
      return true;
    }
    return false;
  }

  Future<void> logOut() async {
    _generation++;
    state = AppUser.guest;
    if (isConnected) {
      await _ref.read(connectedAccountProvider.notifier).signOut();
    }
  }

  void switchRole(UserRole role) {
    if (isConnected) {
      final profile = _ref.read(connectedAccountProvider)?.profile;
      if (profile == null ||
          profile.id != state.id ||
          !profile.isLessor ||
          (role != UserRole.owner && role != UserRole.tenant)) {
        return;
      }
    }
    state = state.copyWith(role: role);
  }

  void updateProfile({required String name, required String phone}) {
    state = state.copyWith(
      name: name,
      initials: _initialsOf(name),
      phone: phone,
    );
  }

  static AppUser _userFrom(ConnectedProfile profile, [UserRole? role]) =>
      AppUser(
        id: profile.id,
        name: profile.fullName,
        initials: _initialsOf(profile.fullName),
        phone: '',
        // Only a lessor can choose a different marketplace view.
        role: profile.isLessor && role == UserRole.tenant
            ? UserRole.tenant
            : roleFromBackend(profile.role),
      );

  static String _initialsOf(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words.first.substring(0, 1) + words.last.substring(0, 1))
        .toUpperCase();
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AppUser>((
  ref,
) {
  final auth = AuthController(ref.read(authRepositoryProvider), ref);
  if (ref.watch(connectedAccountsEnabledProvider)) {
    final current = ref.read(connectedAccountProvider)?.profile;
    if (current != null) auth.syncProfile(current);
    ref.listen(connectedAccountProvider, (previous, next) {
      if (next != null && next.profile == null) {
        // Pending provisioning is a new session, not the previous user.
        auth._clearPendingProfile();
      } else {
        auth.syncProfile(next?.profile);
      }
    });
  }
  return auth;
});
