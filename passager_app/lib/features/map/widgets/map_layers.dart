// ignore_for_file: depend_on_referenced_packages
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/data/models.dart';
import '../services/bus_tracking_service.dart';

/// Couche de marqueurs et tracés pour la carte UniBus.
/// Chaque méthode retourne une couche flutter_map indépendante.
class UniBusMapLayers {
  UniBusMapLayers._();

  // ───────────────────────────────────────────────────────
  // Couche itinéraire (polylines)
  // ───────────────────────────────────────────────────────

  /// Retourne la couche polyline du trajet (passé + restant).
  static PolylineLayer buildRouteLayer({
    required List<LatLng> routePoints,
    required int traveledUpToIndex,
    required GpsFreshness freshness,
  }) {
    final traveledPoints = traveledUpToIndex > 0 && traveledUpToIndex <= routePoints.length
        ? routePoints.sublist(0, traveledUpToIndex)
        : <LatLng>[];
    final remainingPoints = traveledUpToIndex < routePoints.length
        ? routePoints.sublist(traveledUpToIndex)
        : <LatLng>[];

    return PolylineLayer(
      polylines: [
        // Partie restante — pointillés fins
        if (remainingPoints.length >= 2)
          Polyline(
            points: remainingPoints,
            color: AppColors.outlineVariant,
            strokeWidth: 4.0,
            // Note: StrokePattern.dashed segments must be non-const
            pattern: StrokePattern.dashed(segments: const [12, 8]),
          ),
        // Partie parcourue — trait plein bleu primaire
        if (traveledPoints.length >= 2)
          Polyline(
            points: traveledPoints,
            color: freshness == GpsFreshness.unavailable
                ? AppColors.outline
                : AppColors.primary,
            strokeWidth: 5.0,
            strokeCap: StrokeCap.round,
          ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Couche arrêts
  // ───────────────────────────────────────────────────────

  /// Retourne la couche des marqueurs d'arrêts.
  static MarkerLayer buildStopsLayer({
    required List<BusStopGeo> stops,
    required String? selectedStopId,
    required ValueChanged<BusStopGeo> onStopTap,
  }) {
    return MarkerLayer(
      markers: stops.map((BusStopGeo stop) {
        final double markerSize = stop.isStudentStop
            ? 56
            : (stop.isTerminus ? 44 : 36);
        return Marker(
          point: stop.position,
          width: markerSize,
          height: markerSize,
          alignment: Alignment.center,
          child: GestureDetector(
            onTap: () => onStopTap(stop),
            child: _StopMarkerWidget(
              stop: stop,
              isSelected: selectedStopId == stop.id,
            ),
          ),
        );
      }).toList(),
    );
  }

  // ───────────────────────────────────────────────────────
  // Marqueur du car
  // ───────────────────────────────────────────────────────

  static MarkerLayer buildBusMarkerLayer({
    required LatLng position,
    required double heading,
    required GpsFreshness freshness,
    required String busCode,
    required VoidCallback onTap,
  }) {
    return MarkerLayer(
      markers: [
        Marker(
          point: position,
          width: 72,
          height: 90,
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: onTap,
            child: _BusMarkerWidget(
              busCode: busCode,
              heading: heading,
              freshness: freshness,
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Marqueur étudiant (point bleu avec halo)
  // ───────────────────────────────────────────────────────

  static MarkerLayer buildStudentMarkerLayer({required LatLng position}) {
    return MarkerLayer(
      markers: [
        Marker(
          point: position,
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: const _StudentMarkerWidget(),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// WIDGET : marqueur d'arrêt
// ─────────────────────────────────────────────────────────────────

class _StopMarkerWidget extends StatelessWidget {
  const _StopMarkerWidget({required this.stop, required this.isSelected});

  final BusStopGeo stop;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    if (stop.isStudentStop) {
      return _PulsingStudentStop(isSelected: isSelected);
    } else if (stop.isTerminus) {
      return _TerminusStop(isSelected: isSelected);
    } else if (stop.isNextStop) {
      return _NextStop(isSelected: isSelected);
    } else {
      return _DefaultStop(passed: stop.passed, isSelected: isSelected);
    }
  }
}

class _PulsingStudentStop extends StatefulWidget {
  const _PulsingStudentStop({required this.isSelected});
  final bool isSelected;

  @override
  State<_PulsingStudentStop> createState() => _PulsingStudentStopState();
}

class _PulsingStudentStopState extends State<_PulsingStudentStop>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // Halo pulsant
            Container(
              width: 44 + _animation.value * 12,
              height: 44 + _animation.value * 12,
              decoration: BoxDecoration(
                color: AppColors.goldBright
                    .withValues(alpha: 0.15 + _animation.value * 0.1),
                shape: BoxShape.circle,
              ),
            ),
            // Point central or
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: AppColors.goldBright,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.goldBright.withValues(alpha: 0.5),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TerminusStop extends StatelessWidget {
  const _TerminusStop({required this.isSelected});
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.white, width: 2),
      ),
    );
  }
}

class _NextStop extends StatelessWidget {
  const _NextStop({required this.isSelected});
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.4),
            blurRadius: 6,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class _DefaultStop extends StatelessWidget {
  const _DefaultStop({required this.passed, required this.isSelected});
  final bool passed;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: passed ? AppColors.primary : AppColors.outlineVariant,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// WIDGET : marqueur du car
// ─────────────────────────────────────────────────────────────────

class _BusMarkerWidget extends StatelessWidget {
  const _BusMarkerWidget({
    required this.busCode,
    required this.heading,
    required this.freshness,
  });

  final String busCode;
  final double heading;
  final GpsFreshness freshness;

  @override
  Widget build(BuildContext context) {
    final Color busColor = freshness == GpsFreshness.unavailable
        ? AppColors.outline
        : (freshness == GpsFreshness.stale
            ? AppColors.warning
            : AppColors.primary);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Label du car (code)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: busColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            boxShadow: [
              BoxShadow(
                color: busColor.withValues(alpha: 0.4),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            busCode,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(height: 2),
        // Icône du car avec direction
        Transform.rotate(
          angle: heading * math.pi / 180,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: busColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: busColor.withValues(alpha: 0.5),
                  blurRadius: 12,
                  spreadRadius: 2,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.directions_bus_rounded,
              size: 26,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// WIDGET : marqueur étudiant
// ─────────────────────────────────────────────────────────────────

class _StudentMarkerWidget extends StatelessWidget {
  const _StudentMarkerWidget();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF0EA5E9).withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
        ),
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF0EA5E9),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0EA5E9).withValues(alpha: 0.5),
                blurRadius: 8,
                spreadRadius: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
