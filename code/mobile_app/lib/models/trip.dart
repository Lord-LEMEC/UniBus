import 'transit.dart';

enum TripStatus {
  scheduled('SCHEDULED', 'Programmé'),
  inProgress('IN_PROGRESS', 'En cours'),
  paused('PAUSED', 'Suspendu'),
  completed('COMPLETED', 'Terminé'),
  cancelled('CANCELLED', 'Annulé');

  const TripStatus(this.code, this.label);
  final String code;
  final String label;

  /// Le backend nomme « ACTIVE » un trajet en cours.
  static TripStatus parse(String? value) {
    final code = value?.toUpperCase();
    if (code == 'ACTIVE') return TripStatus.inProgress;
    return TripStatus.values.firstWhere(
      (s) => s.code == code,
      orElse: () => TripStatus.scheduled,
    );
  }

  bool get isRunning => this == inProgress || this == paused;
  bool get isFinished => this == completed || this == cancelled;
}

/// Actions du chauffeur sur un trajet (POST /trips/:id/{action}).
enum TripAction {
  start('start'),
  pause('pause'),
  resume('resume'),
  end('end');

  const TripAction(this.path);
  final String path;
}

class Trip {
  const Trip({
    required this.id,
    required this.status,
    this.scheduledStart,
    this.startTime,
    this.endTime,
  });

  final String id;
  final TripStatus status;
  final DateTime? scheduledStart;
  final DateTime? startTime;
  final DateTime? endTime;

  Trip copyWith({TripStatus? status, DateTime? startTime, DateTime? endTime}) =>
      Trip(
        id: id,
        status: status ?? this.status,
        scheduledStart: scheduledStart,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
      );

  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
        id: json['id'].toString(),
        status: TripStatus.parse(json['status'] as String?),
        scheduledStart: _date(json['scheduledStart']),
        startTime: _date(json['startedAt'] ?? json['startTime']),
        endTime: _date(json['endedAt'] ?? json['endTime']),
      );

  static DateTime? _date(dynamic v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;
}

/// Ce que l'administration a attribué au chauffeur connecté :
/// le chauffeur ne choisit jamais son bus (cahier 2.1).
class DriverAssignment {
  const DriverAssignment({
    required this.driverName,
    required this.bus,
    required this.route,
    this.trip,
  });

  final String driverName;
  final Bus bus;
  final RouteLine route;

  /// Prochain trajet programmé ou trajet en cours ; null si aucun aujourd'hui.
  final Trip? trip;

  DriverAssignment withTrip(Trip? trip) => DriverAssignment(
        driverName: driverName,
        bus: bus,
        route: route,
        trip: trip,
      );

  factory DriverAssignment.fromJson(Map<String, dynamic> json) =>
      DriverAssignment(
        driverName: (json['driver']?['name'] ?? '') as String,
        bus: Bus.fromJson(json['bus'] as Map<String, dynamic>),
        route: RouteLine.fromJson(json['route'] as Map<String, dynamic>),
        trip: json['trip'] == null
            ? null
            : Trip.fromJson(json['trip'] as Map<String, dynamic>),
      );
}
