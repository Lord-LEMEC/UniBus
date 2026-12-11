import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/bus_location.dart';
import '../models/gps_point.dart';
import '../models/incident.dart';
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

  /// Envoi par lot : sert à la fois au direct (1 point) et au renvoi de la
  /// file hors ligne (jusqu'à Env.flushBatchSize points).
  Future<void> sendLocations(List<GpsPoint> points);
  Future<void> reportIncident(IncidentDraft draft);
}

abstract interface class TransitRepository {
  Future<List<RouteLine>> routes();
  Future<List<Stop>> stopsOf(String routeId);
  Future<List<BusLocation>> activeBuses();
  Future<void> reportProblem(String message);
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
            data: {'identifier': identifier.trim(), 'password': password},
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

  @override
  Future<DriverAssignment?> myAssignment() => _guard(() async {
        try {
          final res =
              await _dio.get<Map<String, dynamic>>('/drivers/me/assignment');
          final data = res.data;
          return data == null || data.isEmpty
              ? null
              : DriverAssignment.fromJson(data);
        } on DioException catch (e) {
          if (e.response?.statusCode == 404) return null;
          rethrow;
        }
      });

  @override
  Future<Trip> changeTripState(String tripId, TripAction action) =>
      _guard(() async {
        final res = await _dio
            .post<Map<String, dynamic>>('/trips/$tripId/${action.path}');
        return Trip.fromJson(res.data!);
      });

  @override
  Future<void> sendLocations(List<GpsPoint> points) => _guard(() async {
        await _dio.post<void>(
          '/tracking/locations',
          data: {'locations': points.map((p) => p.toJson()).toList()},
        );
      });

  @override
  Future<void> reportIncident(IncidentDraft draft) => _guard(() async {
        await _dio.post<void>('/incidents', data: draft.toJson());
      });
}

class ApiTransitRepository implements TransitRepository {
  ApiTransitRepository(this._dio);
  final Dio _dio;

  @override
  Future<List<RouteLine>> routes() => _guard(() async {
        final res = await _dio.get<dynamic>('/routes');
        return _items(res.data).map(RouteLine.fromJson).toList();
      });

  @override
  Future<List<Stop>> stopsOf(String routeId) => _guard(() async {
        final res = await _dio.get<dynamic>('/routes/$routeId/stops');
        final stops = _items(res.data).map(Stop.fromJson).toList()
          ..sort((a, b) => a.order.compareTo(b.order));
        return stops;
      });

  @override
  Future<List<BusLocation>> activeBuses() => _guard(() async {
        final res = await _dio.get<dynamic>('/buses/active');
        return _items(res.data)
            .where((j) => j['latitude'] != null)
            .map(BusLocation.fromJson)
            .toList();
      });

  @override
  Future<void> reportProblem(String message) => _guard(() async {
        await _dio.post<void>(
          '/incidents',
          data: {'type': 'PASSENGER_REPORT', 'description': message},
        );
      });

  /// Accepte une liste brute ou une réponse paginée { items: [...] }.
  static List<Map<String, dynamic>> _items(dynamic data) {
    final list = data is Map ? data['items'] ?? data['data'] : data;
    return (list as List? ?? const []).cast<Map<String, dynamic>>();
  }
}
