enum UserRole { tenant, owner, admin, guest }

class AppUser {
  final String id;
  final String name;
  final String initials;
  final String phone;
  final UserRole role;

  /// Changes with every new picture; null when the person has none.
  final String? picture;

  const AppUser({
    required this.id,
    required this.name,
    required this.initials,
    required this.phone,
    required this.role,
    this.picture,
  });

  AppUser copyWith({String? name, String? initials, String? phone, UserRole? role}) => AppUser(
    id: id,
    name: name ?? this.name,
    initials: initials ?? this.initials,
    phone: phone ?? this.phone,
    role: role ?? this.role,
    picture: picture,
  );

  AppUser withPicture(String? picture) =>
      AppUser(id: id, name: name, initials: initials, phone: phone, role: role, picture: picture);

  static const guest = AppUser(id: '', name: '', initials: '', phone: '', role: UserRole.guest);
}

/// The first letters of a person's first and last names.
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.first.isEmpty) return '';
  return {words.first, words.last}.map((word) => String.fromCharCode(word.runes.first)).join().toUpperCase();
}
