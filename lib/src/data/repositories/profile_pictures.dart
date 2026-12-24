import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/auth_controller.dart';
import 'connected_accounts.dart';
import 'connected_api.dart';

const profilePictureSourceLimit = 512 * 1024;

/// Account pictures. The backend shows one only to its owner and to people who
/// share a conversation with them.
class ProfilePicturesRepository {
  const ProfilePicturesRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<Uint8List> read(String personId) async {
    final response = await _account.sendAuthenticated('GET', ['profiles', personId, 'picture']);
    if (response.statusCode != 200) throw ConnectedApiException(response.statusCode);
    return response.bodyBytes;
  }

  Future<ConnectedProfile> save(Uint8List bytes, String type) async => ConnectedProfile.fromJson(
    readApiObject(
      await _account.sendAuthenticated(
        'PUT',
        ['profiles', 'me', 'picture'],
        body: {'contentType': type, 'image': base64Encode(bytes)},
      ),
    ),
  );

  Future<ConnectedProfile> remove() async =>
      ConnectedProfile.fromJson(readApiObject(await _account.sendAuthenticated('DELETE', ['profiles', 'me', 'picture'])));
}

/// One download per picture version, forgotten when the account changes. A
/// failure is not kept, so the next screen tries again.
final profilePictureProvider = FutureProvider.autoDispose.family<Uint8List, ({String person, String version})>((
  ref,
  picture,
) async {
  ref.watch(authControllerProvider.select((user) => user.id));
  final bytes = await ref
      .read(authControllerProvider.notifier)
      .authenticated((account) => ProfilePicturesRepository(account).read(picture.person));
  ref.keepAlive();
  return bytes;
});
