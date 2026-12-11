import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config/env.dart';
import '../../models/bus_location.dart';
import '../../widgets/liquid_glass.dart';
import 'bus_3d.dart';
import 'student_style.dart';

/// Carte nocturne de l'espace étudiant : une vraie carte complète (pays,
/// villes, communes, quartiers, rues, lieux : écoles, pharmacies, marchés,
/// arrêts…) affichée en bleu nuit.
///
/// Fond OpenStreetMap standard, recoloré par une matrice : inversion des
/// clartés (fond sombre, textes clairs), rotation de teinte de 180° pour
/// retrouver les couleurs d'origine (parcs verts, eau bleue), puis teinte bleu
/// nuit. Les tuiles publiques d'OpenStreetMap conviennent à la démo ; en
/// production, passer un fournisseur avec clé via --dart-define=NIGHT_TILE_URL=...
/// (règles d'usage d'OSM). Attribution obligatoire : © OpenStreetMap.
const _nightTiles = String.fromEnvironment(
  'NIGHT_TILE_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);

// Inversion + rotation de teinte 180° + teinte bleu nuit (composées).
const List<double> _nightTint = [
  0.4133, -1.0296, -0.1037, 0, 187.6, //
  -0.3323, -0.3354, -0.1123, 0, 210.9, //
  -0.4260, -1.4300, 0.8560, 0, 289.0, //
  0, 0, 0, 1, 0,
];

Widget nightTileLayer() => TileLayer(
  urlTemplate: _nightTiles,
  userAgentPackageName: Env.packageName,
  maxNativeZoom: 19,
  maxZoom: 19,
  tileBuilder: (context, tile, _) => ColorFiltered(colorFilter: const ColorFilter.matrix(_nightTint), child: tile),
);

Widget nightAttribution() => const Align(
  alignment: Alignment.bottomLeft,
  child: Padding(
    padding: EdgeInsets.fromLTRB(10, 0, 0, 4),
    child: Text("© les contributeurs d'OpenStreetMap", style: TextStyle(color: Color(0x99A9C1FF), fontSize: 9.5)),
  ),
);

/// Tracé lumineux : halo large et doux + trait fin et vif.
List<Polyline> glowingLine(List<LatLng> path, Color color, {bool dim = false}) => [
  Polyline(
    points: path,
    strokeWidth: 18,
    color: color.withValues(alpha: dim ? 0.06 : 0.22),
  ),
  Polyline(
    points: path,
    strokeWidth: 5,
    color: color.withValues(alpha: dim ? 0.3 : 1),
  ),
];

/// Car réel en 3D, orienté selon son cap, avec bulle d'attente au-dessus.
class TopViewBusMarker extends StatelessWidget {
  const TopViewBusMarker({
    super.key,
    required this.color,
    required this.freshness,
    this.heading,
    this.bubble,
    this.selected = false,
    this.paused = false,
  });

  final Color color;
  final Freshness freshness;
  final double? heading;

  /// Texte de la bulle (ex. « 3 min ») ; null = pas de bulle.
  final String? bubble;
  final bool selected;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final live = freshness == Freshness.live && !paused;
    final body = live ? color : const Color(0xFF5B6B8C);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (bubble != null)
          AnimatedScale(
            scale: selected ? 1.12 : 1,
            duration: const Duration(milliseconds: 220),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: live ? StudentColors.accent : const Color(0xFF2A3657),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: (live ? StudentColors.accent : Colors.black).withValues(alpha: 0.45),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Text(
                bubble!,
                style: TextStyle(
                  color: live ? StudentColors.night : Colors.white70,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),
        const SizedBox(height: 3),
        SizedBox(
          width: 66,
          height: 50,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Halo au sol, couleur de la ligne.
              Container(
                width: selected ? 58 : 46,
                height: selected ? 40 : 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: RadialGradient(colors: [body.withValues(alpha: 0.6), body.withValues(alpha: 0)]),
                ),
              ),
              // Le vrai car, en 3D, orienté selon son cap.
              BusStill(heading: heading ?? 0, dim: !live, size: const Size(66, 50)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ma position : point blanc qui pulse dans un halo bleu.
class PulsingMe extends StatefulWidget {
  const PulsingMe({super.key});

  @override
  State<PulsingMe> createState() => _PulsingMeState();
}

class _PulsingMeState extends State<PulsingMe> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 14 + 30 * _c.value,
          height: 14 + 30 * _c.value,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF6EA8FF).withValues(alpha: 0.45 * (1 - _c.value)),
          ),
        ),
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF6EA8FF),
            border: Border.all(color: Colors.white, width: 3),
          ),
        ),
      ],
    ),
  );
}

/// Pastille de verre pour les petits libellés posés sur la carte.
class GlassChip extends StatelessWidget {
  const GlassChip({super.key, required this.child, this.onTap, this.selectedColor});
  final Widget child;
  final VoidCallback? onTap;
  final Color? selectedColor;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: selectedColor != null
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: selectedColor,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [BoxShadow(color: selectedColor!.withValues(alpha: 0.5), blurRadius: 14)],
            ),
            child: child,
          )
        : LiquidGlass(
            radius: 999,
            shadow: false,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: child,
          ),
  );
}
