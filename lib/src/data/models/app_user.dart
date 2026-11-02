enum UserRole { tenant, owner, admin, guest }

class AppUser {
  final String id;
  final String name;
  final String initials;
  final String phone;
  final UserRole role;

  const AppUser({
    required this.id,
    required this.name,
    required this.initials,
    required this.phone,
    required this.role,
  });

  AppUser copyWith({String? name, String? initials, String? phone, UserRole? role}) => AppUser(
        id: id,
        name: name ?? this.name,
        initials: initials ?? this.initials,
        phone: phone ?? this.phone,
        role: role ?? this.role,
      );

  static const guest = AppUser(id: '', name: '', initials: '', phone: '', role: UserRole.guest);
}
