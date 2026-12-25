import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/app_user.dart' show initialsOf;
import '../../data/repositories/profile_pictures.dart';
import 'common_widgets.dart';

/// A person's picture, or their initials until it loads or if they have none.
class PersonAvatar extends ConsumerWidget {
  final String id;
  final String name;
  final String? picture;
  final double radius;
  const PersonAvatar({super.key, required this.id, required this.name, required this.picture, this.radius = 22});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = picture;
    final bytes = version == null
        ? null
        : ref.watch(profilePictureProvider((person: id, version: version))).valueOrNull;
    final initials = name.trim().isEmpty ? '?' : initialsOf(name);
    return ExcludeSemantics(
      child: AvatarInitials(initials: initials, radius: radius, image: bytes == null ? null : MemoryImage(bytes)),
    );
  }
}
