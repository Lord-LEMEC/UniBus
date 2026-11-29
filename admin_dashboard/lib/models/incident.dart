import 'package:latlong2/latlong.dart';

import 'enums.dart';

/// Incident signalé par un chauffeur (table `incidents`).
class Incident {
  const Incident({
    required this.id,
    required this.busId,
    required this.driverId,
    this.tripId,
    required this.type,
    required this.description,
    this.position,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String busId;
  final String driverId;
  final String? tripId;
  final String type;
  final String description;
  final LatLng? position;
  final IncidentStatus status;
  final DateTime createdAt;

  Incident copyWith({IncidentStatus? status}) {
    return Incident(
      id: id,
      busId: busId,
      driverId: driverId,
      tripId: tripId,
      type: type,
      description: description,
      position: position,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}
