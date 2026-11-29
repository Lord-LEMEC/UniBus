import 'package:latlong2/latlong.dart';

import '../core/config/app_config.dart';
import 'enums.dart';

/// Bus de la flotte (table `buses`). Côté admin : gestion du parc + supervision
/// de la position en temps réel lorsqu'un trajet est actif.
class Bus {
  const Bus({
    required this.id,
    required this.registrationNumber,
    required this.number,
    required this.capacity,
    required this.status,
    this.description,
    this.lineId,
    this.position,
    this.lastUpdate,
    this.speedKmh,
  });

  final String id;

  /// Immatriculation, par exemple « 1234 AB 01 ».
  final String registrationNumber;

  /// Numéro affiché du bus, par exemple « 12 ».
  final String number;
  final int capacity;
  final ActivityStatus status;
  final String? description;

  /// Ligne actuellement affectée (si en service).
  final String? lineId;

  /// Dernière position connue (si un trajet est actif).
  final LatLng? position;
  final DateTime? lastUpdate;
  final double? speedKmh;

  /// Un bus est « en circulation » s'il a une position récente.
  bool get isOnRoad => position != null && lastUpdate != null;

  PositionFreshness freshnessAt(DateTime now) {
    if (lastUpdate == null) return PositionFreshness.unavailable;
    final age = now.difference(lastUpdate!);
    if (age <= AppConfig.livePositionMaxAge) return PositionFreshness.live;
    if (age <= AppConfig.staleCutoff) return PositionFreshness.stale;
    return PositionFreshness.unavailable;
  }

  Bus copyWith({
    String? registrationNumber,
    String? number,
    int? capacity,
    ActivityStatus? status,
    String? description,
    String? lineId,
  }) {
    return Bus(
      id: id,
      registrationNumber: registrationNumber ?? this.registrationNumber,
      number: number ?? this.number,
      capacity: capacity ?? this.capacity,
      status: status ?? this.status,
      description: description ?? this.description,
      lineId: lineId ?? this.lineId,
      position: position,
      lastUpdate: lastUpdate,
      speedKmh: speedKmh,
    );
  }
}
