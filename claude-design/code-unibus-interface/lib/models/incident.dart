import 'package:flutter/material.dart';

/// Types d'incident proposés au chauffeur (cahier 5.6).
enum IncidentType {
  breakdown('BREAKDOWN', 'Panne', Icons.build_circle_outlined),
  accident('ACCIDENT', 'Accident', Icons.car_crash_outlined),
  traffic('TRAFFIC', 'Embouteillage', Icons.traffic_outlined),
  roadBlocked('ROAD_BLOCKED', 'Route bloquée', Icons.block_outlined),
  security('SECURITY', 'Sécurité', Icons.shield_outlined),
  passenger('PASSENGER', 'Passager', Icons.person_outline),
  other('OTHER', 'Autre', Icons.more_horiz);

  const IncidentType(this.code, this.label, this.icon);
  final String code;
  final String label;
  final IconData icon;
}

/// Signalement envoyé par POST /incidents. Le bus et le chauffeur sont
/// déduits par le serveur à partir du trajet et de la session.
class IncidentDraft {
  const IncidentDraft({
    required this.type,
    required this.description,
    this.tripId,
    this.latitude,
    this.longitude,
  });

  final IncidentType type;
  final String description;
  final String? tripId;
  final double? latitude;
  final double? longitude;

  Map<String, dynamic> toJson() => {
        'type': type.code,
        'description': description,
        if (tripId != null) 'tripId': tripId,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      };
}
