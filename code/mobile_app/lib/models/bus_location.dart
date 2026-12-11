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
    this.heardAt,
  });

  final String busId;
  final String tripId;
  final String routeId;
  final String? busNumber;
  final LatLng position;

  /// km/h
  final double? speed;
  final double? heading;
  /// Heure de la mesure, selon l'horloge du téléphone du CHAUFFEUR :
  /// sert à l'affichage et à l'ordre des points, jamais à la fraîcheur.
  final DateTime recordedAt;

  /// Moment où le serveur a reçu la position, ramené sur l'horloge de CE
  /// téléphone (maintenant − `ageSeconds` calculé par le serveur). Les
  /// horloges des deux téléphones peuvent différer : seule cette valeur
  /// décide si la position est « en direct » (cahier 6.4).
  final DateTime? heardAt;

  /// Trajet suspendu par le chauffeur (événement trip:status).
  final bool paused;

  Freshness freshness([DateTime? now]) => freshnessOf(heardAt ?? recordedAt, now: now);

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
        heardAt: heardAt,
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
        heardAt: heardAt,
      );

  /// [now] : heure de réception du message (tests).
  factory BusLocation.fromJson(Map<String, dynamic> json, {DateTime? now}) => BusLocation(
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
        heardAt: switch (json['ageSeconds']) {
          final num age => (now ?? DateTime.now()).subtract(Duration(milliseconds: (age * 1000).round())),
          _ => null,
        },
      );
}
