import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';

/// Short-hands every connected screen uses to talk to the real backend.
extension ConnectedCall on WidgetRef {
  bool get isConnected => read(authControllerProvider.notifier).isConnected;

  /// The signed-in person's profile id, empty when signed out.
  String get actorId => read(authControllerProvider).id;

  /// Runs a private backend request; a rejected session signs out locally.
  Future<T> connected<T>(Future<T> Function() action) =>
      read(authControllerProvider.notifier).authenticated((_) => action());
}
