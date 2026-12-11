import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

const _distance = Distance();

double metersBetween(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

/// Résultat de la projection d'un point sur un tracé.
class PathProjection {
  const PathProjection({required this.along, required this.offset});

  /// Distance parcourue depuis le début du tracé jusqu'au point projeté (m).
  final double along;

  /// Distance entre le point et le tracé (m) : sert à détecter un bus
  /// « hors itinéraire » (cahier 7).
  final double offset;
}

/// Outils de calcul le long d'une ligne (tracé réel, cahier 7).
class PathGeometry {
  PathGeometry(this.points) : _cumulative = _cumulate(points);

  final List<LatLng> points;
  final List<double> _cumulative;

  double get length => _cumulative.isEmpty ? 0 : _cumulative.last;

  static List<double> _cumulate(List<LatLng> pts) {
    final out = <double>[];
    var total = 0.0;
    for (var i = 0; i < pts.length; i++) {
      if (i > 0) total += metersBetween(pts[i - 1], pts[i]);
      out.add(total);
    }
    return out;
  }

  /// Projette [p] sur le segment le plus proche (approximation plane locale,
  /// précise à quelques mètres à l'échelle d'une ville).
  PathProjection project(LatLng p) {
    if (points.length < 2) {
      return PathProjection(
        along: 0,
        offset: points.isEmpty ? double.infinity : metersBetween(points.first, p),
      );
    }
    final cosLat = math.cos(p.latitudeInRad);
    var best = const PathProjection(along: 0, offset: double.infinity);
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      final ax = a.longitude * cosLat, ay = a.latitude;
      final bx = b.longitude * cosLat, by = b.latitude;
      final px = p.longitude * cosLat, py = p.latitude;
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0
          ? 0.0
          : (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
      final proj = LatLng(a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t);
      final offset = metersBetween(p, proj);
      if (offset < best.offset) {
        best = PathProjection(
          along: _cumulative[i] + metersBetween(a, proj),
          offset: offset,
        );
      }
    }
    return best;
  }

  /// Point situé à [along] mètres du début du tracé, et cap à cet endroit.
  ({LatLng point, double heading}) pointAt(double along) {
    if (points.length < 2) {
      return (point: points.isEmpty ? const LatLng(0, 0) : points.first, heading: 0);
    }
    final s = along.clamp(0.0, length);
    var i = 0;
    while (i < _cumulative.length - 2 && _cumulative[i + 1] < s) {
      i++;
    }
    final a = points[i], b = points[i + 1];
    final seg = _cumulative[i + 1] - _cumulative[i];
    final t = seg == 0 ? 0.0 : (s - _cumulative[i]) / seg;
    return (
      point: LatLng(a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t),
      heading: (_distance.bearing(a, b) + 360) % 360,
    );
  }
}
