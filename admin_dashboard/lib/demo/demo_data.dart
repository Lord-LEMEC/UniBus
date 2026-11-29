import 'package:latlong2/latlong.dart';

import '../models/app_user.dart';
import '../models/bus.dart';
import '../models/bus_line.dart';
import '../models/bus_stop.dart';
import '../models/enums.dart';
import '../models/incident.dart';
import '../models/trip.dart';

/// DONNÉES FICTIVES — à remplacer par l'API REST et Socket.IO du backend
/// (Membre 1). Tout ce qui est ici est de la démonstration isolée, conforme
/// à la consigne « données de démonstration identifiées comme fictives »
/// (cahier des charges, §17).
class DemoData {
  const DemoData._();

  static final DateTime _now = DateTime.now();

  // --- Arrêts (autour d'Abidjan / Cocody, coordonnées d'exemple) ---
  static final List<BusStop> stops = [
    BusStop(id: 'stop_1', name: 'Campus Central', position: LatLng(5.3450, -3.9870)),
    BusStop(id: 'stop_2', name: 'Cité Universitaire', position: LatLng(5.3510, -4.0010)),
    BusStop(id: 'stop_3', name: 'Carrefour Cocody', position: LatLng(5.3400, -4.0120)),
    BusStop(id: 'stop_4', name: 'Marché de Bingerville', position: LatLng(5.3550, -3.8880)),
    BusStop(id: 'stop_5', name: 'Gare du Plateau', position: LatLng(5.3200, -4.0180)),
    BusStop(id: 'stop_6', name: 'Riviera Palmeraie', position: LatLng(5.3680, -3.9700)),
  ];

  // --- Lignes ---
  static final List<BusLine> lines = [
    BusLine(id: 'line_1', name: 'Ligne 1', destination: 'Campus ↔ Plateau', status: ActivityStatus.active, stopIds: ['stop_1', 'stop_3', 'stop_5']),
    BusLine(id: 'line_2', name: 'Ligne 2', destination: 'Cité U ↔ Bingerville', status: ActivityStatus.active, stopIds: ['stop_2', 'stop_1', 'stop_4']),
    BusLine(id: 'line_3', name: 'Ligne 3', destination: 'Riviera ↔ Cocody', status: ActivityStatus.active, stopIds: ['stop_6', 'stop_1', 'stop_3']),
    BusLine(id: 'line_4', name: 'Ligne 4', destination: 'Campus ↔ Riviera', status: ActivityStatus.inactive, stopIds: ['stop_1', 'stop_6']),
  ];

  // --- Bus ---
  static final List<Bus> buses = [
    Bus(id: 'bus_1', registrationNumber: '1234 AB 01', number: '12', capacity: 45, status: ActivityStatus.active, lineId: 'line_1', position: LatLng(5.3390, -4.0050), lastUpdate: _now.subtract(const Duration(seconds: 8)), speedKmh: 32),
    Bus(id: 'bus_2', registrationNumber: '5678 CD 01', number: '7', capacity: 50, status: ActivityStatus.active, lineId: 'line_2', position: LatLng(5.3520, -3.9500), lastUpdate: _now.subtract(const Duration(seconds: 20)), speedKmh: 28),
    Bus(id: 'bus_3', registrationNumber: '9012 EF 01', number: '3', capacity: 40, status: ActivityStatus.active, lineId: 'line_3', position: LatLng(5.3610, -3.9780), lastUpdate: _now.subtract(const Duration(minutes: 4)), speedKmh: 0),
    Bus(id: 'bus_4', registrationNumber: '3456 GH 01', number: '21', capacity: 45, status: ActivityStatus.maintenance, description: 'Révision moteur'),
    Bus(id: 'bus_5', registrationNumber: '7890 IJ 01', number: '9', capacity: 55, status: ActivityStatus.active),
    Bus(id: 'bus_6', registrationNumber: '2468 KL 01', number: '15', capacity: 40, status: ActivityStatus.inactive),
  ];

  // --- Utilisateurs : chauffeurs + étudiants ---
  static final List<AppUser> drivers = [
    AppUser(id: 'drv_1', name: 'Kouadio Blaise', email: 'blaise.k@unibus.ci', role: UserRole.driver, status: ActivityStatus.active, phone: '+225 07 00 00 01', licenseNumber: 'CI-DRV-0001', createdAt: _now.subtract(const Duration(days: 40))),
    AppUser(id: 'drv_2', name: 'Traoré Awa', email: 'awa.t@unibus.ci', role: UserRole.driver, status: ActivityStatus.active, phone: '+225 07 00 00 02', licenseNumber: 'CI-DRV-0002', createdAt: _now.subtract(const Duration(days: 35))),
    AppUser(id: 'drv_3', name: 'Yao Georges', email: 'georges.y@unibus.ci', role: UserRole.driver, status: ActivityStatus.active, phone: '+225 07 00 00 03', licenseNumber: 'CI-DRV-0003', createdAt: _now.subtract(const Duration(days: 20))),
    AppUser(id: 'drv_4', name: 'Koné Fatou', email: 'fatou.k@unibus.ci', role: UserRole.driver, status: ActivityStatus.inactive, phone: '+225 07 00 00 04', licenseNumber: 'CI-DRV-0004', createdAt: _now.subtract(const Duration(days: 15))),
  ];

  static final List<AppUser> students = [
    AppUser(id: 'std_1', name: 'Isaac Tossou', email: 'isaac.t@etu.unibus.ci', role: UserRole.student, status: ActivityStatus.active, studentNumber: 'L3-2024-0147', createdAt: _now.subtract(const Duration(days: 60))),
    AppUser(id: 'std_2', name: 'Aya Konan', email: 'aya.k@etu.unibus.ci', role: UserRole.student, status: ActivityStatus.active, studentNumber: 'L3-2024-0203', createdAt: _now.subtract(const Duration(days: 58))),
    AppUser(id: 'std_3', name: 'Moussa Diallo', email: 'moussa.d@etu.unibus.ci', role: UserRole.student, status: ActivityStatus.active, studentNumber: 'L2-2025-0511', createdAt: _now.subtract(const Duration(days: 30))),
    AppUser(id: 'std_4', name: 'Grace Aka', email: 'grace.a@etu.unibus.ci', role: UserRole.student, status: ActivityStatus.active, studentNumber: 'L1-2026-0890', createdAt: _now.subtract(const Duration(days: 12))),
    AppUser(id: 'std_5', name: 'Hervé N\'Guessan', email: 'herve.n@etu.unibus.ci', role: UserRole.student, status: ActivityStatus.inactive, studentNumber: 'M1-2023-0042', createdAt: _now.subtract(const Duration(days: 90))),
  ];

  // --- Trajets ---
  static final List<Trip> trips = [
    Trip(id: 'trip_1', busId: 'bus_1', driverId: 'drv_1', lineId: 'line_1', startTime: _now.subtract(const Duration(minutes: 25)), status: TripStatus.active),
    Trip(id: 'trip_2', busId: 'bus_2', driverId: 'drv_2', lineId: 'line_2', startTime: _now.subtract(const Duration(minutes: 40)), status: TripStatus.active),
    Trip(id: 'trip_3', busId: 'bus_3', driverId: 'drv_3', lineId: 'line_3', startTime: _now.subtract(const Duration(minutes: 55)), status: TripStatus.active),
    Trip(id: 'trip_4', busId: 'bus_5', driverId: 'drv_1', lineId: 'line_1', startTime: _now.add(const Duration(minutes: 30)), status: TripStatus.scheduled),
    Trip(id: 'trip_5', busId: 'bus_2', driverId: 'drv_2', lineId: 'line_2', startTime: _now.subtract(const Duration(hours: 3)), endTime: _now.subtract(const Duration(hours: 2)), status: TripStatus.completed),
  ];

  // --- Incidents ---
  static final List<Incident> incidents = [
    Incident(id: 'inc_1', busId: 'bus_3', driverId: 'drv_3', tripId: 'trip_3', type: 'Panne', description: 'Problème de démarrage à l\'arrêt Riviera.', position: LatLng(5.3610, -3.9780), status: IncidentStatus.enCours, createdAt: _now.subtract(const Duration(minutes: 10))),
    Incident(id: 'inc_2', busId: 'bus_1', driverId: 'drv_1', tripId: 'trip_1', type: 'Trafic', description: 'Embouteillage important au Carrefour Cocody.', position: LatLng(5.3400, -4.0120), status: IncidentStatus.nouveau, createdAt: _now.subtract(const Duration(minutes: 3))),
    Incident(id: 'inc_3', busId: 'bus_2', driverId: 'drv_2', type: 'Autre', description: 'Porte avant difficile à fermer.', status: IncidentStatus.resolu, createdAt: _now.subtract(const Duration(hours: 5))),
  ];
}
