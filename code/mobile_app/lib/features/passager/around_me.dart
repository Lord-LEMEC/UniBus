import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../core/config/env.dart';
import '../../core/utils/formatters.dart';
import '../../models/transit.dart';
import '../../providers/core_providers.dart';
import 'student_style.dart';

/// « Autour de moi » (maquette Claude Design, lot 06) : lieux réels
/// d'OpenStreetMap autour de l'étudiant, temps à pied réels, itinéraire
/// piéton et recherche « Où allez-vous ? ».
///
/// Services gratuits sans clé :
/// - Nominatim (lieux et recherche, 1 requête par seconde au plus) ;
/// - le calculateur piéton d'OpenStreetMap Allemagne (OSRM) : itinéraire, et
///   table des temps à pied vers tous les lieux d'une liste en une requête.
/// À remplacer par un fournisseur avec clé avant une mise en service publique.
///
/// La position ne sert qu'à calculer les distances : seules des coordonnées
/// arrondies partent vers ces services, jamais l'identité de l'étudiant.

// ------------------------------------------------------------------ modèles

enum PlaceCategory {
  pharmacy('Pharmacies', 'Pharmacie', Icons.local_pharmacy_rounded, PlaceColors.pharmacy, ['pharmacy']),
  health('Santé', 'Clinique', Icons.local_hospital_rounded, PlaceColors.health, ['hospital', 'clinic']),
  food('Manger', 'Restaurant', Icons.restaurant_rounded, PlaceColors.food, ['restaurant', 'fast food']),
  shop('Courses', 'Supermarché', Icons.shopping_basket_rounded, PlaceColors.shop, ['supermarket']),
  bank('Banques', 'Banque', Icons.account_balance_rounded, PlaceColors.bank, ['bank']),
  school('Écoles', 'École', Icons.school_rounded, PlaceColors.school, ['school', 'university']),
  fuel('Carburant', 'Station-service', Icons.local_gas_station_rounded, PlaceColors.fuel, ['fuel']);

  const PlaceCategory(this.label, this.one, this.icon, this.color, this.queries);

  /// Nom de la catégorie (pluriel) et d'un lieu de la catégorie (singulier).
  final String label;
  final String one;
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

/// Nature d'un lieu qui n'appartient à aucune catégorie.
enum PlaceKind { poi, quarter, street, stop }

/// Temps et distance à pied jusqu'à un lieu.
class WalkInfo {
  const WalkInfo({required this.meters, required this.duration, required this.estimated});

  /// Mètres réels le long des rues, ou à vol d'oiseau si [estimated].
  final double meters;
  final Duration duration;

  /// Vrai quand le calcul par les rues a échoué : estimation à vol d'oiseau.
  final bool estimated;

  int get minutes => math.max(1, (duration.inSeconds / 60).round());

  factory WalkInfo.estimate(double straightMeters) =>
      WalkInfo(meters: straightMeters, duration: walkEstimate(straightMeters), estimated: true);
}

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.position,
    this.street,
    this.quarter,
    this.category,
    this.kind = PlaceKind.poi,
    this.stop,
    this.walk,
  });

  final String id;
  final String name;
  final LatLng position;
  final String? street;
  final String? quarter;
  final PlaceCategory? category;
  final PlaceKind kind;

  /// Renseigné quand le « lieu » est un arrêt UniBus.
  final Stop? stop;

  /// Temps à pied depuis la position de l'étudiant au moment du calcul.
  final WalkInfo? walk;

  IconData get icon =>
      category?.icon ??
      switch (kind) {
        PlaceKind.stop => Icons.directions_bus_filled_rounded,
        PlaceKind.quarter => Icons.location_city_rounded,
        PlaceKind.street => Icons.signpost_rounded,
        PlaceKind.poi => Icons.place_rounded,
      };

  Color get color => category?.color ?? Colors.white;

  /// « Pharmacie », « Quartier », « Rue », « Arrêt UniBus »…
  String get kindLabel =>
      category?.one ??
      switch (kind) {
        PlaceKind.stop => 'Arrêt UniBus',
        PlaceKind.quarter => 'Quartier',
        PlaceKind.street => 'Rue',
        PlaceKind.poi => 'Lieu',
      };

  /// « Boulevard de l'Université · Cocody ».
  String get address => [?street, ?quarter].join(' · ');

  Place withWalk(WalkInfo? w) => Place(
    id: id,
    name: name,
    position: position,
    street: street,
    quarter: quarter,
    category: category,
    kind: kind,
    stop: stop,
    walk: w,
  );

  factory Place.fromStop(Stop s) => Place(
    id: 'stop-${s.id}',
    name: s.name,
    position: s.position,
    street: s.description,
    kind: PlaceKind.stop,
    stop: s,
  );

  factory Place.fromNominatim(Map<String, dynamic> j, {PlaceCategory? category}) {
    final a = (j['address'] as Map?)?.cast<String, dynamic>() ?? const {};
    final cat = category ?? PlaceCategory.fromOsm(j['category'] as String? ?? '', j['type'] as String? ?? '');
    final osmClass = j['category'] as String? ?? '';
    final osmType = j['type'] as String? ?? '';
    final kind = osmClass == 'highway'
        ? PlaceKind.street
        : osmClass == 'place' || osmType == 'administrative' || osmType == 'suburb'
        ? PlaceKind.quarter
        : PlaceKind.poi;
    final display = (j['display_name'] as String? ?? '').split(', ');
    final rawName = (j['name'] as String?)?.trim() ?? '';
    final name = rawName.isNotEmpty ? rawName : (cat?.one ?? display.first);
    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = (a[k] as String?)?.trim();
        if (v != null && v.isNotEmpty && v != name) return v;
      }
      return null;
    }

    return Place(
      id: '${j['osm_type']}-${j['osm_id']}',
      name: name,
      position: LatLng(double.parse(j['lat'] as String), double.parse(j['lon'] as String)),
      street: kind == PlaceKind.poi ? pick(['road', 'pedestrian', 'footway']) : null,
      quarter: pick(['neighbourhood', 'quarter', 'suburb', 'city_district', 'city', 'town']),
      category: cat,
      kind: kind,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'lat': position.latitude,
    'lng': position.longitude,
    'street': street,
    'quarter': quarter,
    'category': category?.name,
    'kind': kind.name,
  };

  static Place? fromJson(Map<String, dynamic> j) {
    try {
      return Place(
        id: j['id'] as String,
        name: j['name'] as String,
        position: LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
        street: j['street'] as String?,
        quarter: j['quarter'] as String?,
        category: PlaceCategory.values.where((c) => c.name == j['category']).firstOrNull,
        kind: PlaceKind.values.where((k) => k.name == j['kind']).firstOrNull ?? PlaceKind.poi,
      );
    } catch (_) {
      return null;
    }
  }
}

class WalkRoute {
  const WalkRoute({required this.path, required this.meters, required this.duration, this.estimated = false});
  final List<LatLng> path;
  final double meters;
  final Duration duration;

  /// Vrai si le calcul en ligne a échoué : trait direct et durée estimée.
  final bool estimated;

  WalkInfo get info => WalkInfo(meters: meters, duration: duration, estimated: estimated);
}

const _distance = Distance();
double metersBetween(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

/// Durée à pied estimée (4,5 km/h, détours de rue compris).
Duration walkEstimate(double straightMeters) => Duration(seconds: (straightMeters * 1.3 / 1.25).round());

/// Au-delà, le temps à pied n'aide plus : on prend le car (maquette lot 06).
const kWalkableMeters = 2500.0;

/// Rayon de recherche des lieux autour de l'étudiant.
const kAroundRadius = 1600.0;

/// « 8 min » ou « ≈ 8 min » quand c'est une estimation.
String walkMinutes(WalkInfo w) => '${w.estimated ? '≈ ' : ''}${w.minutes} min';

/// « à pied · 570 m » ou « 450 m à vol d'oiseau ».
String walkDetail(WalkInfo w) =>
    w.estimated ? '${formatDistance(w.meters)} à vol d’oiseau' : 'à pied · ${formatDistance(w.meters)}';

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

  static const _osrm = 'https://routing.openstreetmap.de/routed-foot';

  /// Règle d'usage de Nominatim : une requête par seconde au plus, en file.
  Future<void> _gate = Future.value();
  Future<void> _throttle() {
    final next = _gate.then((_) async {
      final wait = const Duration(milliseconds: 1100) - DateTime.now().difference(_last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      _last = DateTime.now();
    });
    _gate = next.catchError((_) {});
    return next;
  }

  Future<List<Map<String, dynamic>>> _query(Map<String, Object> params) async {
    await _throttle();
    final res = await _dio.get<List<dynamic>>(
      'https://nominatim.openstreetmap.org/search',
      queryParameters: {
        'format': 'jsonv2',
        'addressdetails': 1,
        'accept-language': 'fr',
        'countrycodes': 'ci',
        ...params,
      },
    );
    return [for (final j in res.data ?? const []) j as Map<String, dynamic>];
  }

  static String _viewbox(LatLng c, double meters) {
    final dLat = meters / 111320;
    final dLon = meters / (111320 * math.cos(c.latitude * math.pi / 180));
    return '${c.longitude - dLon},${c.latitude + dLat},${c.longitude + dLon},${c.latitude - dLat}';
  }

  static String _key(LatLng c) => '${c.latitude.toStringAsFixed(3)},${c.longitude.toStringAsFixed(3)}';

  /// Lieux d'une catégorie déjà chargés autour de [center], sans réseau.
  List<Place>? cached(PlaceCategory c, LatLng center) => _cache['${c.name}@${_key(center)}'];

  /// Lieux d'une catégorie autour de [center], du plus proche à pied au
  /// plus loin (temps réels par les rues, estimation si le calcul échoue).
  Future<List<Place>> nearby(PlaceCategory c, LatLng center) async {
    final key = '${c.name}@${_key(center)}';
    final hit = _cache[key];
    if (hit != null) return hit;
    final seen = <String>{};
    final found = <Place>[];
    for (final q in c.queries) {
      final rows = await _query({'q': q, 'limit': 40, 'bounded': 1, 'viewbox': _viewbox(center, kAroundRadius)});
      for (final j in rows) {
        final p = Place.fromNominatim(j, category: c);
        if (seen.add(p.id)) found.add(p);
      }
    }
    found.sort((a, b) => metersBetween(center, a.position).compareTo(metersBetween(center, b.position)));
    final list = await withWalks(center, found.take(25).toList());
    return _cache[key] = list;
  }

  /// Ajoute à chaque lieu son temps à pied réel (une seule requête pour
  /// toute la liste), puis trie du plus proche à pied au plus loin.
  Future<List<Place>> withWalks(LatLng from, List<Place> places) async {
    if (places.isEmpty) return places;
    List<WalkInfo?> walks;
    try {
      final coords = [from, ...places.map((p) => p.position)].map((p) => '${p.longitude},${p.latitude}').join(';');
      final res = await _dio.get<Map<String, dynamic>>(
        '$_osrm/table/v1/driving/$coords',
        queryParameters: {'sources': '0', 'annotations': 'duration,distance'},
      );
      final durations = ((res.data?['durations'] as List).first as List).skip(1).toList();
      final distances = ((res.data?['distances'] as List).first as List).skip(1).toList();
      walks = [
        for (var i = 0; i < places.length; i++)
          durations[i] == null || distances[i] == null
              ? null
              : WalkInfo(
                  meters: (distances[i] as num).toDouble(),
                  duration: Duration(seconds: (durations[i] as num).round()),
                  estimated: false,
                ),
      ];
    } catch (_) {
      walks = List.filled(places.length, null);
    }
    final out = [
      for (var i = 0; i < places.length; i++)
        places[i].withWalk(walks[i] ?? WalkInfo.estimate(metersBetween(from, places[i].position))),
    ];
    double sortKey(Place p) => p.walk!.estimated ? p.walk!.meters * 1.3 : p.walk!.meters;
    out.sort((a, b) => sortKey(a).compareTo(sortKey(b)));
    return out;
  }

  /// Recherche libre (quartier, rue, lieu), favorisant les résultats proches.
  Future<List<Place>> search(String text, {LatLng? near}) async {
    final rows = await _query({'q': text, 'limit': 12, if (near != null) 'viewbox': _viewbox(near, 25000)});
    final seen = <String>{};
    return [
      for (final j in rows)
        if (seen.add('${j['osm_type']}-${j['osm_id']}')) Place.fromNominatim(j),
    ];
  }

  /// Itinéraire piéton réel ; à défaut, trait direct et durée estimée.
  Future<WalkRoute> walk(LatLng from, LatLng to) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '$_osrm/route/v1/driving/'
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
      return straightRoute(from, to);
    }
  }

  /// Trait direct et durée estimée, signalés comme estimation.
  static WalkRoute straightRoute(LatLng from, LatLng to) {
    final m = metersBetween(from, to);
    return WalkRoute(path: [from, to], meters: m, duration: walkEstimate(m), estimated: true);
  }
}

final placesServiceProvider = Provider<PlacesService>((_) => PlacesService());

/// Trois derniers lieux choisis dans la recherche, gardés sur le téléphone.
class RecentPlaces extends Notifier<List<Place>> {
  static const _key = 'unibus.recent_places';

  @override
  List<Place> build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const [];
    try {
      return [for (final j in jsonDecode(raw) as List) ?Place.fromJson((j as Map).cast<String, dynamic>())];
    } catch (_) {
      return const [];
    }
  }

  void add(Place p) {
    if (p.kind == PlaceKind.stop) return;
    state = [p.withWalk(null), ...state.where((x) => x.id != p.id)].take(3).toList();
    ref.read(sharedPreferencesProvider).setString(_key, jsonEncode([for (final x in state) x.toJson()]));
  }
}

final recentPlacesProvider = NotifierProvider<RecentPlaces, List<Place>>(RecentPlaces.new);

// ------------------------------------------------------------------ carte

/// Épingle de lieu (maquette lot 06) : tuile à la couleur de la catégorie,
/// pointe et point d'ancrage, nom à droite quand on zoome ou à la sélection.
///
/// À poser dans un [Marker] de [PlacePin.box] de côté : le point d'ancrage
/// tombe au centre du marqueur.
class PlacePin extends StatelessWidget {
  const PlacePin({super.key, required this.place, required this.selected, required this.showLabel, this.onTap});
  final Place place;
  final bool selected;
  final bool showLabel;
  final VoidCallback? onTap;

  static const box = Size(420, 120);

  @override
  Widget build(BuildContext context) {
    final cat = place.category;
    final c = cat?.color ?? Colors.white;
    final s = cat == null ? 36.0 : (selected ? 40.0 : 28.0);
    final cx = box.width / 2;
    final cy = box.height / 2;
    final tileTop = cy - s - 8;
    final label = selected || showLabel ? place.name : null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (selected && cat != null)
          Positioned(
            left: cx - s / 2 - 3,
            top: tileTop - 3,
            child: _Ping(color: c, size: s + 6),
          ),
        // Point d'ancrage et pointe.
        if (cat != null)
          Positioned(
            left: cx - 3,
            top: cy - 3,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(color: StudentColors.night.withValues(alpha: 0.8), width: 2),
              ),
            ),
          ),
        Positioned(
          left: cx - 4.5,
          top: cy - 13,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(width: 9, height: 9, color: c),
          ),
        ),
        Positioned(
          left: cx - s / 2,
          top: tileTop,
          child: Semantics(
            button: onTap != null,
            label: '${place.kindLabel} ${place.name}',
            child: GestureDetector(
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                width: s,
                height: s,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(cat == null ? 12 : s * 0.34),
                  boxShadow: [
                    if (cat != null)
                      BoxShadow(
                        color: selected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                        spreadRadius: selected ? 3 : 1.5,
                      ),
                    const BoxShadow(color: StudentColors.shadowStrong, blurRadius: 14, offset: Offset(0, 6)),
                  ],
                ),
                child: Icon(place.icon, size: s * (cat == null ? 0.58 : 0.6), color: StudentColors.ink),
              ),
            ),
          ),
        ),
        if (label != null && cat != null)
          Positioned(
            left: cx + s / 2 + 6,
            top: tileTop + (s - 24) / 2,
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                height: 24,
                constraints: BoxConstraints(maxWidth: box.width - cx - s / 2 - 8),
                padding: const EdgeInsets.symmetric(horizontal: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : StudentColors.night.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(999),
                  border: selected ? null : Border.all(color: Colors.white.withValues(alpha: 0.16)),
                ),
                child: Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? StudentColors.ink : Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Onde qui part de l'épingle sélectionnée.
class _Ping extends StatefulWidget {
  const _Ping({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  State<_Ping> createState() => _PingState();
}

class _PingState extends State<_Ping> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final t = Curves.easeOut.transform(_c.value);
        return Transform.scale(
          scale: 0.8 + 0.8 * t,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.size * 0.34),
              border: Border.all(color: widget.color.withValues(alpha: 0.7 * (1 - t)), width: 2),
            ),
          ),
        );
      },
    ),
  );
}

/// Bulle posée au milieu de l'itinéraire : « 8 min 570 m ».
class WalkBubble extends StatelessWidget {
  const WalkBubble({super.key, required this.info});
  final WalkInfo info;

  @override
  Widget build(BuildContext context) {
    final est = info.estimated;
    final fg = est ? Colors.white : StudentColors.ink;
    return Center(
      child: Container(
        height: 32,
        padding: const EdgeInsets.fromLTRB(9, 0, 12, 0),
        decoration: BoxDecoration(
          color: est ? StudentColors.night.withValues(alpha: 0.92) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: est ? Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.5) : null,
          boxShadow: const [BoxShadow(color: StudentColors.shadowMedium, blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.directions_walk_rounded, size: 18, color: fg),
            const SizedBox(width: 6),
            Text(
              walkMinutes(info),
              style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
            const SizedBox(width: 6),
            Text(
              formatDistance(info.meters),
              style: TextStyle(color: fg.withValues(alpha: 0.6), fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ondes autour de ma position pendant la recherche d'une catégorie.
class ScanRings extends StatefulWidget {
  const ScanRings({super.key});

  @override
  State<ScanRings> createState() => _ScanRingsState();
}

class _ScanRingsState extends State<ScanRings> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(painter: _ScanPainter(_c.value)),
    ),
  );
}

class _ScanPainter extends CustomPainter {
  _ScanPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final k = (t + i / 3) % 1;
      canvas.drawCircle(
        c,
        size.width / 2 * (0.1 + 0.9 * k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.5 * (1 - k)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScanPainter old) => old.t != t;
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
    const blue = StudentColors.userCone;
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
