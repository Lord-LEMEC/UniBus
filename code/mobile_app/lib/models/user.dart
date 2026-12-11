/// Rôles définis par le cahier (4.1) : ADMIN, DRIVER, STUDENT.
enum UserRole {
  admin('ADMIN'),
  driver('DRIVER'),
  student('STUDENT');

  const UserRole(this.code);
  final String code;

  static UserRole parse(String? value) => UserRole.values.firstWhere(
        (r) => r.code == value?.toUpperCase(),
        orElse: () => UserRole.student,
      );
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;

  /// Nom affiché, sans étiquette de test en tête (« [DEMO] Étudiant »).
  String get displayName {
    final clean = name.trim().replaceFirst(RegExp(r'^\[[^\]]*\]\s*'), '');
    return clean.isEmpty ? name.trim() : clean;
  }

  String get firstName => displayName.split(RegExp(r'\s+')).first;

  String get initials {
    final parts = displayName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'].toString(),
        name: (json['name'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        role: UserRole.parse(json['role'] as String?),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role.code,
      };
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final AppUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
      );
}
