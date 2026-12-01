import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../demo/demo_data.dart';
import '../models/app_user.dart';
import '../models/bus.dart';
import '../models/bus_line.dart';
import '../models/bus_stop.dart';
import '../models/enums.dart';
import '../models/incident.dart';
import '../models/trip.dart';

// ---------------------------------------------------------------------------
// Authentification (session admin)
//
// Pour l'instant, connexion simulée en local avec les données fictives.
// À remplacer par POST /auth/login + Flutter Secure Storage (cahier des
// charges, §4.1 et §10) lors du branchement du backend.
// ---------------------------------------------------------------------------

/// Administrateur fictif connecté après une connexion réussie.
final _demoAdmin = AppUser(
  id: 'adm_1',
  name: 'Admin UniBus',
  email: 'admin@unibus.ci',
  role: UserRole.admin,
  status: ActivityStatus.active,
  createdAt: DateTime(2026, 1, 1),
);

class AuthNotifier extends StateNotifier<AppUser?> {
  AuthNotifier() : super(null);

  /// Connexion simulée. Tant que le backend n'est pas branché, tout couple
  /// e-mail + mot de passe non vide ouvre la session admin de démonstration.
  String? signIn(String email, String password) {
    if (email.trim().isEmpty || password.isEmpty) {
      return 'Renseigne ton e-mail et ton mot de passe.';
    }
    if (!email.contains('@')) {
      return 'L\'adresse e-mail n\'est pas valide.';
    }
    state = _demoAdmin;
    return null; // succès
  }

  /// Inscription simulée (démo). Crée un compte admin local et ouvre la
  /// session. Sera remplacée par POST /auth/register au branchement backend.
  String? signUp(String name, String email, String password, String confirm) {
    if (name.trim().isEmpty) {
      return 'Renseigne ton nom.';
    }
    if (email.trim().isEmpty || !email.contains('@')) {
      return 'L\'adresse e-mail n\'est pas valide.';
    }
    if (password.length < 6) {
      return 'Le mot de passe doit faire au moins 6 caractères.';
    }
    if (password != confirm) {
      return 'Les deux mots de passe ne correspondent pas.';
    }
    state = AppUser(
      id: 'adm_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      email: email.trim(),
      role: UserRole.admin,
      status: ActivityStatus.active,
      createdAt: DateTime.now(),
    );
    return null; // succès
  }

  void signOut() => state = null;
}

final authProvider =
    StateNotifierProvider<AuthNotifier, AppUser?>((ref) => AuthNotifier());

/// Vrai si un administrateur est connecté.
final isAuthenticatedProvider =
    Provider<bool>((ref) => ref.watch(authProvider) != null);

// ---------------------------------------------------------------------------
// Données (fictives pour l'instant). Les notifiers CRUD complets arrivent
// dans les étapes 3 à 7, puis seront branchés sur l'API.
// ---------------------------------------------------------------------------

/// Horloge partagée : émet l'heure courante toutes les 5 secondes.
/// Sert à réévaluer la fraîcheur des positions GPS sans intervention.
final clockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(
    const Duration(seconds: 5),
    (_) => DateTime.now(),
  );
});

/// Gestion du parc de bus (étape 3). Add / update / changement de statut.
/// Sera branché sur CRUD /admin/buses (cahier des charges, §9) ensuite.
class BusesNotifier extends StateNotifier<List<Bus>> {
  BusesNotifier() : super(List.of(DemoData.buses));

  void add(Bus bus) => state = [...state, bus];

  void update(Bus bus) =>
      state = [for (final b in state) if (b.id == bus.id) bus else b];

  void setStatus(String id, ActivityStatus status) => state = [
        for (final b in state)
          if (b.id == id) b.copyWith(status: status) else b
      ];

  /// Identifiant simple pour un nouveau bus (en local).
  String nextId() => 'bus_${DateTime.now().millisecondsSinceEpoch}';
}

final busesProvider =
    StateNotifierProvider<BusesNotifier, List<Bus>>((ref) => BusesNotifier());

/// Gestion des lignes (étape 5) : add / update / statut + ordre des arrêts.
class LinesNotifier extends StateNotifier<List<BusLine>> {
  LinesNotifier() : super(List.of(DemoData.lines));

  void add(BusLine line) => state = [...state, line];

  void update(BusLine line) =>
      state = [for (final l in state) if (l.id == line.id) line else l];

  void setStatus(String id, ActivityStatus status) => state = [
        for (final l in state)
          if (l.id == id) l.copyWith(status: status) else l
      ];

  String nextId() => 'line_${DateTime.now().millisecondsSinceEpoch}';
}

final linesProvider =
    StateNotifierProvider<LinesNotifier, List<BusLine>>((ref) => LinesNotifier());

final stopsProvider = Provider<List<BusStop>>((ref) => DemoData.stops);

/// Gestion des comptes utilisateurs (étape 4) : chauffeurs + étudiants.
/// Sera branché sur CRUD /admin/users, /admin/drivers, /admin/students.
class UsersNotifier extends StateNotifier<List<AppUser>> {
  UsersNotifier()
      : super([...DemoData.drivers, ...DemoData.students]);

  void add(AppUser user) => state = [...state, user];

  void update(AppUser user) =>
      state = [for (final u in state) if (u.id == user.id) user else u];

  void setStatus(String id, ActivityStatus status) => state = [
        for (final u in state)
          if (u.id == id) u.copyWith(status: status) else u
      ];

  String nextId(UserRole role) {
    final prefix = role == UserRole.driver ? 'drv' : 'std';
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
  }
}

final usersProvider =
    StateNotifierProvider<UsersNotifier, List<AppUser>>((ref) => UsersNotifier());

/// Vues dérivées par rôle (les compteurs du tableau de bord s'y appuient).
final driversProvider = Provider<List<AppUser>>(
    (ref) => ref.watch(usersProvider).where((u) => u.role == UserRole.driver).toList());
final studentsProvider = Provider<List<AppUser>>(
    (ref) => ref.watch(usersProvider).where((u) => u.role == UserRole.student).toList());
/// Gestion des trajets (étape 6) : programmer, modifier, changer le statut.
class TripsNotifier extends StateNotifier<List<Trip>> {
  TripsNotifier() : super(List.of(DemoData.trips));

  void add(Trip trip) => state = [...state, trip];

  void update(Trip trip) =>
      state = [for (final t in state) if (t.id == trip.id) trip else t];

  void setStatus(String id, TripStatus status) => state = [
        for (final t in state)
          if (t.id == id)
            t.copyWith(
              status: status,
              endTime: (status == TripStatus.completed ||
                      status == TripStatus.cancelled)
                  ? (t.endTime ?? DateTime.now())
                  : t.endTime,
            )
          else
            t
      ];

  String nextId() => 'trip_${DateTime.now().millisecondsSinceEpoch}';
}

final tripsProvider =
    StateNotifierProvider<TripsNotifier, List<Trip>>((ref) => TripsNotifier());
/// Gestion des incidents (étape 7) : changement de statut par l'admin.
class IncidentsNotifier extends StateNotifier<List<Incident>> {
  IncidentsNotifier() : super(List.of(DemoData.incidents));

  void setStatus(String id, IncidentStatus status) => state = [
        for (final inc in state)
          if (inc.id == id) inc.copyWith(status: status) else inc
      ];
}

final incidentsProvider =
    StateNotifierProvider<IncidentsNotifier, List<Incident>>(
        (ref) => IncidentsNotifier());

// ---------------------------------------------------------------------------
// Statistiques du tableau de bord (cahier des charges, §5.1), calculées
// à partir des données ci-dessus.
// ---------------------------------------------------------------------------

class DashboardStats {
  const DashboardStats({
    required this.totalBuses,
    required this.activeBuses,
    required this.drivers,
    required this.students,
    required this.lines,
    required this.activeTrips,
    required this.openIncidents,
  });

  final int totalBuses;
  final int activeBuses;
  final int drivers;
  final int students;
  final int lines;
  final int activeTrips;
  final int openIncidents;
}

final dashboardStatsProvider = Provider<DashboardStats>((ref) {
  final buses = ref.watch(busesProvider);
  final trips = ref.watch(tripsProvider);
  final incidents = ref.watch(incidentsProvider);
  return DashboardStats(
    totalBuses: buses.length,
    activeBuses: buses.where((b) => b.isOnRoad).length,
    drivers: ref.watch(driversProvider).length,
    students: ref.watch(studentsProvider).length,
    lines: ref.watch(linesProvider).where((l) => l.status == ActivityStatus.active).length,
    activeTrips: trips.where((t) => t.status == TripStatus.active).length,
    openIncidents:
        incidents.where((i) => i.status != IncidentStatus.resolu).length,
  );
});
