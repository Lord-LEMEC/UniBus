import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unibus_mobile/core/network/api_client.dart';
import 'package:unibus_mobile/core/network/api_exception.dart';
import 'package:unibus_mobile/core/storage/session_store.dart';
import 'package:unibus_mobile/features/chauffeur/tracking_controller.dart';
import 'package:unibus_mobile/features/passager/transit_providers.dart';
import 'package:unibus_mobile/models/bus_location.dart';
import 'package:unibus_mobile/models/gps_point.dart';
import 'package:unibus_mobile/models/incident.dart';
import 'package:unibus_mobile/models/service_message.dart';
import 'package:unibus_mobile/models/transit.dart';
import 'package:unibus_mobile/models/trip.dart';
import 'package:unibus_mobile/models/user.dart';
import 'package:unibus_mobile/providers/auth_provider.dart';
import 'package:unibus_mobile/providers/core_providers.dart';
import 'package:unibus_mobile/services/location_service.dart';
import 'package:unibus_mobile/services/repositories.dart';

// ---------------------------------------------------------------------------
// Doublures
// ---------------------------------------------------------------------------

/// Session en mémoire (pas de stockage chiffré en test).
class _MemoryStore extends SessionStore {
  _MemoryStore(this.access, this.refresh);
  String? access;
  String? refresh;

  @override
  Future<String?> accessToken() async => access;
  @override
  Future<String?> refreshToken() async => refresh;
  @override
  Future<void> updateTokens(String a, String r) async {
    access = a;
    refresh = r;
  }
}

/// Faux serveur : `/auth/refresh` répond [refreshStatus] ; `/protege` exige
/// le jeton « neuf ».
class _AuthServer implements HttpClientAdapter {
  _AuthServer({this.refreshStatus = 200});
  int refreshStatus;
  int refreshCalls = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (o.path == '/auth/refresh') {
      refreshCalls++;
      if (refreshStatus != 200) return _json({'message': 'refus'}, refreshStatus);
      return _json({'accessToken': 'neuf', 'refreshToken': 'r2'}, 200);
    }
    final ok = o.headers['Authorization'] == 'Bearer neuf';
    return _json(ok ? {'ok': true} : {'message': 'Unauthorized'}, ok ? 200 : 401);
  }

  static ResponseBody _json(Object data, int status) => ResponseBody.fromString(
        jsonEncode(data),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

/// JWT minimal (seule la charge utile `exp` compte pour le client).
String _jwt(DateTime expiry) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'exp': expiry.millisecondsSinceEpoch ~/ 1000})}.signature';
}

class _Driver extends AuthController {
  @override
  AuthState build() => const AuthSignedIn(
        AuthSession(
          accessToken: 'a',
          refreshToken: 'r',
          user: AppUser(id: 'd1', name: 'Koffi', email: 'k@unibus.test', role: UserRole.driver),
        ),
      );

  void expire() => state = const AuthSignedOut(expired: true);
}

class _Student extends AuthController {
  @override
  AuthState build() => const AuthSignedIn(
        AuthSession(
          accessToken: 'a',
          refreshToken: 'r',
          user: AppUser(id: 'e1', name: 'Awa', email: 'a@unibus.test', role: UserRole.student),
        ),
      );
}

/// Serveur de positions : note l'ordre d'envoi, refuse certains points.
class _DriverRepo implements DriverRepository {
  _DriverRepo({this.rejectAtMs = const {}});
  final Set<int> rejectAtMs;
  final attempts = <int>[];

  @override
  Future<void> sendLocation(GpsPoint point) async {
    final ms = point.recordedAt.millisecondsSinceEpoch;
    attempts.add(ms);
    if (rejectAtMs.contains(ms)) {
      throw const ApiException('Position trop ancienne', statusCode: 400);
    }
  }

  @override
  Future<DriverAssignment?> myAssignment() async => null;
  @override
  Future<Trip> changeTripState(String tripId, TripAction action) => throw UnimplementedError();
  @override
  Future<void> reportIncident(IncidentDraft draft) async {}
}

class _Gps extends LocationService {
  final positions = StreamController<Position>.broadcast();
  @override
  Future<LocationAccess> ensureAccess() async => LocationAccess.granted;
  @override
  Stream<ServiceStatus> serviceStatus() => const Stream.empty();
  @override
  Stream<Position> tripPositions() => positions.stream;
}

/// Notifications non lues côté serveur, retirées une fois marquées lues.
class _Notifications implements TransitRepository {
  final unread = <Map<String, dynamic>>[
    // Le serveur renvoie la plus récente en premier.
    {'id': 'n2', 'type': 'LINE_INTERRUPTED', 'title': 'Ligne 2', 'message': 'Interrompue'},
    {'id': 'n1', 'type': 'ANNOUNCEMENT', 'title': 'Rentrée', 'message': 'Horaires'},
  ];
  final marked = <String>[];

  @override
  Future<List<ServiceMessage>> unreadNotifications() async =>
      unread.where((n) => !marked.contains(n['id'])).map(ServiceMessage.fromJson).toList();
  @override
  Future<void> markNotificationRead(String id) async => marked.add(id);

  @override
  Future<List<RouteLine>> routes() async => const [];
  @override
  Future<List<Stop>> stopsOf(String routeId) async => const [];
  @override
  Future<List<BusLocation>> activeBuses() async => const [];
  @override
  Future<List<String>> busIds() async => const [];
  @override
  Future<void> reportProblem(String message) async {}
}

GpsPoint _point(int ms) => GpsPoint(
      tripId: 't1',
      latitude: 5.3,
      longitude: -4.0,
      recordedAt: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
    );

Future<void> _until(bool Function() done, {Duration max = const Duration(seconds: 5)}) async {
  final end = DateTime.now().add(max);
  while (!done()) {
    if (DateTime.now().isAfter(end)) fail('condition non atteinte en $max');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

// ---------------------------------------------------------------------------

void main() {
  group('Session (renouvellement du jeton)', () {
    test('refresh refusé par le serveur : la session se termine', () async {
      var expired = 0;
      final server = _AuthServer(refreshStatus: 401);
      final api = ApiClient(store: _MemoryStore('vieux', 'r1'), onSessionExpired: () => expired++, adapter: server);

      await expectLater(api.dio.get<dynamic>('/protege'), throwsA(isA<DioException>()));
      expect(expired, 1);
    });

    test('serveur en panne pendant le refresh : la session est conservée', () async {
      var expired = 0;
      final store = _MemoryStore('vieux', 'r1');
      final api = ApiClient(store: store, onSessionExpired: () => expired++, adapter: _AuthServer(refreshStatus: 503));

      await expectLater(api.dio.get<dynamic>('/protege'), throwsA(isA<DioException>()));
      expect(expired, 0, reason: 'une panne passagère ne doit pas déconnecter');
      expect(store.refresh, 'r1');
    });

    test('plusieurs 401 simultanés : un seul renouvellement', () async {
      final server = _AuthServer();
      final api = ApiClient(store: _MemoryStore('vieux', 'r1'), onSessionExpired: () {}, adapter: server);

      final results = await Future.wait([for (var i = 0; i < 3; i++) api.dio.get<dynamic>('/protege')]);
      expect(results.map((r) => r.statusCode), everyElement(200));
      expect(server.refreshCalls, 1);
    });

    test('jeton temps réel : renouvelé d\'avance s\'il expire bientôt, ou sur demande', () async {
      final server = _AuthServer();
      final valid = _jwt(DateTime.now().add(const Duration(hours: 1)));
      final store = _MemoryStore(valid, 'r1');
      final api = ApiClient(store: store, onSessionExpired: () {}, adapter: server);

      expect(await api.freshAccessToken(), valid);
      expect(server.refreshCalls, 0);

      store.access = _jwt(DateTime.now().add(const Duration(seconds: 10)));
      expect(await api.freshAccessToken(), 'neuf');
      expect(server.refreshCalls, 1);

      expect(await api.freshAccessToken(force: true), 'neuf');
      expect(server.refreshCalls, 2, reason: 'jeton refusé par la socket : renouvellement forcé');
    });
  });

  group('Suivi GPS (file hors ligne)', () {
    Future<(ProviderContainer, _DriverRepo)> setUpQueue(List<int> ms, {Set<int> reject = const {}}) async {
      SharedPreferences.setMockInitialValues({
        'unibus.pending_locations': jsonEncode([for (final m in ms) _point(m).toJson()]),
      });
      final repo = _DriverRepo(rejectAtMs: reject);
      final container = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        authControllerProvider.overrideWith(_Driver.new),
        driverRepositoryProvider.overrideWithValue(repo),
        locationServiceProvider.overrideWithValue(_Gps()),
        onlineProvider.overrideWith((ref) => Stream.value(true)),
      ]);
      addTearDown(container.dispose);
      return (container, repo);
    }

    test('la position la plus récente part en premier, puis l\'arriéré dans l\'ordre', () async {
      final (container, repo) = await setUpQueue([1000, 2000, 3000]);
      container.read(trackingControllerProvider);

      await _until(() => container.read(offlineQueueProvider).isEmpty);
      expect(repo.attempts, [3000, 1000, 2000]);
      expect(container.read(trackingControllerProvider).sentCount, 3);
    });

    test('un point refusé est écarté seul : les autres sont transmis', () async {
      final (container, repo) = await setUpQueue([1000, 2000, 3000], reject: {1000});
      container.read(trackingControllerProvider);

      await _until(() => container.read(offlineQueueProvider).isEmpty);
      expect(repo.attempts, [3000, 1000, 2000]);
      expect(container.read(trackingControllerProvider).sentCount, 2);
    });

    test('session expirée pendant le trajet : le GPS s\'arrête', () async {
      SharedPreferences.setMockInitialValues({});
      final gps = _Gps();
      final container = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        authControllerProvider.overrideWith(_Driver.new),
        driverRepositoryProvider.overrideWithValue(_DriverRepo()),
        locationServiceProvider.overrideWithValue(gps),
        onlineProvider.overrideWith((ref) => Stream.value(true)),
      ]);
      addTearDown(container.dispose);

      await container.read(trackingControllerProvider.notifier).start('t1');
      expect(container.read(trackingControllerProvider).active, isTrue);
      expect(gps.positions.hasListener, isTrue);

      (container.read(authControllerProvider.notifier) as _Driver).expire();
      await _until(() => !container.read(trackingControllerProvider).active);
      expect(gps.positions.hasListener, isFalse, reason: 'plus aucune position partagée');
      expect(container.read(trackingControllerProvider).tripId, isNull);
    });
  });

  group('Fraîcheur des positions (horloge du serveur)', () {
    final now = DateTime(2026, 12, 11, 10);
    Map<String, dynamic> msg(DateTime recordedAt, [num? ageSeconds]) => {
          'busId': 'b1',
          'tripId': 't1',
          'routeId': 'r1',
          'latitude': 5.3,
          'longitude': -4.0,
          'recordedAt': recordedAt.toUtc().toIso8601String(),
          'ageSeconds': ?ageSeconds,
        };

    test('horloge du chauffeur en avance : une position vieille de 45 s n\'est pas « en direct »', () {
      final bus = BusLocation.fromJson(msg(now.add(const Duration(seconds: 50)), 45), now: now);
      expect(bus.freshness(now), Freshness.stale);
    });

    test('horloge du chauffeur en retard : une position reçue il y a 3 s reste « en direct »', () {
      final bus = BusLocation.fromJson(msg(now.subtract(const Duration(minutes: 2)), 3), now: now);
      expect(bus.freshness(now), Freshness.live);
      expect(bus.freshness(now.add(const Duration(seconds: 40))), Freshness.stale);
    });

    test('sans âge fourni par le serveur : repli sur l\'heure de mesure', () {
      final bus = BusLocation.fromJson(msg(now.subtract(const Duration(seconds: 40))), now: now);
      expect(bus.freshness(now), Freshness.stale);
    });
  });

  group('Annonces (GET /notifications)', () {
    test('types : perturbation signalée comme incident, annonce comme annonce', () {
      expect(ServiceMessage.fromJson({'type': 'LINE_INTERRUPTED', 'title': 't', 'message': 'm'}).isIncident, isTrue);
      expect(ServiceMessage.fromJson({'type': 'ANNOUNCEMENT', 'title': 't', 'message': 'm'}).isIncident, isFalse);
    });

    test('non lues affichées de la plus ancienne à la plus récente, puis marquées lues', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _Notifications();
      final container = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        authControllerProvider.overrideWith(_Student.new),
        transitRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(container.dispose);

      final received = <String>[];
      container.listen(serviceMessagesProvider, (_, next) {
        final m = next.value;
        if (m != null) received.add(m.id!);
      });

      await _until(() => repo.marked.length == 2);
      expect(received, ['n1', 'n2']);
      expect(repo.marked, ['n1', 'n2']);
    });
  });
}
