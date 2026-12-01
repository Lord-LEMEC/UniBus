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
    PositionFreshness.stale =>
      (color: AppColors.warnFg, label: 'Non actualisée'),
    PositionFreshness.unavailable => (color: AppColors.stale, label: 'Hors ligne'),
  };
}

/// Types de carte proposés. Fonds MapTiler (détaillés : rues, POI, bâtiments)
/// pour Nocturne/Clair, imagerie Esri pour Satellite/Relief.
enum _MapStyle {
  nocturne('Nocturne', Icons.dark_mode_outlined),
  clair('Clair', Icons.map_outlined),
  satellite('Satellite', Icons.satellite_alt_outlined),
  relief('Relief', Icons.terrain_outlined);

  const _MapStyle(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Carte temps réel des bus en circulation (flutter_map + MapTiler).
/// Partagée par le tableau de bord et la supervision.
///
/// Un bouton flottant permet de changer de type de carte (Nocturne / Clair /
/// Satellite / Relief), à la manière de Google Maps.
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
  _MapStyle _style = _MapStyle.nocturne;
  bool _pickerOpen = false;

  bool get _isDark => _style == _MapStyle.nocturne;

  String get _attribution => switch (_style) {
        _MapStyle.nocturne || _MapStyle.clair => '© MapTiler · © OpenStreetMap',
        _MapStyle.satellite || _MapStyle.relief => '© Esri',
      };

  /// Couches de tuiles selon le type de carte.
  List<Widget> _baseLayers() {
    final ua = AppConfig.userAgentPackage;
    switch (_style) {
      case _MapStyle.nocturne:
        return [TileLayer(urlTemplate: AppConfig.mapNocturneUrl, userAgentPackageName: ua)];
      case _MapStyle.clair:
        return [TileLayer(urlTemplate: AppConfig.mapLightUrl, userAgentPackageName: ua)];
      case _MapStyle.satellite:
        return [
          TileLayer(urlTemplate: AppConfig.mapSatelliteUrl, userAgentPackageName: ua),
          TileLayer(urlTemplate: AppConfig.mapSatelliteLabelsUrl, userAgentPackageName: ua),
        ];
      case _MapStyle.relief:
        return [TileLayer(urlTemplate: AppConfig.mapReliefUrl, userAgentPackageName: ua)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final buses = ref.watch(busesProvider).where((b) => b.isOnRoad).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          FlutterMap(
            key: ValueKey('busmap-${widget.tag}'),
            mapController: _mapController,
            options: MapOptions(
              initialCenter: AppConfig.initialMapCenter,
              initialZoom: AppConfig.initialMapZoom,
              backgroundColor:
                  _isDark ? const Color(0xFF0F172A) : AppColors.mapBackground,
              onTap: (_, __) {
                if (_pickerOpen) setState(() => _pickerOpen = false);
              },
            ),
            children: [
              ..._baseLayers(),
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
          // Attribution (obligatoire).
          Positioned(
            left: 6,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _attribution,
                style: const TextStyle(fontSize: 9, color: AppColors.muted),
              ),
            ),
          ),
          // Légende.
          Positioned(
            left: 12,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8),
                ],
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
          // Compteur de bus.
          Positioned(
            right: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8),
                ],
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
          // Bouton « type de carte », sous le compteur.
          Positioned(
            right: 12,
            top: 58,
            child: _MapStyleButton(
              onPressed: () => setState(() => _pickerOpen = !_pickerOpen),
            ),
          ),
          if (_pickerOpen)
            Positioned(
              right: 12,
              top: 112,
              child: _MapStylePicker(
                current: _style,
                onSelect: (s) => setState(() {
                  _style = s;
                  _pickerOpen = false;
                }),
                onClose: () => setState(() => _pickerOpen = false),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bouton rond flottant pour ouvrir le sélecteur de type de carte.
class _MapStyleButton extends StatelessWidget {
  const _MapStyleButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: const Icon(Icons.layers_outlined,
              color: AppColors.skyDeep, size: 24),
        ),
      ),
    );
  }
}

/// Panneau « Type de carte » : Nocturne / Clair / Satellite / Relief.
class _MapStylePicker extends StatelessWidget {
  const _MapStylePicker({
    required this.current,
    required this.onSelect,
    required this.onClose,
  });

  final _MapStyle current;
  final ValueChanged<_MapStyle> onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 268,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Type de carte',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onClose,
                child:
                    const Icon(Icons.close, size: 18, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final s in _MapStyle.values) ...[
                Expanded(
                  child: _StyleOption(
                    style: s,
                    selected: s == current,
                    onTap: () => onSelect(s),
                  ),
                ),
                if (s != _MapStyle.values.last) const SizedBox(width: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StyleOption extends StatelessWidget {
  const _StyleOption({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final _MapStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.skyTint : AppColors.snow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.sky : AppColors.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Icon(
              style.icon,
              size: 24,
              color: selected ? AppColors.skyDeep : AppColors.muted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            style.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.skyDeep : AppColors.muted,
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
          // Gros rond lumineux avec l'icône du bus.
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
