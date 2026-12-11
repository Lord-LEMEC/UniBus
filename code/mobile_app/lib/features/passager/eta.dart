import '../../core/utils/geo.dart';
import '../../models/bus_location.dart';
import '../../models/transit.dart';

enum EtaReliability { good, low, unavailable }

class EtaResult {
  const EtaResult({required this.reliability, this.nextStop, this.distanceMeters, this.duration, this.reason});

  final EtaReliability reliability;
  final Stop? nextStop;
  final double? distanceMeters;
  final Duration? duration;

  /// Explication affichée quand l'estimation est indisponible ou peu fiable.
  final String? reason;
}

/// Distance maximale au tracé avant de considérer le bus hors itinéraire.
const _offRouteMeters = 150.0;

/// Vitesse de repli (km/h) quand le bus est arrêté : circulation urbaine.
const _fallbackSpeedKmh = 18.0;

/// Estimation du temps d'arrivée (cahier 7).
///
/// Distance mesurée le long du tracé réel de la ligne, divisée par la
/// vitesse récente. Indisponible si la position est ancienne ou hors
/// itinéraire ; « peu fiable » si le bus est à l'arrêt ou la vitesse inconnue.
/// L'estimation est calculée côté téléphone à partir des données diffusées ;
/// le backend pourra fournir la sienne plus tard (voir DECISIONS.md, D-08).
EtaResult estimateArrival({
  required BusLocation bus,
  required RouteLine route,
  required List<Stop> stops,
  Stop? target,
  DateTime? now,
}) {
  final freshness = bus.freshness(now);
  if (freshness != Freshness.live) {
    return const EtaResult(
      reliability: EtaReliability.unavailable,
      reason: 'Position non actualisée : estimation impossible.',
    );
  }
  if (bus.paused) {
    return const EtaResult(reliability: EtaReliability.unavailable, reason: 'Trajet suspendu par le chauffeur.');
  }
  if (route.path.length < 2 || stops.isEmpty) {
    return const EtaResult(reliability: EtaReliability.unavailable, reason: 'Tracé de la ligne indisponible.');
  }

  final geo = PathGeometry(route.path);
  final busProj = geo.project(bus.position);
  if (busProj.offset > _offRouteMeters) {
    return const EtaResult(reliability: EtaReliability.unavailable, reason: 'Bus hors itinéraire.');
  }

  // Sens de circulation : le cap du bus comparé au sens du tracé. Si le bus
  // roule dans le sens inverse (retour), on raisonne sur le tracé inversé.
  final forwardHeading = geo.pointAt(busProj.along).heading;
  final reversed = bus.heading != null && _angleDiff(bus.heading!, forwardHeading) > 100;

  double alongOf(Stop s) {
    final a = geo.project(s.position).along;
    return reversed ? geo.length - a : a;
  }

  final busAlong = reversed ? geo.length - busProj.along : busProj.along;
  final ordered = [...stops]..sort((a, b) => alongOf(a).compareTo(alongOf(b)));

  Stop? stop;
  double? remaining;
  if (target != null) {
    final d = alongOf(target) - busAlong;
    if (d < -20) {
      return EtaResult(
        reliability: EtaReliability.unavailable,
        nextStop: target,
        reason: 'Le bus a déjà dépassé cet arrêt.',
      );
    }
    stop = target;
    remaining = d.clamp(0, double.infinity).toDouble();
  } else {
    for (final s in ordered) {
      final d = alongOf(s) - busAlong;
      if (d > 20) {
        stop = s;
        remaining = d;
        break;
      }
    }
    if (stop == null) {
      return const EtaResult(reliability: EtaReliability.unavailable, reason: 'Le bus arrive au terminus.');
    }
  }

  final speed = bus.speed;
  final lowSpeed = speed == null || speed < 5;
  final kmh = lowSpeed ? _fallbackSpeedKmh : speed.clamp(10, 60).toDouble();
  final seconds = remaining! / (kmh / 3.6);

  return EtaResult(
    reliability: lowSpeed ? EtaReliability.low : EtaReliability.good,
    nextStop: stop,
    distanceMeters: remaining,
    duration: Duration(seconds: seconds.round()),
    reason: lowSpeed ? 'Bus à l\'arrêt ou ralenti : estimation peu fiable.' : null,
  );
}

double _angleDiff(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

String formatEta(Duration d) {
  if (d.inSeconds < 60) return '< 1 min';
  return '${(d.inSeconds / 60).round()} min';
}
