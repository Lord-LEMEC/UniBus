import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../core/config/env.dart';
import '../../core/utils/formatters.dart';
import '../../models/transit.dart';
import '../../widgets/liquid_glass.dart';
import 'student_style.dart';

/// « Autour de moi » : lieux réels (OpenStreetMap) autour de l'étudiant,
/// recherche de lieux et itinéraire à pied jusqu'à un lieu ou un arrêt.
///
/// Inspiré des cartes interactives primées (Awwwards, collection « Maps,
/// Geolocation ») : filtres par catégorie, épingles à icône, fiche du lieu,
/// vol de caméra ; et des applis de transport en direct (Transit, Moovit) :
/// arrêt le plus proche, distance et temps à pied.
///
/// Services gratuits sans clé : Nominatim (recherche, 1 requête/s maximum)
/// et le calculateur d'itinéraires piétons d'OpenStreetMap Allemagne.
/// À remplacer par un fournisseur avec clé avant une mise en service publique.

// ------------------------------------------------------------------ modèles

enum PlaceCategory {
  pharmacy('Pharmacies', Icons.local_pharmacy_rounded, Color(0xFF3DDC97), ['pharmacy']),
  health('Santé', Icons.local_hospital_rounded, Color(0xFFFF6B81), ['hospital', 'clinic']),
  food('Manger', Icons.restaurant_rounded, Color(0xFFFFB547), ['restaurant', 'fast food']),
  shop('Courses', Icons.shopping_basket_rounded, Color(0xFF8FB4FF), ['supermarket']),
  bank('Banques', Icons.account_balance_rounded, Color(0xFFB892FF), ['bank']),
  school('Écoles', Icons.school_rounded, Color(0xFF5AD1FF), ['school', 'university']),
  fuel('Carburant', Icons.local_gas_station_rounded, Color(0xFFFF8A5B), ['fuel']);

  const PlaceCategory(this.label, this.icon, this.color, this.queries);
  final String label;
  final IconData icon;
  final Color color;
  final List<String> queries;

  /// Catégorie d'un résultat de recherche d'après son type OpenStreetMap.
  static PlaceCategory? fromOsm(String category, String type) => switch ((category, type)) {
    (_, 'pharmacy') => pharmacy,
    (_, 'hospital' || 'clinic' || 'doctors') => health,
    (_, 'restaurant' || 'fast_food' || 'cafe') => food,
    (_, 'supermarket' || 'convenience' || 'marketplace') => shop,
    (_, 'bank' || 'atm') => bank,
    (_, 'school' || 'university' || 'college') => school,
    (_, 'fuel') => fuel,
    _ => null,
  };
}

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.address,
    required this.position,
    this.category,
    this.stop,
  });

  final String id;
  final String name;
  final String address;
  final LatLng position;
  final PlaceCategory? category;

  /// Renseigné quand le « lieu » est un arrêt UniBus.
  final Stop? stop;

  IconData get icon => stop != null ? Icons.directions_bus_filled_rounded : category?.icon ?? Icons.place_rounded;
  Color get color => stop != null ? StudentColors.cobalt : category?.color ?? StudentColors.sky;
  String get kind => stop != null ? 'Arrêt UniBus' : category?.label ?? 'Lieu';

  factory Place.fromStop(Stop s) =>
      Place(id: 'stop-${s.id}', name: s.name, address: s.description ?? 'Arrêt UniBus', position: s.position, stop: s);

  factory Place.fromNominatim(Map<String, dynamic> j) {
    final display = (j['display_name'] as String? ?? '').split(', ');
    final rawName = (j['name'] as String?)?.trim() ?? '';
    final cat = PlaceCategory.fromOsm(j['category'] as String? ?? '', j['type'] as String? ?? '');
    final name = rawName.isNotEmpty ? rawName : (cat?.label ?? display.first);
    // Adresse courte : rue, quartier, commune (sans le pays).
    final address = display.skip(rawName.isNotEmpty ? 1 : 0).take(3).join(', ');
    return Place(
      id: '${j['osm_type']}-${j['osm_id']}',
      name: name,
      address: address,
      position: LatLng(double.parse(j['lat'] as String), double.parse(j['lon'] as String)),
      category: cat,
    );
  }
}

class WalkRoute {
  const WalkRoute({required this.path, required this.meters, required this.duration, this.estimated = false});
  final List<LatLng> path;
  final double meters;
  final Duration duration;

  /// Vrai si le calcul en ligne a échoué : trait direct et durée estimée.
  final bool estimated;
}

const _distance = Distance();
double metersBetween(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

/// Durée à pied estimée (4,5 km/h, détours de rue compris).
Duration walkEstimate(double straightMeters) => Duration(seconds: (straightMeters * 1.3 / 1.25).round());

String walkLabel(Duration d) => d.inMinutes < 1 ? '1 min à pied' : '${d.inMinutes} min à pied';

// ------------------------------------------------------------------ service

class PlacesService {
  PlacesService()
    : _dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
          // Dans un navigateur, l'en-tête User-Agent est imposé par celui-ci.
          headers: kIsWeb ? null : {'User-Agent': 'UniBus/1.0 (${Env.packageName})'},
        ),
      );

  final Dio _dio;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  final _cache = <String, List<Place>>{};

  /// Règle d'usage de Nominatim : une requête par seconde au plus.
  Future<void> _throttle() async {
    final wait = const Duration(milliseconds: 1100) - DateTime.now().difference(_last);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    _last = DateTime.now();
  }

  Future<List<Place>> _query(Map<String, Object> params) async {
    await _throttle();
    final res = await _dio.get<List<dynamic>>(
      'https://nominatim.openstreetmap.org/search',
      queryParameters: {'format': 'jsonv2', 'accept-language': 'fr', 'countrycodes': 'ci', ...params},
    );
    return [for (final j in res.data ?? const []) Place.fromNominatim(j as Map<String, dynamic>)];
  }

  static String _viewbox(LatLng c, double meters) {
    final dLat = meters / 111320;
    final dLon = meters / (111320 * math.cos(c.latitude * math.pi / 180));
    return '${c.longitude - dLon},${c.latitude + dLat},${c.longitude + dLon},${c.latitude - dLat}';
  }

  /// Lieux d'une catégorie dans un rayon autour de [center], du plus proche au plus loin.
  Future<List<Place>> nearby(PlaceCategory c, LatLng center, {double radius = 1600}) async {
    final key = '${c.name}@${center.latitude.toStringAsFixed(3)},${center.longitude.toStringAsFixed(3)}';
    final cached = _cache[key];
    if (cached != null) return cached;
    final seen = <String>{};
    final out = <Place>[];
    for (final q in c.queries) {
      final found = await _query({'q': q, 'limit': 40, 'bounded': 1, 'viewbox': _viewbox(center, radius)});
      for (final p in found) {
        if (seen.add(p.id)) {
          out.add(Place(id: p.id, name: p.name, address: p.address, position: p.position, category: c));
        }
      }
    }
    out.sort((a, b) => metersBetween(center, a.position).compareTo(metersBetween(center, b.position)));
    return _cache[key] = out;
  }

  /// Recherche libre (quartier, rue, lieu), favorisant les résultats proches.
  Future<List<Place>> search(String text, {LatLng? near}) =>
      _query({'q': text, 'limit': 12, if (near != null) 'viewbox': _viewbox(near, 25000)});

  /// Itinéraire piéton réel ; à défaut, trait direct et durée estimée.
  Future<WalkRoute> walk(LatLng from, LatLng to) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://routing.openstreetmap.de/routed-foot/route/v1/driving/'
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
        queryParameters: {'overview': 'full', 'geometries': 'geojson'},
      );
      final route = (res.data?['routes'] as List).first as Map<String, dynamic>;
      final coords = (route['geometry'] as Map<String, dynamic>)['coordinates'] as List;
      return WalkRoute(
        path: [for (final c in coords) LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())],
        meters: (route['distance'] as num).toDouble(),
        duration: Duration(seconds: (route['duration'] as num).round()),
      );
    } catch (_) {
      final m = metersBetween(from, to);
      return WalkRoute(path: [from, to], meters: m * 1.3, duration: walkEstimate(m), estimated: true);
    }
  }
}

final placesServiceProvider = Provider<PlacesService>((_) => PlacesService());

// ------------------------------------------------------------------ carte

/// Épingle de lieu : pastille à icône, nom affiché quand on est assez près.
class PlacePin extends StatelessWidget {
  const PlacePin({super.key, required this.place, required this.selected, required this.showLabel});
  final Place place;
  final bool selected;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final c = place.color;
    final size = selected ? 40.0 : 30.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? c : StudentColors.night,
            border: Border.all(color: selected ? Colors.white : c, width: 2.2),
            boxShadow: [
              BoxShadow(
                color: c.withValues(alpha: selected ? 0.8 : 0.45),
                blurRadius: selected ? 18 : 8,
              ),
            ],
          ),
          child: Icon(place.icon, size: size * 0.52, color: selected ? StudentColors.ink : c),
        ),
        if (showLabel || selected) ...[
          const SizedBox(height: 3),
          Container(
            constraints: const BoxConstraints(maxWidth: 120),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: StudentColors.night.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              place.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// « Vous êtes ici » : point bleu, halo qui respire et cône de direction.
class MeMarker extends StatefulWidget {
  const MeMarker({super.key, this.heading});

  /// Cap en degrés (0 = nord) ; null = pas de cône (immobile, navigateur).
  final double? heading;

  @override
  State<MeMarker> createState() => _MeMarkerState();
}

class _MeMarkerState extends State<MeMarker> with SingleTickerProviderStateMixin {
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
    builder: (_, _) => CustomPaint(painter: _MePainter(_c.value, widget.heading)),
  );
}

class _MePainter extends CustomPainter {
  _MePainter(this.t, this.heading);
  final double t;
  final double? heading;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const blue = Color(0xFF4C8DFF);
    if (heading != null) {
      final a = (heading! - 90) * math.pi / 180;
      const spread = 0.55;
      final r = size.width * 0.5;
      final cone = Path()
        ..moveTo(c.dx, c.dy)
        ..arcTo(Rect.fromCircle(center: c, radius: r), a - spread, 2 * spread, false)
        ..close();
      canvas.drawPath(
        cone,
        Paint()
          ..shader = RadialGradient(colors: [blue.withValues(alpha: 0.55), blue.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    canvas.drawCircle(c, 8 + 16 * t, Paint()..color = blue.withValues(alpha: 0.35 * (1 - t)));
    canvas.drawCircle(c, 10, Paint()..color = Colors.white);
    canvas.drawCircle(c, 7, Paint()..color = blue);
  }

  @override
  bool shouldRepaint(covariant _MePainter old) => old.t != t || old.heading != heading;
}

// ------------------------------------------------------------------ panneau

/// Haut du panneau : arrêt le plus proche et filtres « Autour de moi ».
class AroundMeSection extends StatelessWidget {
  const AroundMeSection({
    super.key,
    required this.me,
    required this.nearestStop,
    required this.category,
    required this.loading,
    required this.onStop,
    required this.onCategory,
    required this.onLocate,
  });

  final LatLng? me;
  final Stop? nearestStop;
  final PlaceCategory? category;
  final bool loading;
  final ValueChanged<Stop> onStop;
  final ValueChanged<PlaceCategory?> onCategory;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) {
    final stop = nearestStop;
    final m = me == null || stop == null ? null : metersBetween(me!, stop.position);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Autour de moi', style: displayStyle(17)),
        const SizedBox(height: 10),
        Material(
          color: StudentColors.cobalt.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: stop != null && me != null ? () => onStop(stop) : onLocate,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: StudentColors.cobalt, borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.directions_walk_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: me == null
                        ? const Text(
                            'Activez votre position pour voir l\'arrêt le plus proche et les lieux autour de vous.',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Arrêt le plus proche',
                                style: TextStyle(
                                  color: StudentColors.muted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                stop?.name ?? '—',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                            ],
                          ),
                  ),
                  if (m != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(walkLabel(walkEstimate(m)).replaceAll(' à pied', ''), style: displayStyle(16)),
                        Text(formatDistance(m), style: const TextStyle(color: StudentColors.muted, fontSize: 11.5)),
                      ],
                    )
                  else
                    const Icon(Icons.my_location_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final c in PlaceCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _CategoryChip(
                    category: c,
                    selected: category == c,
                    loading: loading && category == c,
                    onTap: () => onCategory(category == c ? null : c),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.selected, required this.loading, required this.onTap});
  final PlaceCategory category;
  final bool selected;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: category.label,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? category.color : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? category.color : StudentColors.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: StudentColors.ink),
              )
            else
              Icon(category.icon, size: 16, color: selected ? StudentColors.ink : category.color),
            const SizedBox(width: 6),
            Text(
              category.label,
              style: TextStyle(
                color: selected ? StudentColors.ink : Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Liste des lieux d'une catégorie, du plus proche au plus loin.
class PlacesList extends StatelessWidget {
  const PlacesList({
    super.key,
    required this.category,
    required this.places,
    required this.origin,
    required this.loading,
    required this.error,
    required this.onSelect,
    required this.onClose,
  });

  final PlaceCategory category;
  final List<Place> places;
  final LatLng origin;
  final bool loading;
  final String? error;
  final ValueChanged<Place> onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Icon(category.icon, color: category.color),
          const SizedBox(width: 8),
          Expanded(child: Text(category.label, style: displayStyle(17))),
          if (!loading) Text('${places.length}', style: displayStyle(17, color: category.color)),
          IconButton(
            tooltip: 'Fermer',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ],
      ),
      if (loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(child: CircularProgressIndicator(color: Colors.white)),
        )
      else if (error != null)
        Text(
          error!,
          style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w600),
        )
      else if (places.isEmpty)
        const Text(
          'Aucun lieu de ce type à moins de 1,5 km.',
          style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
        )
      else
        for (final p in places.take(25)) PlaceRow(place: p, origin: origin, onTap: () => onSelect(p)),
    ],
  );
}

class PlaceRow extends StatelessWidget {
  const PlaceRow({super.key, required this.place, required this.origin, required this.onTap});
  final Place place;
  final LatLng? origin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = origin == null ? null : metersBetween(origin!, place.position);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: place.color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(place.icon, color: place.color, size: 20),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      Text(
                        place.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: StudentColors.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (m != null) ...[
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatDistance(m),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      // Au-delà de 2,5 km, le temps à pied n'aide pas : on prend le car.
                      if (m <= 2500)
                        Text(
                          walkLabel(walkEstimate(m)).replaceAll(' à pied', ''),
                          style: const TextStyle(color: StudentColors.muted, fontSize: 11),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fiche d'un lieu : distance, temps à pied, arrêt UniBus le plus proche.
class PlaceDetail extends StatelessWidget {
  const PlaceDetail({
    super.key,
    required this.place,
    required this.me,
    required this.walk,
    required this.walking,
    required this.nearestStop,
    required this.onBack,
    required this.onWalk,
    required this.onStop,
  });

  final Place place;
  final LatLng? me;
  final WalkRoute? walk;
  final bool walking;

  /// Arrêt UniBus le plus proche du lieu (sauf si le lieu est déjà un arrêt).
  final Stop? nearestStop;
  final VoidCallback onBack;
  final VoidCallback onWalk;
  final ValueChanged<Stop> onStop;

  @override
  Widget build(BuildContext context) {
    final straight = me == null ? null : metersBetween(me!, place.position);
    final meters = walk?.meters ?? (straight == null ? null : straight * 1.3);
    final duration = walk?.duration ?? (straight == null ? null : walkEstimate(straight));
    final stop = nearestStop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retour',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: place.color, borderRadius: BorderRadius.circular(13)),
              child: Icon(place.icon, color: StudentColors.ink, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: displayStyle(17)),
                  Text(
                    place.kind,
                    style: TextStyle(color: place.color, fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (place.address.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(place.address, style: const TextStyle(color: StudentColors.muted, fontSize: 12.5)),
        ],
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(duration == null ? '--' : '${math.max(1, duration.inMinutes)}', style: displayStyle(44)),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                me == null ? 'position inconnue' : 'min à pied · ${formatDistance(meters!)}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        if (walk?.estimated ?? false)
          const Text(
            'Estimation à vol d\'oiseau (itinéraire indisponible).',
            style: TextStyle(color: Color(0xFFFFB86B), fontSize: 11.5),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: me == null || walking ? null : onWalk,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: StudentColors.ink,
            minimumSize: const Size.fromHeight(50),
          ),
          icon: walking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: StudentColors.ink),
                )
              : const Icon(Icons.directions_walk_rounded),
          label: Text(walk == null ? 'Itinéraire à pied' : 'Itinéraire affiché'),
        ),
        if (stop != null) ...[
          const SizedBox(height: 10),
          Material(
            color: StudentColors.cobalt.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onStop(stop),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.directions_bus_filled_rounded, color: StudentColors.sky),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Arrêt UniBus le plus proche : ${stop.name}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatDistance(metersBetween(stop.position, place.position)),
                      style: const TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ recherche

/// Recherche plein écran (quartier, rue, lieu), résultats en direct.
Future<Place?> showPlaceSearch(BuildContext context, WidgetRef ref, {LatLng? near}) => showModalBottomSheet<Place>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => Theme(
    data: studentTheme(),
    child: _SearchSheet(service: ref.read(placesServiceProvider), near: near),
  ),
);

class _SearchSheet extends StatefulWidget {
  const _SearchSheet({required this.service, this.near});
  final PlacesService service;
  final LatLng? near;

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  Timer? _debounce;
  List<Place> _results = const [];
  bool _loading = false;
  String? _error;
  int _seq = 0;

  void _onChanged(String text) {
    _debounce?.cancel();
    if (text.trim().length < 3) {
      setState(() {
        _results = const [];
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 650), () => _run(text.trim()));
  }

  Future<void> _run(String text) async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.service.search(text, near: widget.near);
      if (!mounted || seq != _seq) return;
      setState(() => _results = r);
    } catch (_) {
      if (mounted && seq == _seq) setState(() => _error = 'Recherche indisponible. Vérifiez la connexion.');
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: h * 0.86,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: LiquidGlass(
          radius: 30,
          tintOpacity: 0.85,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Text('Où allez-vous ?', style: displayStyle(22)),
              const SizedBox(height: 12),
              TextField(
                autofocus: true,
                onChanged: _onChanged,
                onSubmitted: (t) => t.trim().length >= 2 ? _run(t.trim()) : null,
                textInputAction: TextInputAction.search,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: 'Quartier, rue, pharmacie, université…',
                  hintStyle: const TextStyle(color: StudentColors.muted),
                  prefixIcon: const Icon(Icons.search_rounded, color: Colors.white),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.08),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 12),
              if (_loading) const LinearProgressIndicator(color: Colors.white, backgroundColor: Colors.transparent),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: const TextStyle(color: Color(0xFFFF8A8A))),
                ),
              Expanded(
                child: ListView(
                  children: [
                    for (final p in _results)
                      PlaceRow(place: p, origin: widget.near, onTap: () => Navigator.pop(context, p)),
                    if (!_loading && _results.isEmpty && _error == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Tapez au moins 3 lettres. Données © OpenStreetMap.',
                          style: TextStyle(color: StudentColors.muted, fontSize: 12.5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
