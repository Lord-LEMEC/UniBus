import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:latlong2/latlong.dart';

import '../../core/config/env.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/bus_location.dart';
import '../../models/transit.dart';
import '../../providers/core_providers.dart';
import '../../services/location_service.dart';
import '../../models/service_message.dart';
import '../../widgets/basemap.dart';
import '../../widgets/common.dart';
import '../../widgets/liquid_glass.dart';
import 'around_me.dart';
import 'eta.dart';
import 'map_panels.dart';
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

  // Arrêt touché sur la carte : fiche et itinéraire à pied.
  Place? _place;
  WalkRoute? _walk;

  // Annonce ou incident reçu, affiché au-dessus du panneau (maquette lot 05).
  ServiceMessage? _message;
  DateTime? _messageAt;

  /// Localisation refusée : le bouton « Ma position » l'indique.
  bool _locDenied = false;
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
      setState(() => _locDenied = access == LocationAccess.denied || access == LocationAccess.deniedForever);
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

  // ------------------------------------------------------------------ arrêts

  void _clearPlace() => setState(() {
    _place = null;
    _walk = null;
  });

  /// Arrêt touché sur la carte : sa fiche s'ouvre dans le panneau.
  Future<void> _selectPlace(Place p) async {
    HapticFeedback.lightImpact();
    setState(() {
      _place = p;
      _walk = null;
      _selectedBus = null;
      _follow = false;
    });
    if (_sheet.isAttached) {
      _sheet.animateTo(0.5, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
    final me = _me;
    if (me != null && metersBetween(me, p.position) < 4000 && _ready) {
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: [me, p.position],
          padding: const EdgeInsets.fromLTRB(70, 220, 90, 480),
          maxZoom: 16.6,
        ),
      );
    } else {
      await _flyTo(p.position, math.max(_map.camera.zoom, 16.2));
    }
  }

  /// Itinéraire à pied jusqu'à l'arrêt affiché.
  Future<void> _showWalk() async {
    final me = _me;
    final p = _place;
    if (me == null || p == null) return;
    final route = await ref.read(placesServiceProvider).walk(me, p.position);
    if (!mounted || _place != p) return;
    setState(() {
      _walk = route;
    });
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: [...route.path, me],
        padding: const EdgeInsets.fromLTRB(60, 210, 80, 420),
        maxZoom: 17,
      ),
    );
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
    ref.listen<AsyncValue<ServiceMessage>>(serviceMessagesProvider, (_, next) {
      final m = next.value;
      if (m != null) {
        setState(() {
          _message = m;
          _messageAt = DateTime.now();
        });
      }
    });
    ref.listen<MapFocusRequest?>(mapFocusProvider, (_, next) {
      if (next != null) _handleFocus(next);
    });
    // Mode suivi : la caméra accompagne le car sélectionné à chaque position.
    ref.listen<BusLocation?>(liveBusesProvider.select((m) => m[_selectedBus]), (_, next) {
      if (_follow && next != null && _ready) _flyTo(next.position, _map.camera.zoom, ms: 900);
    });

    final basemap = ref.watch(studentBasemapProvider);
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
    final online = ref.watch(onlineProvider).value ?? true;
    final socketUp = ref.watch(realtimeConnectedProvider).value ?? false;
    final liveCount = visibleBuses.where((b) => b.freshness(now) == Freshness.live && !b.paused).length;
    final lastPosition = buses.values.isEmpty
        ? null
        : buses.values.map((b) => b.recordedAt).reduce((a, b) => a.isAfter(b) ? a : b);
    int indexOf(String routeId) => routes.indexWhere((r) => r.id == routeId).clamp(0, 99);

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
              basemapLayer(basemap, fallback: nightTileLayer),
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
                      color: StudentColors.userCone.withValues(alpha: 0.12),
                      borderColor: StudentColors.userCone.withValues(alpha: 0.45),
                      borderStrokeWidth: 1,
                    ),
                  ],
                ),
              // Itinéraire à pied : pointillés blancs le long des rues, ou
              // tirets en ligne droite quand c'est une estimation.
              if (_walk != null && _walk!.path.length > 1)
                PolylineLayer(
                  polylines: [
                    if (!_walk!.estimated)
                      Polyline(points: _walk!.path, strokeWidth: 9, color: Colors.white.withValues(alpha: 0.12)),
                    Polyline(
                      points: _walk!.path,
                      strokeWidth: _walk!.estimated ? 3 : 4.5,
                      color: Colors.white.withValues(alpha: _walk!.estimated ? 0.85 : 1),
                      pattern: _walk!.estimated
                          ? StrokePattern.dashed(segments: const [12, 9])
                          : StrokePattern.dotted(spacingFactor: 1.8),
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
              // Temps à pied posé au milieu du tracé.
              if (_walk != null && _walk!.path.length > 1)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _walk!.estimated
                          ? LatLng(
                              (_walk!.path.first.latitude + _walk!.path.last.latitude) / 2,
                              (_walk!.path.first.longitude + _walk!.path.last.longitude) / 2,
                            )
                          : _walk!.path[_walk!.path.length ~/ 2],
                      width: 190,
                      height: 40,
                      child: WalkBubble(info: _walk!.info),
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
                          bubble: _zoom < 11
                              ? null
                              : _selectedBus == b.busId
                              ? '${b.busNumber ?? b.busId}  ${bubbleFor(b) ?? ''}'.trim()
                              : bubbleFor(b),
                          selected: _selectedBus == b.busId,
                          lineNumber: indexOf(b.routeId) + 1,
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
                  colors: [StudentColors.veil, StudentColors.veilClear, StudentColors.veilClear, StudentColors.veilLight],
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
                    MapTopBar(
                      title: filtered == null ? 'Toutes les lignes' : '${filtered.name} · vers ${filtered.destination}',
                      subtitle: !online && lastPosition != null
                          ? 'Positions figées à ${formatTime(lastPosition)}'
                          : '${liveCount == 0 ? 'Aucun' : liveCount} car${liveCount > 1 ? 's' : ''} en direct · '
                                '${visibleBuses.length} en service',
                      onBack: filtered == null ? null : () => _setFilter(null),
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
                            LineCountChip(
                              label: 'Toutes',
                              selected: filterRouteId == null,
                              onTap: () => _setFilter(null),
                            ),
                            for (var i = 0; i < routes.length; i++)
                              LineCountChip(
                                label: routes[i].name,
                                selected: filterRouteId == routes[i].id,
                                color: _neon(AppColors.lineColor(i)),
                                count: buses.values.where((b) => b.routeId == routes[i].id).length,
                                onTap: () => _setFilter(routes[i].id),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (routes.isNotEmpty && (!online || !socketUp)) ...[
                      const SizedBox(height: 10),
                      ConnectionBanner(
                        offline: !online,
                        lastPosition: lastPosition,
                        onRetry: () => ref.read(liveBusesProvider.notifier).refresh(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Panneau du bas, à tirer. La clé le garde intact quand l'en-tête
          // disparaît pendant la recherche (sinon il serait recréé en double).
          Positioned.fill(
            key: const ValueKey('panneau-du-bas'),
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
                    indexOf: indexOf,
                    listCaption: !online && lastPosition != null
                        ? 'Positions de ${formatTime(lastPosition)}'
                        : 'Temps estimés',
                    onCenter: (b) => _flyTo(b.position, 16.5),
                    replacement: _panelOverride(),
                  ),
                ),
              ),
            ),
          ),

          // Commandes de la carte, rangées derrière un bouton « ⋮ » posé en bas à
          // droite, juste au-dessus du panneau (il le suit quand on le tire).
          // Elles sortent vers le haut. Panneau grand ouvert : le bouton s'efface.
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) {
                final navSpace = kFloatingNavSpace + MediaQuery.paddingOf(context).bottom;
                final area = box.maxHeight - navSpace;
                return ListenableBuilder(
                  listenable: _sheet,
                  builder: (context, _) {
                    final size = _sheet.isAttached ? _sheet.size : 0.3;
                    final visible = size <= 0.45;
                    return Stack(
                      children: [
                        Positioned(
                          right: 14,
                          bottom: navSpace + size * area + 10,
                          child: AnimatedOpacity(
                            opacity: visible ? 1 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: IgnorePointer(
                              ignoring: !visible,
                              child: MapToolsDial(
                                key: const ValueKey('commandes-carte'),
                                upward: true,
                                children: [
                                  BasemapButton(provider: studentBasemapProvider, showLegend: true),
                                  GlassIconButton(
                                    icon: _locDenied ? Icons.location_disabled_rounded : Icons.my_location_rounded,
                                    tooltip: _locDenied ? 'Localisation refusée' : 'Ma position',
                                    onPressed: () => _locateMe(),
                                  ),
                                  GlassIconButton(
                                    icon: Icons.add_rounded,
                                    tooltip: 'Zoomer',
                                    onPressed: () => _flyTo(_map.camera.center, _map.camera.zoom + 1, ms: 300),
                                  ),
                                  GlassIconButton(
                                    icon: Icons.remove_rounded,
                                    tooltip: 'Dézoomer',
                                    onPressed: () => _flyTo(_map.camera.center, _map.camera.zoom - 1, ms: 300),
                                  ),
                                  GlassIconButton(
                                    icon: Icons.refresh_rounded,
                                    tooltip: 'Actualiser',
                                    onPressed: () => ref.read(liveBusesProvider.notifier).refresh(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          MapAttribution(dark: basemap.isDark || !Env.hasMapbox),

          // Annonce ou incident, posé juste au-dessus du panneau.
          if (_message != null)
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, box) {
                  final navSpace = kFloatingNavSpace + MediaQuery.paddingOf(context).bottom;
                  final area = box.maxHeight - navSpace;
                  return ListenableBuilder(
                    listenable: _sheet,
                    builder: (context, _) {
                      final size = _sheet.isAttached ? _sheet.size : 0.3;
                      return Stack(
                        children: [
                          Positioned(
                            left: 14,
                            // Place laissée au bouton « ⋮ » posé au même niveau.
                            right: 72,
                            bottom: navSpace + size * area + 8,
                            child: ServiceMessageCard(
                              message: _message!,
                              receivedAt: _messageAt ?? DateTime.now(),
                              onClose: () => setState(() => _message = null),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Contenu prioritaire du panneau : fiche de l'arrêt touché.
  Widget? _panelOverride() {
    final stop = _place?.stop;
    if (stop == null) return null;
    return StopDetailCard(
      key: ValueKey('arret-${stop.id}'),
      stop: stop,
      me: _me,
      now: ref.read(clockProvider).value ?? DateTime.now(),
      onClose: _clearPlace,
      onSelectBus: _selectBus,
      onWalk: _showWalk,
    );
  }
}

/// Bouton « ⋮ » qui sort et range les commandes de la carte.
///
/// Fermé par défaut : la carte reste dégagée. Un toucher fait sortir les
/// commandes en cascade (vers le haut si [upward], sinon vers le bas) ; un
/// second les range. Rangées, elles ne captent ni le toucher ni le lecteur
/// d'écran.
class MapToolsDial extends StatefulWidget {
  const MapToolsDial({super.key, required this.children, this.initiallyOpen = false, this.upward = false});
  final List<Widget> children;
  final bool initiallyOpen;

  /// Vrai : le bouton est en bas et les commandes montent au-dessus de lui.
  final bool upward;

  @override
  State<MapToolsDial> createState() => _MapToolsDialState();
}

class _MapToolsDialState extends State<MapToolsDial> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 280),
    value: widget.initiallyOpen ? 1 : 0,
  );

  bool get _open => _c.status == AnimationStatus.forward || _c.status == AnimationStatus.completed;

  void _toggle() {
    HapticFeedback.selectionClick();
    if (_open) {
      _c.reverse();
    } else {
      _c.forward();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.children.length;
    final up = widget.upward;
    final toggle = AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Transform.rotate(
        angle: Curves.easeOutCubic.transform(_c.value) * math.pi / 2,
        child: GlassIconButton(
          icon: Icons.more_vert_rounded,
          tooltip: _open ? 'Ranger les commandes' : 'Afficher les commandes',
          active: _open,
          onPressed: _toggle,
        ),
      ),
    );
    final tools = SizeTransition(
      sizeFactor: CurvedAnimation(parent: _c, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
      alignment: up ? Alignment.bottomCenter : Alignment.topCenter,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final hidden = _c.value < 0.01;
          return IgnorePointer(
            ignoring: !_open,
            child: ExcludeSemantics(
              excluding: hidden,
              child: Column(
                children: [
                  // La cascade part toujours du bouton : vers le haut, la
                  // commande la plus proche (la dernière) arrive en premier.
                  for (var i = 0; i < n; i++) _item(up ? n - 1 - i : i, n, widget.children[i]),
                ],
              ),
            ),
          );
        },
      ),
    );
    return Column(mainAxisSize: MainAxisSize.min, children: up ? [tools, toggle] : [toggle, tools]);
  }

  /// Chaque commande arrive avec un léger décalage (cascade), en glissant
  /// depuis le bouton « ⋮ ». [i] : rang depuis le bouton.
  Widget _item(int i, int n, Widget child) {
    final up = widget.upward;
    final begin = (i / n) * 0.45;
    final t = Interval(
      begin,
      (begin + 0.55).clamp(0.0, 1.0),
      curve: Curves.easeOutBack,
    ).transform(_c.value).clamp(0.0, 1.2);
    return Padding(
      padding: up ? const EdgeInsets.only(bottom: 10) : const EdgeInsets.only(top: 10),
      child: Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (up ? 24 : -24) * (1 - t)),
          child: Transform.scale(scale: 0.7 + 0.3 * t, child: child),
        ),
      ),
    );
  }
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
    required this.indexOf,
    required this.listCaption,
    required this.onCenter,
  });

  final int Function(String routeId) indexOf;
  final String listCaption;
  final ValueChanged<BusLocation> onCenter;

  /// Remplace tout le contenu (fiche d'un lieu, liste d'une catégorie).
  final Widget? replacement;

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
                  ? BusDetailCard(
                      key: ValueKey(selected.busId),
                      bus: selected,
                      route: routes.where((r) => r.id == selected.routeId).firstOrNull,
                      index: indexOf(selected.routeId),
                      now: now,
                      following: following,
                      onClose: onBack,
                      onToggleFollow: onToggleFollow,
                      onCenter: () => onCenter(selected),
                    )
                  : Column(
                      key: const ValueKey('liste'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text('Cars en route', style: displayStyle(17)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                listCaption,
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: StudentColors.muted, fontSize: 12),
                              ),
                            ),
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
                          BusRowCard(
                            bus: b,
                            route: routes.where((r) => r.id == b.routeId).firstOrNull,
                            index: indexOf(b.routeId),
                            minutes: bubbleFor(b),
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
            Freshness.stale => ('Non actualisée · ${formatTime(bus.recordedAt)}', AppColors.nightWarning),
            Freshness.unavailable => ('Indisponible', StudentColors.errorText),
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
