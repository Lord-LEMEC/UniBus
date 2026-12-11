import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:latlong2/latlong.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/bus_location.dart';
import '../../models/transit.dart';
import '../../providers/core_providers.dart';
import '../../services/location_service.dart';
import '../../widgets/common.dart';
import '../../widgets/liquid_glass.dart';
import 'around_me.dart';
import 'eta.dart';
import 'night_map.dart';
import 'student_providers.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Place réservée à la barre de navigation flottante de l'espace étudiant.
const kFloatingNavSpace = 92.0;

/// Carte en direct (cahier 4.3), façon application de VTC : la carte est
/// l'écran, tout le reste flotte dessus en verre liquide.
class PassengerMapScreen extends ConsumerStatefulWidget {
  const PassengerMapScreen({super.key});

  @override
  ConsumerState<PassengerMapScreen> createState() => _PassengerMapScreenState();
}

class _PassengerMapScreenState extends ConsumerState<PassengerMapScreen> with TickerProviderStateMixin {
  final _map = MapController();
  final _sheet = DraggableScrollableController();
  String? _selectedBus;
  bool _follow = false;
  LatLng? _me;
  double? _meAccuracy;
  double? _meHeading;
  double _zoom = 13.8;

  // Autour de moi.
  PlaceCategory? _category;
  List<Place> _places = const [];
  bool _placesLoading = false;
  String? _placesError;
  Place? _place;
  WalkRoute? _walk;
  bool _walking = false;
  StreamSubscription<Position>? _meSub;
  bool _locating = false;
  bool _autoLocated = false;
  bool _ready = false;
  MapFocusRequest? _pendingFocus;
  AnimationController? _flight;

  void _setFilter(String? id) {
    HapticFeedback.selectionClick();
    ref.read(mapFilterProvider.notifier).set(id);
    setState(() => _selectedBus = null);
  }

  @override
  void initState() {
    super.initState();
    // Carte déjà affichée au démarrage : on cherche la position tout de suite.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(passengerTabProvider) == StudentTab.map) _autoLocate();
    });
  }

  @override
  void dispose() {
    _meSub?.cancel();
    _flight?.dispose();
    _map.dispose();
    _sheet.dispose();
    super.dispose();
  }

  /// Déplacement animé de la caméra (vol doux, léger dézoom sur les longs trajets).
  Future<void> _flyTo(LatLng target, double zoom, {int ms = 1100}) async {
    if (!_ready) return;
    _flight?.dispose();
    final from = _map.camera.center;
    final fromZoom = _map.camera.zoom;
    final c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: ms),
    );
    _flight = c;
    final t = CurvedAnimation(parent: c, curve: Curves.easeInOutCubic);
    final dist = const Distance().as(LengthUnit.Meter, from, target);
    final arcDepth = dist > 800 ? 1.2 : 0.0;
    c.addListener(() {
      final v = t.value;
      final arc = arcDepth * (1 - (2 * v - 1) * (2 * v - 1));
      _map.move(
        LatLng(
          from.latitude + (target.latitude - from.latitude) * v,
          from.longitude + (target.longitude - from.longitude) * v,
        ),
        fromZoom + (zoom - fromZoom) * v - arc,
      );
    });
    await c.forward();
  }

  Future<void> _selectBus(BusLocation bus) async {
    HapticFeedback.lightImpact();
    setState(() {
      _selectedBus = bus.busId;
      _follow = true;
      _place = null;
      _walk = null;
      _category = null;
      _places = const [];
    });
    if (_sheet.isAttached) {
      _sheet.animateTo(0.42, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
    await _flyTo(bus.position, 16.5);
  }

  /// Bouton « Où est mon car ? » : vole jusqu'au car et le sélectionne.
  Future<void> _handleFocus(MapFocusRequest req) async {
    if (!_ready) {
      _pendingFocus = req;
      return;
    }
    ref.read(mapFocusProvider.notifier).consumed();
    final bus = req.busId == null ? null : ref.read(liveBusesProvider)[req.busId];
    if (bus != null) {
      await _selectBus(bus);
      return;
    }
    final routes = ref.read(routesProvider).value ?? const <RouteLine>[];
    final route = routes.where((r) => r.id == req.routeId).firstOrNull;
    if (route != null && route.path.length > 1) {
      _map.fitCamera(
        CameraFit.coordinates(coordinates: route.path, padding: const EdgeInsets.fromLTRB(40, 190, 40, 260)),
      );
    }
    if (mounted) {
      showSnack(context, 'Aucun car de ${route?.name ?? 'cette ligne'} ne circule pour le moment.');
    }
  }

  /// Première ouverture de la carte : affiche « vous êtes ici » sans
  /// déplacer la caméra (elle peut être en train de montrer un car).
  void _autoLocate() {
    if (_autoLocated) return;
    _autoLocated = true;
    _locateMe(userAsked: false);
  }

  /// Bouton « Ma position » ([userAsked]) ou ouverture de la carte.
  Future<void> _locateMe({bool userAsked = true}) async {
    if (userAsked && _me != null) {
      setState(() => _follow = false);
      await _flyTo(_me!, 16);
    }
    if (_locating) return;
    _locating = true;
    try {
      final location = ref.read(locationServiceProvider);
      final access = await location.ensureAccess();
      if (!mounted) return;
      if (access != LocationAccess.granted) {
        if (userAsked) {
          showSnack(context, switch (access) {
            LocationAccess.serviceDisabled => 'Activez la localisation du téléphone pour vous voir sur la carte.',
            _ =>
              'Localisation refusée. Sur iPhone : Réglages › Confidentialité › Service de localisation '
                  "› Sites web Safari › « Lorsque l'app est active ». Puis rechargez la page.",
          }, error: true);
        }
        return;
      }
      _listenToMe(location);
      final p = await location.current();
      if (!mounted) return;
      if (p == null) {
        if (userAsked && _me == null) {
          showSnack(
            context,
            "Position introuvable pour le moment. Réessayez près d'une fenêtre ou dehors.",
            error: true,
          );
        }
        return;
      }
      final first = _me == null;
      setState(() => _setMe(p));
      if (userAsked && first) {
        setState(() => _follow = false);
        await _flyTo(_me!, 16);
      }
    } finally {
      _locating = false;
    }
  }

  void _setMe(Position p) {
    _me = LatLng(p.latitude, p.longitude);
    _meAccuracy = p.accuracy > 0 ? p.accuracy : null;
    // Le cap n'a de sens qu'en marchant (sinon il tourne au hasard).
    _meHeading = p.speed > 0.6 && p.heading >= 0 ? p.heading : null;
  }

  // ------------------------------------------------------------ autour de moi

  List<Stop> _allStops() => [
    for (final list in (ref.read(stopsByRouteProvider).value ?? const <String, List<Stop>>{}).values) ...list,
  ];

  Stop? _nearestStop(LatLng from) {
    Stop? best;
    var bestM = double.infinity;
    for (final s in _allStops()) {
      final m = metersBetween(from, s.position);
      if (m < bestM) {
        bestM = m;
        best = s;
      }
    }
    return best;
  }

  void _clearPlace() => setState(() {
    _place = null;
    _walk = null;
  });

  Future<void> _openCategory(PlaceCategory? c) async {
    HapticFeedback.selectionClick();
    setState(() {
      _category = c;
      _places = const [];
      _placesError = null;
      _place = null;
      _walk = null;
      _selectedBus = null;
      _follow = false;
    });
    if (c == null) return;
    final center = _me ?? _map.camera.center;
    setState(() => _placesLoading = true);
    if (_sheet.isAttached) {
      _sheet.animateTo(0.42, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
    try {
      final found = await ref.read(placesServiceProvider).nearby(c, center);
      if (!mounted || _category != c) return;
      setState(() => _places = found);
      if (found.isNotEmpty) {
        _map.fitCamera(
          CameraFit.coordinates(
            coordinates: [center, ...found.take(12).map((p) => p.position)],
            padding: const EdgeInsets.fromLTRB(50, 200, 80, 380),
            maxZoom: 16.5,
          ),
        );
      }
    } catch (_) {
      if (mounted && _category == c) {
        setState(() => _placesError = 'Lieux indisponibles pour le moment. Vérifiez la connexion.');
      }
    } finally {
      if (mounted && _category == c) setState(() => _placesLoading = false);
    }
  }

  Future<void> _selectPlace(Place p) async {
    HapticFeedback.lightImpact();
    setState(() {
      _place = p;
      _walk = null;
      _selectedBus = null;
      _follow = false;
    });
    if (_sheet.isAttached) {
      _sheet.animateTo(0.42, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
    await _flyTo(p.position, math.max(_map.camera.zoom, 16.2));
  }

  Future<void> _showWalk() async {
    final me = _me;
    final p = _place;
    if (me == null || p == null) return;
    setState(() => _walking = true);
    final route = await ref.read(placesServiceProvider).walk(me, p.position);
    if (!mounted) return;
    setState(() => _walking = false);
    if (_place != p) return;
    setState(() => _walk = route);
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: route.path.length > 1 ? route.path : [me, p.position],
        padding: const EdgeInsets.fromLTRB(60, 210, 80, 400),
        maxZoom: 17,
      ),
    );
  }

  Future<void> _goToStop(Stop s) async {
    await _selectPlace(Place.fromStop(s));
    if (_me != null) await _showWalk();
  }

  Future<void> _openSearch() async {
    final p = await showPlaceSearch(context, ref, near: _me ?? _map.camera.center);
    if (p != null && mounted) {
      setState(() {
        _category = null;
        _places = const [];
      });
      await _selectPlace(p);
    }
  }

  /// Le point « vous êtes ici » suit vos déplacements.
  void _listenToMe(LocationService location) {
    _meSub ??= location.passengerPositions().listen(
      (p) {
        if (mounted) setState(() => _setMe(p));
      },
      onError: (_) {}, // le dernier point connu reste affiché
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<StudentTab>(passengerTabProvider, (_, tab) {
      if (tab == StudentTab.map) _autoLocate();
    });
    ref.listen<MapFocusRequest?>(mapFocusProvider, (_, next) {
      if (next != null) _handleFocus(next);
    });
    // Mode suivi : la caméra accompagne le car sélectionné à chaque position.
    ref.listen<BusLocation?>(liveBusesProvider.select((m) => m[_selectedBus]), (_, next) {
      if (_follow && next != null && _ready) _flyTo(next.position, _map.camera.zoom, ms: 900);
    });

    final filterRouteId = ref.watch(mapFilterProvider);
    final routesAsync = ref.watch(routesProvider);
    final routes = routesAsync.value ?? const <RouteLine>[];
    final stopsByRoute = ref.watch(stopsByRouteProvider).value ?? const {};
    final buses = ref.watch(liveBusesProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    final visibleRoutes = [
      for (var i = 0; i < routes.length; i++)
        if (filterRouteId == null || routes[i].id == filterRouteId) (i, routes[i]),
    ];
    final visibleBuses = buses.values.where((b) => filterRouteId == null || b.routeId == filterRouteId).toList()
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    final filtered = routes.where((r) => r.id == filterRouteId).firstOrNull;

    String? bubbleFor(BusLocation b) {
      if (b.paused) return 'Pause';
      if (b.freshness(now) != Freshness.live) return formatTime(b.recordedAt);
      final route = routes.where((r) => r.id == b.routeId).firstOrNull;
      if (route == null) return null;
      final eta = estimateArrival(bus: b, route: route, stops: stopsByRoute[route.id] ?? const [], now: now);
      return eta.duration == null ? null : formatEta(eta.duration!);
    }

    Color lineColor(String routeId) =>
        _neon(AppColors.lineColor(routes.indexWhere((r) => r.id == routeId).clamp(0, 99)));

    return ColoredBox(
      color: StudentColors.night,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: const LatLng(5.3460, -3.9880),
              initialZoom: 13.8,
              backgroundColor: StudentColors.night,
              onMapReady: () {
                _ready = true;
                final pending = _pendingFocus ?? ref.read(mapFocusProvider);
                _pendingFocus = null;
                if (pending != null) _handleFocus(pending);
              },
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture && _follow) setState(() => _follow = false);
                // Repeint seulement quand un palier d'affichage change.
                int tier(double z) => z < 11
                    ? 0
                    : z < 12.5
                    ? 1
                    : z < 15
                    ? 2
                    : 3;
                if (tier(camera.zoom) != tier(_zoom)) {
                  setState(() => _zoom = camera.zoom);
                } else {
                  _zoom = camera.zoom;
                }
              },
            ),
            children: [
              nightTileLayer(),
              PolylineLayer(
                polylines: [
                  for (final (i, r) in visibleRoutes)
                    if (r.path.length > 1) ...glowingLine(r.path, _neon(AppColors.lineColor(i))),
                ],
              ),
              // Précision de ma position (cercle en mètres réels).
              if (_me != null && _meAccuracy != null && _meAccuracy! < 1500)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: _me!,
                      radius: _meAccuracy!,
                      useRadiusInMeter: true,
                      color: const Color(0xFF4C8DFF).withValues(alpha: 0.12),
                      borderColor: const Color(0xFF4C8DFF).withValues(alpha: 0.45),
                      borderStrokeWidth: 1,
                    ),
                  ],
                ),
              // Itinéraire à pied : pointillés blancs.
              if (_walk != null && _walk!.path.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(points: _walk!.path, strokeWidth: 9, color: Colors.white.withValues(alpha: 0.12)),
                    Polyline(
                      points: _walk!.path,
                      strokeWidth: 4.5,
                      color: Colors.white,
                      pattern: StrokePattern.dotted(spacingFactor: 1.8),
                    ),
                  ],
                ),
              // Arrêts : seulement quand on est assez près.
              if (_zoom >= 12.5)
                MarkerLayer(
                  markers: [
                    for (final (i, r) in visibleRoutes)
                      for (final s in stopsByRoute[r.id] ?? const <Stop>[])
                        Marker(
                          point: s.position,
                          width: 16,
                          height: 16,
                          child: GestureDetector(
                            onTap: () => _selectPlace(Place.fromStop(s)),
                            child: _StopGlow(color: _neon(AppColors.lineColor(i))),
                          ),
                        ),
                  ],
                ),
              // Lieux autour de moi (catégorie choisie, ou lieu recherché).
              MarkerLayer(
                markers: [
                  for (final p in [..._places.where((x) => x.id != _place?.id), ?_place])
                    Marker(
                      point: p.position,
                      width: 128,
                      height: 70,
                      alignment: const Alignment(0, 0.38),
                      child: GestureDetector(
                        onTap: () => _selectPlace(p),
                        child: PlacePin(place: p, selected: _place?.id == p.id, showLabel: _zoom >= 15),
                      ),
                    ),
                ],
              ),
              MarkerLayer(
                markers: [
                  for (final b in visibleBuses)
                    Marker(
                      point: b.position,
                      width: 74,
                      height: 82,
                      alignment: const Alignment(0, -0.35),
                      child: GestureDetector(
                        onTap: () => _selectBus(b),
                        child: TopViewBusMarker(
                          color: lineColor(b.routeId),
                          freshness: b.freshness(now),
                          heading: b.heading,
                          paused: b.paused,
                          bubble: _zoom < 11 ? null : bubbleFor(b),
                          selected: _selectedBus == b.busId,
                        ),
                      ),
                    ),
                ],
              ),
              // « Vous êtes ici » au-dessus des cars : jamais caché.
              if (_me != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _me!,
                      width: 70,
                      height: 70,
                      child: MeMarker(heading: _meHeading),
                    ),
                  ],
                ),
            ],
          ),

          // Vignettage : fondu sombre en haut et en bas pour la lisibilité.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCC050D24), Color(0x00050D24), Color(0x00050D24), Color(0xAA050D24)],
                  stops: [0, 0.22, 0.7, 1],
                ),
              ),
              child: SizedBox.expand(),
            ),
          ),

          // En-tête flottant en verre.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TopBar(
                      title: filtered?.name ?? 'Toutes les lignes',
                      subtitle: filtered == null
                          ? '${visibleBuses.length} cars sur le réseau'
                          : 'vers ${filtered.destination}',
                      error: routesAsync.hasError && routes.isEmpty
                          ? ApiException.from(routesAsync.error!).message
                          : null,
                    ),
                    if (routes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          children: [
                            _lineChip('Toutes', null, filterRouteId == null, StudentColors.cobalt),
                            for (var i = 0; i < routes.length; i++)
                              _lineChip(
                                routes[i].name,
                                routes[i].id,
                                filterRouteId == routes[i].id,
                                _neon(AppColors.lineColor(i)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Commandes flottantes à droite.
          Positioned(
            right: 14,
            top: MediaQuery.paddingOf(context).top + 150,
            child: Column(
              children: [
                GlassIconButton(icon: Icons.search_rounded, tooltip: 'Rechercher un lieu', onPressed: _openSearch),
                const SizedBox(height: 10),
                GlassIconButton(icon: Icons.my_location_rounded, tooltip: 'Ma position', onPressed: () => _locateMe()),
                const SizedBox(height: 10),
                GlassIconButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoomer',
                  onPressed: () => _flyTo(_map.camera.center, _map.camera.zoom + 1, ms: 300),
                ),
                const SizedBox(height: 10),
                GlassIconButton(
                  icon: Icons.remove_rounded,
                  tooltip: 'Dézoomer',
                  onPressed: () => _flyTo(_map.camera.center, _map.camera.zoom - 1, ms: 300),
                ),
                const SizedBox(height: 10),
                GlassIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Actualiser',
                  onPressed: () => ref.read(liveBusesProvider.notifier).refresh(),
                ),
              ],
            ),
          ),

          // Panneau du bas, à tirer.
          Positioned.fill(
            bottom: kFloatingNavSpace + MediaQuery.paddingOf(context).bottom,
            child: DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: 0.3,
              minChildSize: 0.13,
              maxChildSize: 0.62,
              snap: true,
              snapSizes: const [0.13, 0.3, 0.42, 0.62],
              builder: (context, scroll) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: LiquidGlass(
                  radius: 30,
                  child: _BusPanel(
                    scroll: scroll,
                    buses: visibleBuses,
                    routes: routes,
                    selectedBusId: _selectedBus,
                    following: _follow,
                    now: now,
                    onSelect: _selectBus,
                    onBack: () => setState(() {
                      _selectedBus = null;
                      _follow = false;
                    }),
                    onToggleFollow: () => setState(() => _follow = !_follow),
                    lineColor: lineColor,
                    bubbleFor: bubbleFor,
                    replacement: _panelOverride(),
                    top: AroundMeSection(
                      me: _me,
                      nearestStop: _me == null ? null : _nearestStop(_me!),
                      category: _category,
                      loading: _placesLoading,
                      onStop: _goToStop,
                      onCategory: _openCategory,
                      onLocate: () => _locateMe(),
                    ),
                  ),
                ),
              ),
            ),
          ),

          nightAttribution(),
        ],
      ),
    );
  }

  /// Contenu prioritaire du panneau : fiche d'un lieu, ou liste d'une catégorie.
  Widget? _panelOverride() {
    final p = _place;
    if (p != null) {
      return PlaceDetail(
        key: ValueKey('lieu-${p.id}'),
        place: p,
        me: _me,
        walk: _walk,
        walking: _walking,
        nearestStop: p.stop != null ? null : _nearestStop(p.position),
        onBack: _clearPlace,
        onWalk: _showWalk,
        onStop: _goToStop,
      );
    }
    final c = _category;
    if (c != null) {
      return PlacesList(
        key: ValueKey('cat-${c.name}'),
        category: c,
        places: _places,
        origin: _me ?? _map.camera.center,
        loading: _placesLoading,
        error: _placesError,
        onSelect: _selectPlace,
        onClose: () => _openCategory(null),
      );
    }
    return null;
  }

  Widget _lineChip(String label, String? id, bool selected, Color color) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: GlassChip(
      onTap: () => _setFilter(id),
      selectedColor: selected ? color : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!selected) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
          ],
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: selected ? 1 : 0.92),
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Couleur de ligne éclaircie pour briller sur la carte de nuit.
Color _neon(Color c) => Color.lerp(c, Colors.white, 0.38)!;

class _StopGlow extends StatelessWidget {
  const _StopGlow({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: StudentColors.night,
      border: Border.all(color: color, width: 3),
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 8)],
    ),
  );
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.title, required this.subtitle, this.error});
  final String title;
  final String subtitle;
  final String? error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final socketUp = ref.watch(realtimeConnectedProvider).value ?? false;
    final online = ref.watch(onlineProvider).value ?? true;
    final (label, color) = !online
        ? ('Hors ligne', const Color(0xFFFF6B6B))
        : socketUp
        ? ('Temps réel', StudentColors.live)
        : ('Reconnexion…', StudentColors.accent);

    return LiquidGlass(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: StudentColors.cobalt.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.directions_bus_filled_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: displayStyle(16), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(
                  error ?? subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: error != null ? const Color(0xFFFF8A8A) : StudentColors.muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Contenu du panneau : liste des cars, ou fiche du car sélectionné.
class _BusPanel extends ConsumerWidget {
  const _BusPanel({
    required this.scroll,
    required this.buses,
    required this.routes,
    required this.selectedBusId,
    required this.following,
    required this.now,
    required this.onSelect,
    required this.onBack,
    required this.onToggleFollow,
    required this.lineColor,
    required this.bubbleFor,
    this.replacement,
    this.top,
  });

  /// Remplace tout le contenu (fiche d'un lieu, liste d'une catégorie).
  final Widget? replacement;

  /// Affiché au-dessus de la liste des cars.
  final Widget? top;
  final ScrollController scroll;
  final List<BusLocation> buses;
  final List<RouteLine> routes;
  final String? selectedBusId;
  final bool following;
  final DateTime now;
  final ValueChanged<BusLocation> onSelect;
  final VoidCallback onBack;
  final VoidCallback onToggleFollow;
  final Color Function(String routeId) lineColor;
  final String? Function(BusLocation) bubbleFor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = buses.where((b) => b.busId == selectedBusId).firstOrNull;
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      children: [
        Center(
          child: Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(a),
              child: child,
            ),
          ),
          child:
              replacement ??
              (selected != null
                  ? _BusDetail(
                      key: ValueKey(selected.busId),
                      bus: selected,
                      route: routes.where((r) => r.id == selected.routeId).firstOrNull,
                      now: now,
                      following: following,
                      onBack: onBack,
                      onToggleFollow: onToggleFollow,
                    )
                  : Column(
                      key: const ValueKey('liste'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (top != null) ...[top!, const SizedBox(height: 20)],
                        Row(
                          children: [
                            Text('Cars en route', style: displayStyle(17)),
                            const Spacer(),
                            Text('${buses.length}', style: displayStyle(17, color: StudentColors.accent)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (buses.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Aucun car en circulation sur cette sélection.',
                              style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
                            ),
                          ),
                        for (final b in buses)
                          _BusRow(
                            bus: b,
                            route: routes.where((r) => r.id == b.routeId).firstOrNull,
                            color: lineColor(b.routeId),
                            bubble: bubbleFor(b),
                            now: now,
                            onTap: () => onSelect(b),
                          ),
                      ],
                    )),
        ),
      ],
    );
  }
}

class _BusRow extends StatelessWidget {
  const _BusRow({
    required this.bus,
    required this.route,
    required this.color,
    required this.bubble,
    required this.now,
    required this.onTap,
  });

  final BusLocation bus;
  final RouteLine? route;
  final Color color;
  final String? bubble;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final live = bus.freshness(now) == Freshness.live && !bus.paused;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    gradient: LinearGradient(
                      colors: [color, Color.lerp(color, Colors.black, 0.35)!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 12)],
                  ),
                  child: const Icon(Icons.directions_bus_filled_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bus.busNumber ?? bus.busId,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${route?.name ?? ''} · vers ${route?.destination ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: StudentColors.muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      bubble ?? '--',
                      style: displayStyle(16, color: live ? StudentColors.accent : StudentColors.muted),
                    ),
                    const SizedBox(height: 3),
                    LiveTag(bus: bus, now: now),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Étiquette de fraîcheur (jamais « en direct » pour une position ancienne).
class LiveTag extends StatelessWidget {
  const LiveTag({super.key, required this.bus, required this.now});
  final BusLocation bus;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final (label, color) = bus.paused
        ? ('En pause', StudentColors.accent)
        : switch (bus.freshness(now)) {
            Freshness.live => ('En direct', StudentColors.live),
            Freshness.stale => ('Non actualisée · ${formatTime(bus.recordedAt)}', const Color(0xFFFFB86B)),
            Freshness.unavailable => ('Indisponible', const Color(0xFFFF8A8A)),
          };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _BusDetail extends ConsumerWidget {
  const _BusDetail({
    super.key,
    required this.bus,
    required this.route,
    required this.now,
    required this.following,
    required this.onBack,
    required this.onToggleFollow,
  });

  final BusLocation bus;
  final RouteLine? route;
  final DateTime now;
  final bool following;
  final VoidCallback onBack;
  final VoidCallback onToggleFollow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = route;
    final stops = r == null ? const <Stop>[] : ref.watch(stopsByRouteProvider).value?[r.id] ?? const <Stop>[];
    final eta = r == null ? null : estimateArrival(bus: bus, route: r, stops: stops, now: now);
    final live = bus.freshness(now) == Freshness.live && !bus.paused;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retour à la liste',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Car ${bus.busNumber ?? bus.busId}', style: displayStyle(20)),
                  Text(
                    '${r?.name ?? ''} · vers ${r?.destination ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            LiveTag(bus: bus, now: now),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              eta?.duration == null ? '--' : formatEta(eta!.duration!),
              style: displayStyle(44, color: live ? StudentColors.accent : StudentColors.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  eta?.nextStop == null ? (eta?.reason ?? '') : 'avant ${eta!.nextStop!.name}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
        if (eta?.reason != null && eta?.nextStop != null) ...[
          const SizedBox(height: 6),
          Text(eta!.reason!, style: const TextStyle(color: Color(0xFFFFB86B), fontSize: 12.5)),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            _Metric(
              icon: Icons.straighten_rounded,
              label: 'Distance',
              value: eta?.distanceMeters == null ? '-' : formatDistance(eta!.distanceMeters!),
            ),
            _Metric(
              icon: Icons.speed_rounded,
              label: 'Vitesse',
              value: !live || bus.speed == null ? '-' : '${bus.speed!.round()} km/h',
            ),
            _Metric(icon: Icons.schedule_rounded, label: 'Mise à jour', value: formatAgo(bus.recordedAt, now)),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: onToggleFollow,
          style: OutlinedButton.styleFrom(
            foregroundColor: following ? StudentColors.ink : Colors.white,
            backgroundColor: following ? StudentColors.accent : Colors.white.withValues(alpha: 0.06),
            side: BorderSide(color: following ? StudentColors.accent : StudentColors.hairline),
            minimumSize: const Size.fromHeight(50),
          ),
          icon: Icon(following ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded),
          label: Text(following ? 'Suivi du car activé' : 'Suivre le car'),
        ),
        const SizedBox(height: 10),
        const Text(
          "L'heure d'arrivée est une estimation, pas une heure garantie.",
          textAlign: TextAlign.center,
          style: TextStyle(color: StudentColors.muted, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: StudentColors.sky),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
          ),
          Text(label, style: const TextStyle(color: StudentColors.muted, fontSize: 11)),
        ],
      ),
    ),
  );
}
