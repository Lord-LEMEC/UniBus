import 'enums.dart';

/// Ligne de bus (table `routes` + `route_stops`). Le tracé géographique
/// (LINESTRING PostGIS) sera géré au branchement du backend.
class BusLine {
  const BusLine({
    required this.id,
    required this.name,
    required this.destination,
    required this.status,
    this.stopIds = const [],
  });

  final String id;
  final String name;
  final String destination;
  final ActivityStatus status;

  /// Identifiants des arrêts, dans l'ordre de parcours.
  final List<String> stopIds;

  BusLine copyWith({
    String? name,
    String? destination,
    ActivityStatus? status,
    List<String>? stopIds,
  }) {
    return BusLine(
      id: id,
      name: name ?? this.name,
      destination: destination ?? this.destination,
      status: status ?? this.status,
      stopIds: stopIds ?? this.stopIds,
    );
  }
}
