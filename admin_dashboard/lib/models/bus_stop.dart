import 'package:latlong2/latlong.dart';

/// Arrêt (table `stops`). Position géographique (PostGIS POINT côté backend).
class BusStop {
  const BusStop({
    required this.id,
    required this.name,
    required this.position,
    this.description,
  });

  final String id;
  final String name;
  final LatLng position;
  final String? description;
}
