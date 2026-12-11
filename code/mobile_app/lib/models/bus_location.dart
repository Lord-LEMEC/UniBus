import 'package:latlong2/latlong.dart';

import '../core/config/env.dart';

/// Fraîcheur d'une position (cahier 4.3 et 6.4) : une position ancienne ne
/// doit jamais être présentée comme une position en direct.
enum Freshness { live, stale, unavailable }

Freshness freshnessOf(DateTime? recordedAt, {DateTime? now}) {
  if (recordedAt == null) return Freshness.unavailable;
  final age = (now ?? DateTime.now()).difference(recordedAt);
  if (age <= Env.staleAfter) return Freshness.live;
  if (age <= Env.unavailableAfter) return Freshness.stale;
  return Freshness.unavailable;
}

/// Position diffusée par le serveur (événement Socket.IO `bus:location`
/// et GET /buses/active).
class BusLocation {
  const BusLocation({
    required this.busId,
    required this.tripId,
    required this.routeId,
    required this.position,
    required this.recordedAt,
    this.busNumber,
    this.speed,
    this.heading,
    this.paused = false,
  });

  final String busId;
  final String tripId;
  final String routeId;
  final String? busNumber;
  final LatLng position;

  /// km/h
  final double? speed;
  final double? heading;
  final DateTime recordedAt;

  /// Trajet suspendu par le chauffeur (événement trip:status).
  final bool paused;

  Freshness freshness([DateTime? now]) => freshnessOf(recordedAt, now: now);

  BusLocation withBusNumber(String? number) => BusLocation(
        busId: busId,
        tripId: tripId,
        routeId: routeId,
        busNumber: number,
        position: position,
        speed: speed,
        heading: heading,
        recordedAt: recordedAt,
        paused: paused,
      );

  BusLocation copyWith({bool? paused}) => BusLocation(
        busId: busId,
        tripId: tripId,
        routeId: routeId,
        busNumber: busNumber,
        position: position,
        speed: speed,
        heading: heading,
        recordedAt: recordedAt,
        paused: paused ?? this.paused,
      );

  factory BusLocation.fromJson(Map<String, dynamic> json) => BusLocation(
        busId: json['busId'].toString(),
        tripId: json['tripId'].toString(),
        routeId: json['routeId'].toString(),
        busNumber: json['busNumber'] as String?,
        position: LatLng(
          (json['latitude'] as num).toDouble(),
          (json['longitude'] as num).toDouble(),
        ),
        speed: (json['speed'] as num?)?.toDouble(),
        heading: (json['heading'] as num?)?.toDouble(),
        recordedAt: DateTime.parse(json['recordedAt'] as String).toLocal(),
        paused: json['tripStatus'] == 'PAUSED',
      );
}
