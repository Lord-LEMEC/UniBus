import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/bus_location.dart';
import '../models/gps_point.dart';
import '../models/incident.dart';
import '../models/service_message.dart';
import '../models/transit.dart';
import '../models/trip.dart';
import '../models/user.dart';

// ---------------------------------------------------------------------------
// Contrats (interfaces). Deux implémentations : l'API réelle ci-dessous et
// la démonstration (services/demo/demo_backend.dart), choisie par Env.demo.
// ---------------------------------------------------------------------------

abstract interface class AuthRepository {
  Future<AuthSession> login(String identifier, String password);
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
    String? studentNumber,
    String? phone,
  });
  Future<void> logout(String refreshToken);
  Future<void> forgotPassword(String email);
}

abstract interface class DriverRepository {
  /// Bus, ligne et trajet attribués au chauffeur connecté. Null si aucune
  /// affectation en cours.
  Future<DriverAssignment?> myAssignment();
  Future<Trip> changeTripState(String tripId, TripAction action);

  /// Envoi d'une position (direct ou renvoi de la file hors ligne). Point
  /// par point : un point refusé n'entraîne jamais la perte des autres.
  Future<void> sendLocation(GpsPoint point);
  Future<void> reportIncident(IncidentDraft draft);
}

abstract interface class TransitRepository {
  Future<List<RouteLine>> routes();
  Future<List<Stop>> stopsOf(String routeId);
  Future<List<BusLocation>> activeBuses();

  /// Identifiants de tous les bus : l'abonnement temps réel se fait bus par
  /// bus (événement `bus:subscribe` { busId }).
  Future<List<String>> busIds();
  Future<void> reportProblem(String message);

  /// Notifications non lues de l'utilisateur (annonces, incidents...).
  Future<List<ServiceMessage>> unreadNotifications();
  Future<void> markNotificationRead(String id);
}

// ---------------------------------------------------------------------------
// Implémentations réelles (API REST /api/v1)
// ---------------------------------------------------------------------------

Future<T> _guard<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (e) {
    throw ApiException.from(e);
  }
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._dio);
  final Dio _dio;

  @override
  Future<AuthSession> login(String identifier, String password) => _guard(
        () async {
          final res = await _dio.post<Map<String, dynamic>>(
            '/auth/login',
            data: {'email': identifier.trim(), 'password': password},
            options: ApiClient.public,
          );
          return AuthSession.fromJson(res.data!);
        },
      );

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
    String? studentNumber,
    String? phone,
  }) =>
      _guard(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/register',
          data: {
            'name': name.trim(),
            'email': email.trim(),
            'password': password,
            if (studentNumber != null && studentNumber.isNotEmpty)
              'studentNumber': studentNumber.trim(),
            if (phone != null && phone.isNotEmpty) 'phone': phone.trim(),
          },
          options: ApiClient.public,
        );
        return AuthSession.fromJson(res.data!);
      });

  @override
  Future<void> logout(String refreshToken) => _guard(() async {
        await _dio.post<void>('/auth/logout', data: {'refreshToken': refreshToken});
      });

  @override
  Future<void> forgotPassword(String email) => _guard(() async {
        await _dio.post<void>(
          '/auth/forgot-password',
          data: {'email': email.trim()},
          options: ApiClient.public,
        );
      });
}

class ApiDriverRepository implements DriverRepository {
  ApiDriverRepository(this._dio);
  final Dio _dio;

  /// Le backend n'a pas de route « mon affectation » : on part de
  /// GET /trips/mine (trajets du chauffeur avec bus et ligne). Priorité au
  /// trajet en cours ou suspendu, sinon au prochain trajet programmé.
  @override
  Future<DriverAssignment?> myAssignment() => _guard(() async {
        final res = await _dio.get<dynamic>('/trips/mine');
        final trips = ApiTransitRepository._items(res.data);
        if (trips.isEmpty) return null;
        int rank(Map<String, dynamic> t) => switch (TripStatus.parse(t['status'] as String?)) {
              TripStatus.inProgress || TripStatus.paused => 0,
              TripStatus.scheduled => 1,
              _ => 2,
            };
        DateTime start(Map<String, dynamic> t) =>
            DateTime.tryParse('${t['scheduledStart']}') ?? DateTime(2100);
        final sorted = [...trips]..sort((a, b) {
            final r = rank(a).compareTo(rank(b));
            return r != 0 ? r : start(a).compareTo(start(b));
          });
        final chosen = sorted.first;
        if (rank(chosen) == 2) return null;
        // Le tracé de la ligne n'est donné que par GET /routes/:id.
        var route = Map<String, dynamic>.from(chosen['route'] as Map);
        try {
          final detail = await _dio.get<Map<String, dynamic>>('/routes/${route['id']}');
          if (detail.data != null) route = {...route, ...detail.data!};
        } on DioException catch (_) {/* ligne sans tracé : carte sans tracé */}
        return DriverAssignment(
          driverName: '',
          bus: Bus.fromJson(Map<String, dynamic>.from(chosen['bus'] as Map)),
          route: RouteLine.fromJson(route),
          trip: Trip.fromJson(chosen),
        );
      });

  @override
  Future<Trip> changeTripState(String tripId, TripAction action) =>
      _guard(() async {
        final res = await _dio
            .post<Map<String, dynamic>>('/trips/$tripId/${action.path}');
        return Trip.fromJson(res.data!);
      });

  /// Une position par appel (POST /tracking/locations). Le serveur ignore
  /// les doublons : un point renvoyé deux fois est sans effet.
  @override
  Future<void> sendLocation(GpsPoint point) => _guard(() async {
        await _dio.post<void>('/tracking/locations', data: point.toJson());
      });

  @override
  Future<void> reportIncident(IncidentDraft draft) => _guard(() async {
        await _dio.post<void>('/incidents', data: draft.toJson());
      });
}

class ApiTransitRepository implements TransitRepository {
  ApiTransitRepository(this._dio);
  final Dio _dio;

  /// La liste ne donne pas le tracé : chaque ligne est complétée par
  /// GET /routes/:id (en parallèle, la liste reste courte).
  @override
  Future<List<RouteLine>> routes() => _guard(() async {
        final res = await _dio.get<dynamic>('/routes', queryParameters: {'limit': 100});
        final list = _items(res.data);
        final detailed = await Future.wait(list.map((r) async {
          try {
            final d = await _dio.get<Map<String, dynamic>>('/routes/${r['id']}');
            return {...r, ...?d.data};
          } on DioException catch (_) {
            return r;
          }
        }));
        return detailed.map(RouteLine.fromJson).toList();
      });

  @override
  Future<List<Stop>> stopsOf(String routeId) => _guard(() async {
        final res = await _dio.get<dynamic>('/routes/$routeId/stops');
        final stops = _items(res.data).map(Stop.fromJson).toList()
          ..sort((a, b) => a.order.compareTo(b.order));
        return stops;
      });

  /// Dernières positions (GET /tracking/buses) croisées avec les trajets
  /// en cours (GET /trips/active) : numéro du bus, trajet suspendu, et
  /// aucune position d'un trajet déjà terminé.
  @override
  Future<List<BusLocation>> activeBuses() => _guard(() async {
        final res = await Future.wait([
          _dio.get<dynamic>('/tracking/buses'),
          _dio.get<dynamic>('/trips/active'),
        ]);
        final trips = {for (final t in _items(res[1].data)) '${t['id']}': t};
        return _items(res[0].data)
            .where((j) => j['latitude'] != null && trips.containsKey('${j['tripId']}'))
            .map((j) {
              final trip = trips['${j['tripId']}']!;
              return BusLocation.fromJson({
                ...j,
                'busNumber': j['busNumber'] ?? (trip['bus'] as Map?)?['busNumber'],
                'tripStatus': trip['status'],
              });
            })
            .toList();
      });

  @override
  Future<List<String>> busIds() => _guard(() async {
        final res = await _dio.get<dynamic>('/buses', queryParameters: {'limit': 100});
        return _items(res.data).map((b) => '${b['id']}').toList();
      });

  /// Signalement étudiant : incident de type « Autre » (seuls BREAKDOWN,
  /// ACCIDENT, DELAY, TRAFFIC et OTHER sont acceptés par le backend).
  @override
  Future<void> reportProblem(String message) => _guard(() async {
        await _dio.post<void>(
          '/incidents',
          data: {'type': 'OTHER', 'description': message},
        );
      });

  /// Les annonces de l'administration et les alertes de ligne sont
  /// enregistrées par le serveur pour chaque destinataire (et envoyées en
  /// notification push) : elles ne passent pas par la socket.
  @override
  Future<List<ServiceMessage>> unreadNotifications() => _guard(() async {
        final res = await _dio.get<dynamic>(
          '/notifications',
          queryParameters: {'unreadOnly': true, 'limit': 20},
        );
        return _items(res.data).map(ServiceMessage.fromJson).toList();
      });

  @override
  Future<void> markNotificationRead(String id) => _guard(() async {
        await _dio.patch<void>('/notifications/$id/read');
      });

  /// Accepte une liste brute ou une réponse paginée { items: [...] }.
  static List<Map<String, dynamic>> _items(dynamic data) {
    final list = data is Map ? data['items'] ?? data['data'] : data;
    return (list as List? ?? const []).cast<Map<String, dynamic>>();
  }
}
