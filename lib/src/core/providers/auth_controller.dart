import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/connected_accounts.dart';
import '../notifications/push_notification_service.dart';
import 'repository_providers.dart';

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
  UserRole _chosenRole = UserRole.tenant;
  Future<void> _signingOut = Future.value();
  AuthController(this._repo, this._ref) : super(AppUser.guest);

  /// True when signing in goes to the real backend instead of the mocks.
  bool get isConnected => _ref.read(connectedAccountsEnabledProvider);

  ConnectedAccountRepository get _account =>
      _ref.read(connectedAccountRepositoryProvider);

  Future<void> continueAsRole(UserRole role) async {
    state = await _repo.continueAsRole(role);
  }

  /// Signs in with the backend. One account serves both sides, so [role] only
  /// picks the interface (tenant or owner); it can be switched from Profile.
  /// Staff accounts open the staff area from either sign-in. An ordinary
  /// account on the admin sign-in is signed out with [WrongAccountType]. Bad
  /// credentials or network errors throw ConnectedApiException.
  Future<SignInOutcome> signIn(
    String email,
    String password, {
    required UserRole role,
  }) async {
    final generation = ++_generation;
    await _signingOut;
    final profile = await _account.signIn(email, password);
    // A sign-out started meanwhile wins over this late response.
    if (generation != _generation) throw const ConnectedApiException(401);
    // Accounts without a profile get the tenant role once provisioned.
    final actual = profile == null
        ? UserRole.tenant
        : roleFromBackend(profile.role);
    if (role == UserRole.admin && actual != UserRole.admin) {
      await _account.signOut();
      throw WrongAccountType(actual);
    }
    _chosenRole = role;
    if (profile == null) return SignInOutcome.needsProfile;
    state = _userFrom(profile, actual == UserRole.admin ? actual : role);
    return SignInOutcome.signedIn;
  }

  /// Creates the Ajerni profile for a freshly registered account.
  Future<void> provision(String fullName) async {
    final generation = _generation;
    final profile = await _account.provision(fullName);
    if (generation == _generation) state = _userFrom(profile, _chosenRole);
  }

  /// Abandons a sign-in that stopped at profile creation.
  Future<void> cancelSignIn() {
    _generation++;
    return _account.signOut();
  }

  /// Reopens the saved session on launch, if there is one.
  Future<void> restore() async {
    if (!isConnected) return;
    final generation = _generation;
    final restored = await _account.restore();
    final profile = restored?.profile;
    if (generation == _generation && profile != null) {
      state = _userFrom(profile);
    }
  }

  /// Runs a private backend call. If the server rejects the session (401)
  /// the person is signed out locally so the app returns to the welcome screen.
  Future<T> authenticated<T>(
    Future<T> Function(ConnectedAccountRepository account) action,
  ) async {
    final generation = _generation;
    try {
      final result = await action(_account);
      if (_generation != generation) throw const ConnectedApiException(401);
      return result;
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

  void logOut() {
    _generation++;
    if (isConnected) _signingOut = _endSession();
    _ref.read(guestBrowsingProvider.notifier).state = false;
    state = AppUser.guest;
  }

  /// This phone stops getting the account's notifications before the session
  /// that is allowed to say so ends.
  Future<void> _endSession() async {
    if (_ref.read(pushConfigProvider).isConfigured) {
      try {
        await _ref
            .read(pushNotificationControllerProvider.notifier)
            .prepareSignOut()
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Signing out must work without the notification service.
      }
    }
    await _account.signOut();
  }

  void switchRole(UserRole role) => state = state.copyWith(role: role);

  void updateProfile({required String name, required String phone}) {
    state = state.copyWith(
      name: name,
      initials: initialsOf(name),
      phone: phone,
    );
  }

  void updatePicture(String? picture) => state = state.withPicture(picture);

  static AppUser _userFrom(ConnectedProfile profile, [UserRole? role]) =>
      AppUser(
        id: profile.id,
        name: profile.fullName,
        initials: initialsOf(profile.fullName),
        phone: '',
        role: role ?? roleFromBackend(profile.role),
        picture: profile.avatarUrl,
      );
}

/// True after choosing to look around without an account. Signing out, or a
/// session the server rejects, still goes back to the welcome screen.
final guestBrowsingProvider = StateProvider<bool>((ref) => false);

/// True while a visitor without an account is looking around the real app.
final isGuestProvider = Provider<bool>(
  (ref) =>
      ref.watch(connectedAccountsEnabledProvider) &&
      ref.watch(authControllerProvider.select((user) => user.role == UserRole.guest)),
);

/// Reopens a saved session at launch. Offline or expired just stays signed
/// out, and a slow server never holds the welcome screen back for long.
final sessionRestoreProvider = FutureProvider<void>((ref) async {
  try {
    await ref.read(authControllerProvider.notifier).restore().timeout(const Duration(seconds: 5));
  } catch (_) {}
});

final authControllerProvider = StateNotifierProvider<AuthController, AppUser>(
  (ref) => AuthController(ref.read(authRepositoryProvider), ref),
);
