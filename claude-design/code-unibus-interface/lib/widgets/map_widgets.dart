import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../core/config/env.dart';
import '../core/theme/app_theme.dart';
import '../models/bus_location.dart';

/// Fond de carte OpenStreetMap (attribution obligatoire affichée).
List<Widget> baseMapLayers() => [
      TileLayer(
        urlTemplate: Env.tileUrl,
        userAgentPackageName: Env.packageName,
        maxZoom: 19,
      ),
    ];

Widget osmAttribution() => const SimpleAttributionWidget(
      source: Text('OpenStreetMap contributors'),
    );

/// Marqueur de bus : pastille orientée selon le cap, couleur selon la
/// fraîcheur de la position (jamais « en direct » si la position est ancienne).
class BusMarkerIcon extends StatelessWidget {
  const BusMarkerIcon({
    super.key,
    required this.color,
    required this.freshness,
    this.heading,
    this.label,
    this.selected = false,
    this.paused = false,
  });

  final Color color;
  final Freshness freshness;
  final double? heading;
  final String? label;
  final bool selected;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final faded = freshness != Freshness.live || paused;
    final c = faded ? AppColors.neutral : color;
    final size = selected ? 46.0 : 38.0;
    return Semantics(
      label: 'Bus ${label ?? ''}',
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (heading != null && !faded)
            Transform.rotate(
              angle: heading! * math.pi / 180,
              child: Align(
                alignment: Alignment.topCenter,
                child: Icon(Icons.navigation_rounded, size: size * 0.5, color: c),
              ),
            ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size * 0.72,
            height: size * 0.72,
            decoration: BoxDecoration(
              color: faded ? Colors.white : c,
              shape: BoxShape.circle,
              border: Border.all(color: faded ? c : Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: c.withValues(alpha: 0.35),
                  blurRadius: selected ? 14 : 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              paused ? Icons.pause_rounded : Icons.directions_bus_rounded,
              size: size * 0.36,
              color: faded ? c : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Position du chauffeur lui-même (point bleu).
class SelfMarker extends StatelessWidget {
  const SelfMarker({super.key, this.heading});
  final double? heading;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.18),
            ),
          ),
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary,
              border: Border.all(color: Colors.white, width: 3),
            ),
          ),
        ],
      );
}

class StopDot extends StatelessWidget {
  const StopDot({super.key, required this.color, this.highlighted = false});
  final Color color;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: highlighted ? 4 : 3),
        ),
      );
}
