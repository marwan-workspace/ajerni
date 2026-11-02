import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/auth_repository.dart';
import 'repository_providers.dart';

class AuthController extends StateNotifier<AppUser> {
  final AuthRepository _repo;
  AuthController(this._repo) : super(AppUser.guest);

  Future<void> continueWithPhone(String phone) async {
    state = await _repo.continueWithPhone(phone);
  }

  Future<void> continueAsRole(UserRole role) async {
    state = await _repo.continueAsRole(role);
  }

  Future<bool> signInAdmin(String email, String password) async {
    final user = await _repo.signInAdmin(email, password);
    if (user != null) {
      state = user;
      return true;
    }
    return false;
  }

  void logOut() => state = AppUser.guest;

  void switchRole(UserRole role) => state = state.copyWith(role: role);

  void updateProfile({required String name, required String phone}) {
    state = state.copyWith(name: name, initials: _initialsOf(name), phone: phone);
  }

  static String _initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words.first.substring(0, 1) + words.last.substring(0, 1)).toUpperCase();
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AppUser>(
  (ref) => AuthController(ref.read(authRepositoryProvider)),
);
