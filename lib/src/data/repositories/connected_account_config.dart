import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'connected_api.dart';
import 'connected_account_repository.dart';

export 'connected_account_repository.dart';

/// Both marketplace and rental screens share one session and refresh queue.
final connectedAccountsEnabledProvider = Provider<bool>(
  (ref) =>
      ref.watch(connectedApiUrlProvider).isNotEmpty &&
      ref.watch(connectedAuthConfigProvider).isEnabled,
);
