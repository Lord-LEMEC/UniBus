import 'package:latlong2/latlong.dart';

/// Bus (cahier 5.2).
class Bus {
  const Bus({
    required this.id,
    required this.busNumber,
    required this.registrationNumber,
    this.capacity,
  });

  final String id;
  final String busNumber;
  final String registrationNumber;
  final int? capacity;

  factory Bus.fromJson(Map<String, dynamic> json) => Bus(
        id: json['id'].toString(),
        busNumber: (json['busNumber'] ?? '') as String,
        registrationNumber: (json['registrationNumber'] ?? '') as String,
        capacity: (json['capacity'] as num?)?.toInt(),
      );
}

/// Arrêt (POINT PostGIS côté serveur, exposé en latitude/longitude).
class Stop {
  const Stop({
    required this.id,
    required this.name,
    required this.position,
    this.order = 0,
    this.description,
  });

  final String id;
  final String name;
  final LatLng position;
  final int order;
  final String? description;

  factory Stop.fromJson(Map<String, dynamic> json) => Stop(
        id: json['id'].toString(),
        name: (json['name'] ?? '') as String,
        position: LatLng(
          (json['latitude'] as num).toDouble(),
          (json['longitude'] as num).toDouble(),
        ),
        order: (json['stopOrder'] as num?)?.toInt() ?? 0,
        description: json['description'] as String?,
      );
}

/// Ligne (LINESTRING PostGIS côté serveur, exposée en GeoJSON).
class RouteLine {
  const RouteLine({
    required this.id,
    required this.name,
    required this.destination,
    required this.path,
    this.startPoint,
    this.active = true,
  });

  final String id;
  final String name;
  final String destination;
  final String? startPoint;
  final List<LatLng> path;
  final bool active;

  /// Lit `geometry` au format GeoJSON : { type: LineString, coordinates: [[lng, lat], ...] }.
  factory RouteLine.fromJson(Map<String, dynamic> json) {
    final geometry = json['geometry'];
    final coords = geometry is Map ? geometry['coordinates'] as List? : null;
    return RouteLine(
      id: json['id'].toString(),
      name: (json['name'] ?? '') as String,
      destination: (json['endPoint'] ?? json['destination'] ?? '') as String,
      startPoint: json['startPoint'] as String?,
      active: (json['status'] ?? 'ACTIVE') == 'ACTIVE',
      path: [
        for (final c in coords ?? const [])
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ],
    );
  }
}
