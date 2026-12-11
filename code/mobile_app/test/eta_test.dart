import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:unibus_mobile/core/utils/geo.dart';
import 'package:unibus_mobile/features/passager/eta.dart';
import 'package:unibus_mobile/models/bus_location.dart';
import 'package:unibus_mobile/models/transit.dart';

// Tracé d'essai : ligne droite vers l'est, environ 2,2 km.
const _path = [LatLng(5.3460, -3.9880), LatLng(5.3460, -3.9680)];
const _route = RouteLine(id: 'r', name: 'L', destination: 'Est', path: _path);
final _geo = PathGeometry(_path);

Stop _stopAt(String id, double along) =>
    Stop(id: id, name: id, position: _geo.pointAt(along).point);

BusLocation _bus({
  required double along,
  double? speed = 36,
  double? heading = 90,
  Duration age = Duration.zero,
  LatLng? at,
}) =>
    BusLocation(
      busId: 'b',
      tripId: 't',
      routeId: 'r',
      position: at ?? _geo.pointAt(along).point,
      speed: speed,
      heading: heading,
      recordedAt: DateTime(2026, 1, 1, 12).subtract(age),
    );

final _now = DateTime(2026, 1, 1, 12);

void main() {
  final stops = [_stopAt('A', 0), _stopAt('B', 1000), _stopAt('C', 2000)];

  test('fraîcheur : direct, non actualisée, indisponible', () {
    expect(freshnessOf(_now.subtract(const Duration(seconds: 10)), now: _now), Freshness.live);
    expect(freshnessOf(_now.subtract(const Duration(seconds: 45)), now: _now), Freshness.stale);
    expect(freshnessOf(_now.subtract(const Duration(minutes: 10)), now: _now), Freshness.unavailable);
    expect(freshnessOf(null), Freshness.unavailable);
  });

  test('prochain arrêt et ETA calculés le long du tracé', () {
    final eta = estimateArrival(bus: _bus(along: 400), route: _route, stops: stops, now: _now);
    expect(eta.reliability, EtaReliability.good);
    expect(eta.nextStop!.id, 'B');
    expect(eta.distanceMeters, closeTo(600, 15));
    // 600 m à 36 km/h (10 m/s) = 60 s
    expect(eta.duration!.inSeconds, closeTo(60, 3));
  });

  test('sens retour : le cap inversé change le prochain arrêt', () {
    final eta = estimateArrival(
        bus: _bus(along: 1500, heading: 270), route: _route, stops: stops, now: _now);
    expect(eta.nextStop!.id, 'B');
    expect(eta.distanceMeters, closeTo(500, 15));
  });

  test('position ancienne : estimation indisponible', () {
    final eta = estimateArrival(
        bus: _bus(along: 400, age: const Duration(minutes: 1)),
        route: _route, stops: stops, now: _now);
    expect(eta.reliability, EtaReliability.unavailable);
    expect(eta.duration, isNull);
  });

  test('bus hors itinéraire : estimation indisponible', () {
    final eta = estimateArrival(
        bus: _bus(along: 0, at: const LatLng(5.3560, -3.9780)),
        route: _route, stops: stops, now: _now);
    expect(eta.reliability, EtaReliability.unavailable);
    expect(eta.reason, contains('hors itinéraire'));
  });

  test('bus à l\'arrêt : estimation signalée peu fiable', () {
    final eta = estimateArrival(
        bus: _bus(along: 400, speed: 0), route: _route, stops: stops, now: _now);
    expect(eta.reliability, EtaReliability.low);
    expect(eta.duration, isNotNull);
  });

  test('arrêt déjà dépassé pour un arrêt ciblé', () {
    final eta = estimateArrival(
        bus: _bus(along: 1500), route: _route, stops: stops, target: stops[1], now: _now);
    expect(eta.reliability, EtaReliability.unavailable);
  });
}
