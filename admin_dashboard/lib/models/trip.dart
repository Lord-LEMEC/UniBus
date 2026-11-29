import 'enums.dart';

/// Trajet (table `trips`) : affecte une ligne, un bus et un chauffeur.
class Trip {
  const Trip({
    required this.id,
    required this.busId,
    required this.driverId,
    required this.lineId,
    required this.startTime,
    this.endTime,
    required this.status,
  });

  final String id;
  final String busId;
  final String driverId;
  final String lineId;
  final DateTime startTime;
  final DateTime? endTime;
  final TripStatus status;

  Trip copyWith({
    String? busId,
    String? driverId,
    String? lineId,
    DateTime? startTime,
    DateTime? endTime,
    TripStatus? status,
  }) {
    return Trip(
      id: id,
      busId: busId ?? this.busId,
      driverId: driverId ?? this.driverId,
      lineId: lineId ?? this.lineId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      status: status ?? this.status,
    );
  }
}
