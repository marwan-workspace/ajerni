import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/connected_api.dart';
import 'auth_controller.dart';

/// The listings the person saved. With a real account the backend is the
/// source of truth and a heart only fills once the server confirms it; in mock
/// mode the set simply lives in memory.
class FavoritesController extends StateNotifier<Set<String>> {
  FavoritesController(this._ref, {required bool signedIn}) : super(const {}) {
    if (signedIn && _auth.isConnected) _load();
  }

  final Ref _ref;
  final Set<String> _pending = {};

  AuthController get _auth => _ref.read(authControllerProvider.notifier);

  Future<void> _load() async {
    final ids = <String>{};
    try {
      String? cursor;
      for (var page = 0; page < 20; page++) {
        final data = await _auth.authenticated(
          (account) async => readApiObject(
            await account.sendAuthenticated('GET', ['favorites'], query: {'limit': '50', 'cursor': ?cursor}),
          ),
        );
        for (final row in data['items'] as List<dynamic>) {
          ids.add((row as Map<String, dynamic>)['id'] as String);
        }
        cursor = data['nextCursor'] as String?;
        if (cursor == null) break;
      }
      if (mounted) state = ids;
    } catch (_) {
      // The hearts stay empty until the next attempt; saving still works.
    }
  }

  /// Saves or removes [listingId]. Returns false if the backend refused.
  Future<bool> toggle(String listingId) async {
    if (_pending.contains(listingId)) return true;
    final saved = !state.contains(listingId);
    if (_auth.isConnected) {
      _pending.add(listingId);
      try {
        await _auth.authenticated((account) async {
          final response = await account.sendAuthenticated(saved ? 'PUT' : 'DELETE', ['favorites', listingId]);
          if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
        });
      } catch (_) {
        return false;
      } finally {
        _pending.remove(listingId);
      }
    }
    if (!mounted) return true;
    state = saved ? {...state, listingId} : ({...state}..remove(listingId));
    return true;
  }
}

final favoritesProvider = StateNotifierProvider<FavoritesController, Set<String>>((ref) {
  // A new person signing in (or out) starts from their own saved list.
  final userId = ref.watch(authControllerProvider.select((user) => user.id));
  return FavoritesController(ref, signedIn: userId.isNotEmpty);
});
