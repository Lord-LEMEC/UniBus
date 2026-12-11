import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/transit.dart';
import '../../../widgets/map_widgets.dart';
import '../tracking_controller.dart';

/// Carte compacte : tracé de la ligne et position réelle du chauffeur.
class DriverMap extends ConsumerStatefulWidget {
  const DriverMap({super.key, required this.route});
  final RouteLine route;

  @override
  ConsumerState<DriverMap> createState() => _DriverMapState();
}

class _DriverMapState extends ConsumerState<DriverMap> {
  final _controller = MapController();
  bool _follow = true;
  bool _ready = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fix = ref.watch(trackingControllerProvider.select((s) => s.lastFix));
    final me = fix == null ? null : LatLng(fix.latitude, fix.longitude);

    ref.listen(trackingControllerProvider.select((s) => s.lastFix), (_, next) {
      if (_follow && _ready && next != null) {
        _controller.move(LatLng(next.latitude, next.longitude), _controller.camera.zoom);
      }
    });

    final path = widget.route.path;
    final center = me ?? (path.isNotEmpty ? path.first : const LatLng(5.3460, -3.9880));

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: SizedBox(
        height: 220,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: center,
                initialZoom: 15,
                onMapReady: () => _ready = true,
                onPositionChanged: (_, hasGesture) {
                  if (hasGesture && _follow) setState(() => _follow = false);
                },
              ),
              children: [
                ...baseMapLayers(),
                if (path.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: path,
                        strokeWidth: 5,
                        color: AppColors.primary.withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                if (me != null)
                  MarkerLayer(
                    markers: [Marker(point: me, width: 40, height: 40, child: const SelfMarker())],
                  ),
                osmAttribution(),
              ],
            ),
            if (!_follow && me != null)
              Positioned(
                right: 10,
                top: 10,
                child: FloatingActionButton.small(
                  heroTag: 'recenter',
                  tooltip: 'Recentrer sur ma position',
                  onPressed: () {
                    setState(() => _follow = true);
                    _controller.move(me, 16);
                  },
                  child: const Icon(Icons.my_location),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
