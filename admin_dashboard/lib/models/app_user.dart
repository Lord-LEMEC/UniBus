import 'enums.dart';

/// Utilisateur du système (table `users` + `students`/`drivers`).
/// Côté admin, on gère les étudiants et les chauffeurs.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.phone,
    this.studentNumber,
    this.licenseNumber,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final ActivityStatus status;
  final String? phone;

  /// Numéro étudiant (si role == student).
  final String? studentNumber;

  /// Numéro de permis (si role == driver).
  final String? licenseNumber;

  final DateTime createdAt;

  AppUser copyWith({
    String? name,
    String? email,
    ActivityStatus? status,
    String? phone,
    String? studentNumber,
    String? licenseNumber,
  }) {
    return AppUser(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role,
      status: status ?? this.status,
      phone: phone ?? this.phone,
      studentNumber: studentNumber ?? this.studentNumber,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      createdAt: createdAt,
    );
  }
}
