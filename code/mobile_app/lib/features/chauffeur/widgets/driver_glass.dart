import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/transit.dart';
import '../../../widgets/basemap.dart';
import '../../../widgets/liquid_glass.dart';
import '../../../widgets/map_widgets.dart';
import '../../passager/student_style.dart';

/// Verre liquide du chauffeur : le même que l'espace étudiant (flou,
/// saturation, reflet, liseré lumineux), teinté bleu nuit. Opacité un peu
/// plus forte que côté étudiant : le texte reste net d'un coup d'œil, en
/// conduite. Aucune animation. [highlight] : verre cobalt pour la carte
/// « Bus attribué ».
class DriverGlass extends StatelessWidget {
  const DriverGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.highlight = false,
    this.radius = AppRadius.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlight;
  final double radius;

  @override
  Widget build(BuildContext context) => LiquidGlass(
        radius: radius,
        padding: padding,
        tint: highlight ? StudentColors.cobalt : StudentColors.navy,
        tintOpacity: highlight ? 0.42 : 0.58,
        child: child,
      );
}

/// Fond du tableau de bord : la carte de la ligne du chauffeur, fixe (aucun
/// geste, aucune animation), sous un voile bleu nuit. Donne de la matière au
/// verre et rappelle d'un coup d'œil le trajet du jour.
class DriverBackdrop extends ConsumerWidget {
  const DriverBackdrop({super.key, this.route});
  final RouteLine? route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = route?.path ?? const <LatLng>[];
    final fit = path.length > 1
        ? CameraFit.coordinates(
            coordinates: path,
            padding: const EdgeInsets.fromLTRB(40, 160, 40, 220),
          )
        : null;
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: path.isNotEmpty ? path.first : const LatLng(5.3460, -3.9880),
                initialZoom: 13.5,
                initialCameraFit: fit,
                backgroundColor: StudentColors.night,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
              ),
              children: [
                ...baseMapLayers(ref.watch(driverBasemapProvider)),
                if (path.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: path,
                        strokeWidth: 7,
                        color: StudentColors.cobalt.withValues(alpha: 0.7),
                      ),
                    ],
                  ),
              ],
            ),
            // Voile bleu nuit : la carte reste devinable, le texte reste net.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    StudentColors.night.withValues(alpha: 0.85),
                    StudentColors.night.withValues(alpha: 0.25),
                    StudentColors.night.withValues(alpha: 0.65),
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
