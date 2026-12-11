import 'dart:async';

import 'package:latlong2/latlong.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/geo.dart';
import '../../models/bus_location.dart';
import '../../models/gps_point.dart';
import '../../models/incident.dart';
import '../../models/service_message.dart';
import '../../models/transit.dart';
import '../../models/trip.dart';
import '../../models/user.dart';
import '../realtime_gateway.dart';
import '../repositories.dart';

// ===========================================================================
// MODE DÉMONSTRATION. TOUTES LES DONNÉES DE CE FICHIER SONT FICTIVES.
//
// Activé uniquement avec --dart-define=DEMO=true. Isolé de la production
// (cahier 17) : aucun appel réseau, un bandeau « Données fictives » est
// affiché sur tous les écrans. Le GPS du chauffeur, lui, reste réel.
// ===========================================================================

const demoPassword = 'demo1234';
const demoDriverLogin = 'chauffeur@demo.unibus';
const demoStudentLogin = 'etudiant@demo.unibus';

final _demoRoutes = <RouteLine>[
  const RouteLine(
    id: 'demo-l1',
    name: 'Ligne 1',
    startPoint: 'Campus (fictif)',
    destination: 'Riviera 2 (fictif)',
    path: [
      LatLng(5.3460, -3.9880), LatLng(5.3478, -3.9800), LatLng(5.3495, -3.9720),
      LatLng(5.3520, -3.9640), LatLng(5.3540, -3.9580), LatLng(5.3552, -3.9530),
    ],
  ),
  const RouteLine(
    id: 'demo-l2',
    name: 'Ligne 2',
    startPoint: 'Campus (fictif)',
    destination: 'Adjamé (fictif)',
    path: [
      LatLng(5.3460, -3.9880), LatLng(5.3495, -3.9950), LatLng(5.3530, -4.0030),
      LatLng(5.3565, -4.0110), LatLng(5.3600, -4.0200),
    ],
  ),
  const RouteLine(
    id: 'demo-l3',
    name: 'Ligne 3',
    startPoint: 'Campus (fictif)',
    destination: 'Plateau (fictif)',
    path: [
      LatLng(5.3460, -3.9880), LatLng(5.3400, -3.9960), LatLng(5.3340, -4.0040),
      LatLng(5.3280, -4.0110), LatLng(5.3220, -4.0170),
    ],
  ),
];

/// Arrêts répartis régulièrement le long de chaque tracé fictif.
List<Stop> _stopsFor(RouteLine route) {
  final geo = PathGeometry(route.path);
  const names = ['Campus · Entrée', 'Arrêt A', 'Arrêt B', 'Arrêt C', 'Terminus'];
  return [
    for (var i = 0; i < names.length; i++)
      Stop(
        id: '${route.id}-s$i',
        name: i == names.length - 1 ? '${route.destination.split(' (').first} · Terminus' : names[i],
        position: geo.pointAt(geo.length * i / (names.length - 1)).point,
        order: i + 1,
        description: 'Arrêt fictif de démonstration',
      ),
  ];
}

AuthSession _session(String id, String name, String email, UserRole role) =>
    AuthSession(
      accessToken: 'demo-access-$id',
      refreshToken: 'demo-refresh-$id',
      user: AppUser(id: id, name: name, email: email, role: role),
    );

Future<void> _latency() => Future.delayed(const Duration(milliseconds: 450));

class DemoAuthRepository implements AuthRepository {
  @override
  Future<AuthSession> login(String identifier, String password) async {
    await _latency();
    final id = identifier.trim().toLowerCase();
    if (password != demoPassword) {
      throw const ApiException('Identifiants incorrects (mode démo : mot de passe demo1234).');
    }
    if (id == demoDriverLogin || id == 'chauffeur') {
      return _session('demo-driver', 'Koffi Démo', demoDriverLogin, UserRole.driver);
    }
    if (id == demoStudentLogin || id == 'etudiant') {
      return _session('demo-student', 'Aya Démo', demoStudentLogin, UserRole.student);
    }
    throw const ApiException('Compte de démonstration inconnu.');
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
    String? studentNumber,
    String? phone,
  }) async {
    await _latency();
    return _session('demo-new', name, email, UserRole.student);
  }

  @override
  Future<void> logout(String refreshToken) async {}

  @override
  Future<void> forgotPassword(String email) => _latency();
}

class DemoDriverRepository implements DriverRepository {
  DriverAssignment _assignment = DriverAssignment(
    driverName: 'Koffi Démo',
    bus: const Bus(id: 'demo-bus-07', busNumber: 'UB-07', registrationNumber: '0000 XX 01 (fictif)', capacity: 70),
    route: _demoRoutes.first,
    trip: Trip(
      id: 'demo-trip-1',
      status: TripStatus.scheduled,
      scheduledStart: DateTime.now().add(const Duration(minutes: 10)),
    ),
  );

  /// Points reçus : visibles dans l'écran « Diagnostic » en démo.
  final received = <GpsPoint>[];

  @override
  Future<DriverAssignment?> myAssignment() async {
    await _latency();
    return _assignment;
  }

  @override
  Future<Trip> changeTripState(String tripId, TripAction action) async {
    await _latency();
    final trip = _assignment.trip!;
    final allowed = switch (action) {
      TripAction.start => trip.status == TripStatus.scheduled,
      TripAction.pause => trip.status == TripStatus.inProgress,
      TripAction.resume => trip.status == TripStatus.paused,
      TripAction.end => trip.status.isRunning,
    };
    if (!allowed) throw const ApiException("Cette action n'est pas possible dans l'état actuel du trajet.", statusCode: 409);
    final next = switch (action) {
      TripAction.start => trip.copyWith(status: TripStatus.inProgress, startTime: DateTime.now()),
      TripAction.pause => trip.copyWith(status: TripStatus.paused),
      TripAction.resume => trip.copyWith(status: TripStatus.inProgress),
      TripAction.end => trip.copyWith(status: TripStatus.completed, endTime: DateTime.now()),
    };
    _assignment = _assignment.withTrip(next);
    return next;
  }

  @override
  Future<void> sendLocation(GpsPoint point) async {
    await Future.delayed(const Duration(milliseconds: 150));
    received.add(point);
  }

  @override
  Future<void> reportIncident(IncidentDraft draft) => _latency();
}

class DemoTransitRepository implements TransitRepository {
  @override
  Future<List<RouteLine>> routes() async {
    await _latency();
    return _demoRoutes;
  }

  @override
  Future<List<Stop>> stopsOf(String routeId) async {
    return _stopsFor(_demoRoutes.firstWhere((r) => r.id == routeId));
  }

  @override
  Future<List<BusLocation>> activeBuses() async {
    await _latency();
    return DemoRealtimeGateway.snapshot();
  }

  @override
  Future<List<String>> busIds() async => const [];

  @override
  Future<void> reportProblem(String message) => _latency();

  bool _announced = false;

  /// Une annonce fictive, une seule fois, pour montrer la carte d'annonce.
  @override
  Future<List<ServiceMessage>> unreadNotifications() async {
    await _latency();
    if (_announced) return const [];
    _announced = true;
    return const [
      ServiceMessage(
        title: 'Annonce (fictive)',
        message: "Exemple d'annonce administrative en mode démonstration.",
      ),
    ];
  }

  @override
  Future<void> markNotificationRead(String id) async {}
}

/// Simule la diffusion Socket.IO : 2 bus fictifs qui roulent, 1 bus dont la
/// position est ancienne (pour montrer l'état « non actualisée »).
class DemoRealtimeGateway implements RealtimeGateway {
  static final _start = DateTime.now();

  static List<BusLocation> snapshot() {
    final elapsed = DateTime.now().difference(_start).inMilliseconds / 1000;
    return [
      _moving('demo-bus-12', 'UB-12', 'demo-trip-12', _demoRoutes[0], elapsed, 9.0, 0),
      _moving('demo-bus-21', 'UB-21', 'demo-trip-21', _demoRoutes[1], elapsed, 7.5, 900),
      BusLocation(
        busId: 'demo-bus-31',
        tripId: 'demo-trip-31',
        routeId: _demoRoutes[2].id,
        busNumber: 'UB-31',
        position: PathGeometry(_demoRoutes[2].path).pointAt(1800).point,
        speed: 0,
        heading: 225,
        recordedAt: _start.subtract(const Duration(minutes: 2)),
      ),
    ];
  }

  static BusLocation _moving(String busId, String number, String tripId,
      RouteLine route, double seconds, double speedMs, double offset) {
    final geo = PathGeometry(route.path);
    // Aller-retour continu le long du tracé.
    final cycle = geo.length * 2;
    final s = (offset + seconds * speedMs) % cycle;
    final along = s <= geo.length ? s : cycle - s;
    final at = geo.pointAt(along);
    return BusLocation(
      busId: busId,
      tripId: tripId,
      routeId: route.id,
      busNumber: number,
      position: at.point,
      speed: speedMs * 3.6,
      heading: s <= geo.length ? at.heading : (at.heading + 180) % 360,
      recordedAt: DateTime.now(),
    );
  }

  final _locations = StreamController<BusLocation>.broadcast();
  final _connection = StreamController<bool>.broadcast();
  Timer? _timer;
  bool _connected = false;

  @override
  Stream<BusLocation> get locations => _locations.stream;
  @override
  Stream<TripStatusEvent> get tripStatuses => const Stream.empty();
  @override
  Stream<bool> get connection => _connection.stream;
  @override
  bool get isConnected => _connected;

  @override
  void connect() {
    if (_timer != null) return;
    _connected = true;
    _connection.add(true);
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      for (final b in snapshot().take(2)) {
        _locations.add(b);
      }
    });
  }

  @override
  void subscribeBuses(List<String> busIds) {}
  @override
  void unsubscribeBuses(List<String> busIds) {}

  @override
  void dispose() {
    _timer?.cancel();
    _locations.close();
    _connection.close();
  }
}
