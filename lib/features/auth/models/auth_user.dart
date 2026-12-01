class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  final String id;
  final String name;
  final String email;
  final String role;

  factory AuthUser.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid user in API response.');
    }
    final id = value['id'];
    final name = value['name'];
    final email = value['email'];
    final role = value['role'];
    if ([id, name, email, role].any((field) => field is! String) ||
        !const {'ADMIN', 'STAFF'}.contains(role)) {
      throw const FormatException('Invalid user in API response.');
    }
    return AuthUser(
      id: id as String,
      name: name as String,
      email: email as String,
      role: role as String,
    );
  }
}
