import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/bus.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import '../config/app_config.dart';
import '../theme/app_colors.dart';

/// Couleurs associées à la fraîcheur d'une position (cahier des charges §6.4).
({Color color, String label}) _freshnessStyle(PositionFreshness f) {
  return switch (f) {
    PositionFreshness.live => (color: AppColors.liveFg, label: 'En direct'),
    PositionFreshness.stale => (color: AppColors.warnFg, label: 'Non actualisée'),
    PositionFreshness.unavailable => (color: AppColors.stale, label: 'Hors ligne'),
  };
}

/// Carte temps réel des bus en circulation. Partagée par le tableau de bord
/// et l'écran de supervision. Chaque bus est un marqueur coloré selon la
/// fraîcheur de sa dernière position.
///
/// StatefulWidget avec son PROPRE MapController et une clé unique ([tag]) :
/// indispensable pour éviter le conflit « Duplicate GlobalKey » quand deux
/// cartes existent dans l'application (tableau de bord + supervision).
class LiveBusMap extends ConsumerStatefulWidget {
  const LiveBusMap({super.key, this.onBusTap, this.tag = 'map'});

  final void Function(Bus bus)? onBusTap;

  /// Identifiant unique de cette carte (un par écran).
  final String tag;

  @override
  ConsumerState<LiveBusMap> createState() => _LiveBusMapState();
}

class _LiveBusMapState extends ConsumerState<LiveBusMap> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final buses =
        ref.watch(busesProvider).where((b) => b.isOnRoad).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          FlutterMap(
            key: ValueKey('busmap-${widget.tag}'),
            mapController: _mapController,
            options: const MapOptions(
              initialCenter: AppConfig.initialMapCenter,
              initialZoom: AppConfig.initialMapZoom,
              backgroundColor: Color(0xFF0F172A),
            ),
            children: [
              // Fond sombre « nocturne ».
              TileLayer(
                urlTemplate: AppConfig.tileUrl,
                userAgentPackageName: AppConfig.userAgentPackage,
              ),
              // Noms de rues / lieux par-dessus le fond.
              TileLayer(
                urlTemplate: AppConfig.tileLabelsUrl,
                userAgentPackageName: AppConfig.userAgentPackage,
              ),
              MarkerLayer(
                markers: [
                  for (final bus in buses)
                    Marker(
                      point: bus.position!,
                      width: 84,
                      height: 92,
                      alignment: Alignment.bottomCenter,
                      child: _BusMarker(
                        number: bus.number,
                        color: _freshnessStyle(bus.freshnessAt(now)).color,
                        onTap: widget.onBusTap == null
                            ? null
                            : () => widget.onBusTap!(bus),
                      ),
                    ),
                ],
              ),
            ],
          ),
          // Attribution du fond de carte (obligatoire).
          Positioned(
            right: 6,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                AppConfig.mapAttribution,
                style: TextStyle(fontSize: 9, color: AppColors.muted),
              ),
            ),
          ),
          // Légende.
          Positioned(
            left: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final f in PositionFreshness.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _freshnessStyle(f).color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _freshnessStyle(f).label,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.ink),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Compteur de bus affichés.
          Positioned(
            right: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.directions_bus_rounded,
                      size: 16, color: AppColors.skyDeep),
                  const SizedBox(width: 6),
                  Text(
                    '${buses.length} bus en circulation',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BusMarker extends StatelessWidget {
  const _BusMarker({required this.number, required this.color, this.onTap});

  final String number;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pastille avec le numéro du bus.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 11,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 3),
          // Gros rond lumineux avec l'icône du bus (style carte étudiant).
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.5),
                  blurRadius: 12,
                  spreadRadius: 2,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.directions_bus_rounded,
              size: 24,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
