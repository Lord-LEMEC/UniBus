/// Rôles d'utilisateur (cahier des charges, §4.1 : ADMIN, DRIVER, STUDENT).
enum UserRole {
  admin,
  driver,
  student;

  String get label => switch (this) {
        UserRole.admin => 'Administrateur',
        UserRole.driver => 'Chauffeur',
        UserRole.student => 'Étudiant',
      };
}

/// État d'un compte utilisateur ou d'un bus.
enum ActivityStatus {
  active,
  inactive,
  maintenance;

  String get label => switch (this) {
        ActivityStatus.active => 'Actif',
        ActivityStatus.inactive => 'Désactivé',
        ActivityStatus.maintenance => 'Maintenance',
      };
}

/// État d'un trajet (cahier des charges, §5.5).
enum TripStatus {
  scheduled,
  active,
  completed,
  cancelled;

  String get label => switch (this) {
        TripStatus.scheduled => 'Programmé',
        TripStatus.active => 'En cours',
        TripStatus.completed => 'Terminé',
        TripStatus.cancelled => 'Annulé',
      };
}

/// État d'un incident (cahier des charges, §5.6 : Nouveau, En cours, Résolu).
enum IncidentStatus {
  nouveau,
  enCours,
  resolu;

  String get label => switch (this) {
        IncidentStatus.nouveau => 'Nouveau',
        IncidentStatus.enCours => 'En cours',
        IncidentStatus.resolu => 'Résolu',
      };
}

/// Fraîcheur d'une position GPS (cahier des charges, §4.3 et §6.4).
/// Une ancienne position ne doit jamais être présentée comme « en direct ».
enum PositionFreshness { live, stale, unavailable }
