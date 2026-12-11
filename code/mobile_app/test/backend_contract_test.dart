import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unibus_mobile/models/gps_point.dart';
import 'package:unibus_mobile/models/trip.dart';
import 'package:unibus_mobile/services/repositories.dart';

/// Contrats relevés sur le backend réel (Render, décembre 2026, D-33) :
/// les réponses ci-dessous reprennent ses formats exacts (données de démo).

const _route = {
  'id': 'r1',
  'name': '[DEMO] Ligne 1',
  'startPoint': 'Campus',
  'endPoint': 'Centre-ville',
  'status': 'ACTIVE',
};
const _bus = {'id': 'b1', 'busNumber': 'DEMO-01', 'registrationNumber': 'DEMO-0001-CI'};

Map<String, dynamic> _trip(String id, String status, String start) => {
      'id': id,
      'status': status,
      'scheduledStart': start,
      'startedAt': status == 'SCHEDULED' ? null : '2026-12-04T01:51:31.403Z',
      'endedAt': null,
      'bus': _bus,
      'route': _route,
    };

/// Faux serveur : répond selon « MÉTHODE chemin » et note chaque appel.
class _FakeServer implements HttpClientAdapter {
  _FakeServer(this.routes);
  final Map<String, Object?> routes;
  final calls = <String>[];
  final bodies = <Object?>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final key = '${o.method} ${o.path}';
    calls.add(key);
    bodies.add(o.data);
    if (!routes.containsKey(key)) {
      return ResponseBody.fromString('{"statusCode":404}', 404, headers: _json);
    }
    return ResponseBody.fromString(jsonEncode(routes[key]), 200, headers: _json);
  }

  static const _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

Dio _dio(_FakeServer server) => Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'))..httpClientAdapter = server;

void main() {
  test('« ACTIVE » du backend = trajet en cours ; startedAt / endedAt lus', () {
    final trip = Trip.fromJson(_trip('t1', 'ACTIVE', '2026-12-04T01:19:00Z'));
    expect(trip.status, TripStatus.inProgress);
    expect(trip.startTime, isNotNull);
  });

  test('Affectation chauffeur : trajet en cours prioritaire, tracé de la ligne complété', () async {
    final server = _FakeServer({
      'GET /trips/mine': [
        _trip('prochain', 'SCHEDULED', '2026-12-04T08:00:00Z'),
        _trip('en-cours', 'PAUSED', '2026-12-04T07:00:00Z'),
      ],
      'GET /routes/r1': {
        ..._route,
        'geometry': {
          'type': 'LineString',
          'coordinates': [
            [-3.987, 5.36],
            [-3.99, 5.34],
          ],
        },
      },
    });
    final a = await ApiDriverRepository(_dio(server)).myAssignment();
    expect(a!.trip!.id, 'en-cours');
    expect(a.trip!.status, TripStatus.paused);
    expect(a.bus.busNumber, 'DEMO-01');
    expect(a.route.path, hasLength(2));
  });

  test('Affectation chauffeur : aucun trajet → aucune affectation', () async {
    final server = _FakeServer({'GET /trips/mine': <Object>[]});
    expect(await ApiDriverRepository(_dio(server)).myAssignment(), isNull);
  });

  test('Positions GPS : une par appel, avec tripId et sans busId', () async {
    final server = _FakeServer({
      'POST /tracking/locations': {'accepted': true, 'stored': true, 'isLatest': true},
    });
    final at = DateTime.utc(2026, 12, 4, 1, 51, 31);
    final repo = ApiDriverRepository(_dio(server));
    await repo.sendLocation(GpsPoint(tripId: 't1', latitude: 5.36, longitude: -3.987, recordedAt: at));
    await repo.sendLocation(
      GpsPoint(tripId: 't1', latitude: 5.35, longitude: -3.988, recordedAt: at.add(const Duration(seconds: 4))),
    );
    expect(server.calls, ['POST /tracking/locations', 'POST /tracking/locations']);
    final first = server.bodies.first as Map;
    expect(first['tripId'], 't1');
    expect(first.containsKey('busId'), isFalse);
  });

  test('Bus en direct : positions croisées avec les trajets actifs', () async {
    final server = _FakeServer({
      'GET /tracking/buses': [
        {
          'busId': 'b1',
          'tripId': 't1',
          'routeId': 'r1',
          'latitude': 5.345,
          'longitude': -3.9894,
          'recordedAt': '2026-12-04T01:51:37.446Z',
        },
        // Trajet terminé entre-temps : ne doit pas apparaître.
        {'busId': 'b2', 'tripId': 'fini', 'routeId': 'r1', 'latitude': 5.3, 'longitude': -4.0, 'recordedAt': '2026-12-04T01:00:00Z'},
      ],
      'GET /trips/active': [_trip('t1', 'PAUSED', '2026-12-04T01:19:00Z')],
    });
    final buses = await ApiTransitRepository(_dio(server)).activeBuses();
    expect(buses, hasLength(1));
    expect(buses.single.busNumber, 'DEMO-01');
    expect(buses.single.paused, isTrue);
  });

  test('Annonces : notifications non lues (réponse paginée), puis marquées lues', () async {
    final server = _FakeServer({
      'GET /notifications': {
        'items': [
          {
            'id': 'n1',
            'type': 'ANNOUNCEMENT',
            'title': 'Rentrée',
            'message': 'Nouveaux horaires',
            'data': null,
            'readAt': null,
            'createdAt': '2026-12-04T08:00:00.000Z',
          },
        ],
        'total': 1,
        'unread': 1,
        'page': 1,
        'limit': 20,
      },
      'PATCH /notifications/n1/read': {'id': 'n1'},
    });
    final repo = ApiTransitRepository(_dio(server));
    final unread = await repo.unreadNotifications();
    await repo.markNotificationRead(unread.single.id!);
    expect(unread.single.title, 'Rentrée');
    expect(unread.single.isIncident, isFalse);
    expect(server.calls, ['GET /notifications', 'PATCH /notifications/n1/read']);
  });

  test('Connexion : le backend attend « email »', () async {
    final server = _FakeServer({
      'POST /auth/login': {
        'accessToken': 'a',
        'refreshToken': 'r',
        'user': {'id': 'u1', 'name': '[DEMO] Étudiant', 'email': 'etudiant.demo@unibus.test', 'role': 'STUDENT'},
      },
    });
    final session = await ApiAuthRepository(_dio(server)).login(' etudiant.demo@unibus.test ', 'x');
    expect((server.bodies.single as Map)['email'], 'etudiant.demo@unibus.test');
    expect(session.user.name, '[DEMO] Étudiant');
  });
}
