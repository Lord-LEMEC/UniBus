/// Mesure GPS envoyée au backend (cahier 6.2).
///
/// Le bus et le chauffeur ne sont PAS transmis : le serveur les déduit du
/// trajet et de la session authentifiée (cahier 6.2).
class GpsPoint {
  const GpsPoint({
    required this.tripId,
    required this.latitude,
    required this.longitude,
    required this.recordedAt,
    this.speed,
    this.heading,
    this.accuracy,
  });

  final String tripId;
  final double latitude;
  final double longitude;

  /// Vitesse en km/h.
  final double? speed;

  /// Cap en degrés (0 = nord).
  final double? heading;

  /// Précision horizontale en mètres.
  final double? accuracy;

  /// Heure de la mesure (UTC), conservée pour les renvois hors ligne.
  final DateTime recordedAt;

  /// Clé de déduplication : un trajet ne peut avoir deux mesures à la même ms.
  String get dedupKey => '$tripId@${recordedAt.millisecondsSinceEpoch}';

  Map<String, dynamic> toJson() => {
        'tripId': tripId,
        'latitude': latitude,
        'longitude': longitude,
        if (speed != null) 'speed': double.parse(speed!.toStringAsFixed(1)),
        if (heading != null) 'heading': heading!.round(),
        if (accuracy != null) 'accuracy': accuracy!.round(),
        'recordedAt': recordedAt.toUtc().toIso8601String(),
      };

  factory GpsPoint.fromJson(Map<String, dynamic> json) => GpsPoint(
        tripId: json['tripId'].toString(),
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        speed: (json['speed'] as num?)?.toDouble(),
        heading: (json['heading'] as num?)?.toDouble(),
        accuracy: (json['accuracy'] as num?)?.toDouble(),
        recordedAt: DateTime.parse(json['recordedAt'] as String),
      );
}
