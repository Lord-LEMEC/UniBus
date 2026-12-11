import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/transit.dart';
import '../../../widgets/map_widgets.dart';

/// Verre liquide du chauffeur : version « plein jour », très lisible.
///
/// Verre clair très opaque (le texte reste noir sur presque blanc, lisible au
/// soleil), léger flou et saturation de la carte dessous, liseré blanc sur le
/// bord éclairé. Aucune animation. [dark] : verre bleu nuit pour la carte
/// « Bus attribué » (texte blanc).
class DriverGlass extends StatelessWidget {
  const DriverGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.dark = false,
    this.radius = AppRadius.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool dark;
  final double radius;

  /// Légère saturation sous le verre : la carte « transpire » sans gêner.
  static const List<double> _saturate = [
    1.24, -0.2, -0.04, 0, 0, //
    -0.06, 1.1, -0.04, 0, 0, //
    -0.06, -0.2, 1.26, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final tint = dark ? AppColors.navy : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: dark ? 0.28 : 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: const ColorFilter.matrix(_saturate),
            inner: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          ),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: r,
              // Opacité élevée : lisibilité d'abord (conduite, plein soleil).
              color: tint.withValues(alpha: dark ? 0.86 : 0.78),
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.9),
                width: 1.2,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Fond du tableau de bord : la carte de la ligne du chauffeur, fixe (aucun
/// geste, aucune animation), sous un voile clair. Donne de la matière au
/// verre et rappelle d'un coup d'œil le trajet du jour.
class DriverBackdrop extends StatelessWidget {
  const DriverBackdrop({super.key, this.route});
  final RouteLine? route;

  @override
  Widget build(BuildContext context) {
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
                backgroundColor: AppColors.background,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
              ),
              children: [
                ...baseMapLayers(),
                if (path.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: path,
                        strokeWidth: 7,
                        color: AppColors.primary.withValues(alpha: 0.55),
                      ),
                    ],
                  ),
              ],
            ),
            // Voile clair : la carte reste devinable, le texte reste net.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.background.withValues(alpha: 0.92),
                    AppColors.background.withValues(alpha: 0.45),
                    AppColors.background.withValues(alpha: 0.7),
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
