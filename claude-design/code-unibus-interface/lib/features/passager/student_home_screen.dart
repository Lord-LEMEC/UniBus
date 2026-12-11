import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/bus_location.dart';
import '../../models/transit.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/liquid_glass.dart';
import 'bus_3d.dart';
import 'bus_sheet.dart';
import 'eta.dart';
import 'map_screen.dart' show LiveTag, kFloatingNavSpace;
import 'night_map.dart';
import 'student_motion.dart';
import 'student_providers.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Accueil étudiant, mise en page éditoriale inspirée des sites primés :
/// titre géant derrière un car 3D sur plateau tournant (qui tourne aussi au
/// défilement), temps d'attente aux chiffres roulants, bandeau défilant,
/// carrousel du réseau avec un car 3D par ligne, sections numérotées.
class StudentHomeScreen extends ConsumerStatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  ConsumerState<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends ConsumerState<StudentHomeScreen> {
  final _scroll = ScrollController();
  final _ctaKey = GlobalKey();
  double _scrollY = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => setState(() => _scrollY = _scroll.offset));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _whereIsMyCar() async {
    var line = ref.read(effectiveMyLineProvider);
    if (line == null) {
      line = await showLinePicker(context, ref);
      if (line == null || !mounted) return;
    }
    HapticFeedback.mediumImpact();
    final chosen = line;
    final box = _ctaKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null
        ? MediaQuery.sizeOf(context).center(Offset.zero)
        : box.localToGlobal(box.size.center(Offset.zero));
    await circularReveal(
      context,
      origin: origin,
      onCovered: () {
        final bus = ref.read(myBusProvider);
        ref.read(mapFilterProvider.notifier).set(chosen.id);
        ref.read(mapFocusProvider.notifier).request(routeId: chosen.id, busId: bus?.busId);
        ref.read(passengerTabProvider.notifier).select(StudentTab.map);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth is AuthSignedIn ? auth.user : null;
    final hour = DateTime.now().hour;
    final width = MediaQuery.sizeOf(context).width;

    return Stack(
      children: [
        Positioned.fill(child: _CityBackdrop(parallax: _scrollY)),
        const Positioned.fill(child: GrainOverlay()),
        SafeArea(
          bottom: false,
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.only(bottom: kFloatingNavSpace + MediaQuery.paddingOf(context).bottom + 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(
                  children: [
                    const _LiveBadge(),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => ref.read(passengerTabProvider.notifier).select(StudentTab.profile),
                      child: Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.5),
                        ),
                        child: Avatar(initials: user?.initials ?? '?', size: 42),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hour < 18 ? 'Bonjour,' : 'Bonsoir,',
                      style: const TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                    KineticText(
                      '${user?.firstName ?? ''}.',
                      style: displayStyle(44),
                      delay: const Duration(milliseconds: 150),
                    ),
                  ],
                ),
              ),
              _Hero(scrollY: _scrollY, width: width),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _ArrivalStrip()),
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: KeyedSubtree(
                  key: _ctaKey,
                  child: PressableButton(
                    label: 'Où est mon car ?',
                    caption: 'Le voir en direct sur la carte',
                    onPressed: _whereIsMyCar,
                  ),
                ),
              ),
              const SizedBox(height: 40),
              const _LiveMarquee(),
              const SizedBox(height: 40),
              const _SectionTitle(number: '01', title: 'Le réseau', hint: 'Glissez pour voir chaque ligne'),
              const SizedBox(height: 14),
              const _NetworkCarousel(),
              const SizedBox(height: 34),
              const _SectionTitle(number: '02', title: 'Mes arrêts'),
              const SizedBox(height: 14),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _FavoriteStops()),
            ],
          ),
        ),
      ],
    );
  }
}

class _LiveBadge extends ConsumerWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final up = ref.watch(realtimeConnectedProvider).value ?? false;
    final color = up ? StudentColors.live : StudentColors.muted;
    return LiquidGlass(
      radius: 999,
      shadow: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text('UNIBUS', style: displayStyle(11, weight: FontWeight.w700).copyWith(letterSpacing: 2)),
          Text(
            up ? '  ·  EN DIRECT' : '  ·  CONNEXION',
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.4),
          ),
        ],
      ),
    );
  }
}

/// Bloc principal : « MON CAR » en lettres géantes détourées derrière le car
/// 3D, qui pivote quand on fait défiler la page.
class _Hero extends ConsumerWidget {
  const _Hero({required this.scrollY, required this.width});
  final double scrollY;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = ref.watch(effectiveMyLineProvider);
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final bus = ref.watch(myBusProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final index = line == null ? 0 : routes.indexWhere((r) => r.id == line.id).clamp(0, 99);
    final color = Color.lerp(AppColors.lineColor(index), Colors.white, 0.1)!;
    final live = bus != null && bus.freshness(now) == Freshness.live && !bus.paused;
    final giant = math.min(width * 0.3, 132.0);

    final outline = displayStyle(giant, weight: FontWeight.w800).copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.22),
      height: 0.92,
      letterSpacing: -4,
    );

    return SizedBox(
      height: giant * 2 + 60,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Titre géant, décalé au défilement (parallaxe plus lente).
          Positioned(
            left: 14,
            top: 10 - scrollY * 0.15,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MON', style: outline),
                Padding(
                  padding: EdgeInsets.only(left: giant * 0.55),
                  child: Text('CAR', style: outline),
                ),
              ],
            ),
          ),
          // Le car passe DEVANT le titre (profondeur).
          Positioned(
            left: 0,
            right: 0,
            top: giant * 0.55 + scrollY * 0.08,
            child: Bus3DView(
              lineLabel: bus?.busNumber ?? line?.name.toUpperCase() ?? 'UNIBUS',
              bodyColor: color,
              moving: live,
              height: giant * 1.3 + 60,
              yawOffset: scrollY * 0.006,
            ),
          ),
          Positioned(
            right: 20,
            top: 4,
            child: GestureDetector(
              onTap: () => showLinePicker(context, ref),
              child: LiquidGlass(
                radius: 999,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      line?.name ?? 'Choisir ma ligne',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                    const Icon(Icons.expand_more_rounded, size: 18, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            bottom: 6,
            child: Text(
              '↻  Faites tourner le car du doigt',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Temps d'attente : chiffres roulants géants + prochain arrêt.
class _ArrivalStrip extends ConsumerWidget {
  const _ArrivalStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = ref.watch(effectiveMyLineProvider);
    final bus = ref.watch(myBusProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final stops = line == null ? const <Stop>[] : ref.watch(stopsByRouteProvider).value?[line.id] ?? const <Stop>[];
    final favStopIds = ref.watch(favoritesProvider).stopIds;
    final target = stops.where((s) => favStopIds.contains(s.id)).firstOrNull;
    final eta = (bus != null && line != null)
        ? estimateArrival(bus: bus, route: line, stops: stops, target: target, now: now)
        : null;
    final live = bus != null && bus.freshness(now) == Freshness.live && !bus.paused;

    if (line == null || bus == null) {
      return LiquidGlass(
        radius: 24,
        padding: const EdgeInsets.all(18),
        child: Text(
          line == null
              ? 'Choisissez la ligne que vous prenez pour suivre votre car.'
              : 'Aucun car de ${line.name} ne circule pour le moment.',
          style: const TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600, fontSize: 15),
        ),
      );
    }

    final minutes = eta?.duration == null ? null : (eta!.duration!.inSeconds / 60).round();
    return LiquidGlass(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          RollingText(
            minutes == null ? '--' : (minutes < 1 ? '<1' : minutes.toString().padLeft(2, '0')),
            style: displayStyle(
              64,
              color: live ? Colors.white : StudentColors.muted,
              weight: FontWeight.w800,
            ).copyWith(height: 0.95),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 8),
            child: Text('MIN', style: displayStyle(16, color: StudentColors.muted)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bus.busNumber ?? bus.busId,
                    style: displayStyle(13, color: StudentColors.muted).copyWith(letterSpacing: 1.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    eta?.nextStop == null ? (eta?.reason ?? '') : 'avant ${eta!.nextStop!.name}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  LiveTag(bus: bus, now: now),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau incliné qui fait défiler l'état du réseau en direct.
class _LiveMarquee extends ConsumerWidget {
  const _LiveMarquee();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final buses = ref.watch(liveBusesProvider).values.toList();
    final stopsByRoute = ref.watch(stopsByRouteProvider).value ?? const {};
    final now = DateTime.now();
    final items = <String>['RÉSEAU EN DIRECT'];
    for (final b in buses) {
      final r = routes.where((x) => x.id == b.routeId).firstOrNull;
      if (r == null) continue;
      if (b.freshness(now) != Freshness.live || b.paused) {
        items.add('${b.busNumber ?? ''} · ${r.name.toUpperCase()} · NON ACTUALISÉ');
        continue;
      }
      final eta = estimateArrival(bus: b, route: r, stops: stopsByRoute[r.id] ?? const [], now: now);
      items.add(
        '${b.busNumber ?? ''} · ${r.name.toUpperCase()} · '
        '${eta.duration == null ? 'EN ROUTE' : formatEta(eta.duration!).toUpperCase()}',
      );
    }
    return SizedBox(
      height: 60,
      child: Center(child: Marquee(items: items)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.number, required this.title, this.hint});
  final String number;
  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(number, style: displayStyle(12, color: StudentColors.muted)),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: displayStyle(28))),
          ],
        ),
        const SizedBox(height: 10),
        Container(height: 1, color: StudentColors.hairline),
        if (hint != null) ...[
          const SizedBox(height: 8),
          Text(hint!, style: const TextStyle(color: StudentColors.muted, fontSize: 12.5)),
        ],
      ],
    ),
  );
}

/// Carrousel en profondeur : une carte par ligne, avec son car 3D.
class _NetworkCarousel extends ConsumerStatefulWidget {
  const _NetworkCarousel();

  @override
  ConsumerState<_NetworkCarousel> createState() => _NetworkCarouselState();
}

class _NetworkCarouselState extends ConsumerState<_NetworkCarousel> {
  final _pages = PageController(viewportFraction: 0.8);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final buses = ref.watch(liveBusesProvider);
    if (routes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text('Lignes en cours de chargement…', style: TextStyle(color: StudentColors.muted)),
      );
    }
    return SizedBox(
      height: 330,
      child: PageView.builder(
        controller: _pages,
        itemCount: routes.length,
        itemBuilder: (context, i) => AnimatedBuilder(
          animation: _pages,
          builder: (context, child) {
            final page = _pages.hasClients && _pages.position.haveDimensions ? _pages.page ?? 0 : 0.0;
            final d = (i - page).clamp(-1.5, 1.5);
            return Transform(
              alignment: d > 0 ? Alignment.centerLeft : Alignment.centerRight,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(-d * 0.45)
                ..scaleByDouble(1 - d.abs() * 0.1, 1 - d.abs() * 0.1, 1, 1),
              child: Opacity(opacity: (1 - d.abs() * 0.45).clamp(0.3, 1.0), child: child),
            );
          },
          child: _LineCard(
            route: routes[i],
            index: i,
            live: buses.values.where((b) => b.routeId == routes[i].id && b.freshness() == Freshness.live).length,
          ),
        ),
      ),
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.route, required this.index, required this.live});
  final RouteLine route;
  final int index;
  final int live;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(AppColors.lineColor(index), Colors.white, 0.1)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: GestureDetector(
        onTap: () => context.push('/passager/ligne/${route.id}'),
        child: LiquidGlass(
          radius: 30,
          tint: Color.lerp(const Color(0xFF0B1A3F), color, 0.25)!,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    (index + 1).toString().padLeft(2, '0'),
                    style: displayStyle(40, weight: FontWeight.w800).copyWith(
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 1.2
                        ..color = Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: live > 0
                          ? StudentColors.live.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      live == 0 ? 'Aucun car' : '$live en direct',
                      style: TextStyle(
                        color: live > 0 ? StudentColors.live : StudentColors.muted,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Bus3DView(
                  lineLabel: route.name.toUpperCase(),
                  bodyColor: color,
                  moving: live > 0,
                  interactive: false,
                  height: 170,
                ),
              ),
              Text(route.name, style: displayStyle(22)),
              const SizedBox(height: 4),
              Text(
                'vers ${route.destination}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Décor : la ville de nuit (vraie carte, lignes lumineuses, cars qui
/// bougent), assombrie, avec une légère parallaxe au défilement.
class _CityBackdrop extends ConsumerWidget {
  const _CityBackdrop({required this.parallax});
  final double parallax;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final buses = ref.watch(liveBusesProvider).values.toList();
    return IgnorePointer(
      child: Stack(
        children: [
          Transform.translate(
            offset: Offset(0, -parallax * 0.12),
            child: OverflowBox(
              maxHeight: double.infinity,
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 1.6,
                child: FlutterMap(
                  options: const MapOptions(
                    initialCenter: LatLng(5.3445, -3.9905),
                    initialZoom: 13.6,
                    backgroundColor: StudentColors.night,
                    interactionOptions: InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  children: [
                    nightTileLayer(),
                    PolylineLayer(
                      polylines: [
                        for (var i = 0; i < routes.length; i++)
                          if (routes[i].path.length > 1)
                            ...glowingLine(routes[i].path, Color.lerp(AppColors.lineColor(i), Colors.white, 0.38)!),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        for (final b in buses)
                          Marker(
                            point: b.position,
                            width: 66,
                            height: 54,
                            child: TopViewBusMarker(
                              color: StudentColors.cobalt,
                              freshness: b.freshness(),
                              heading: b.heading,
                              paused: b.paused,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xF2050D24), Color(0x99050D24), Color(0xF7050D24)],
                stops: [0, 0.4, 0.8],
              ),
            ),
            child: SizedBox.expand(),
          ),
        ],
      ),
    );
  }
}

class _FavoriteStops extends ConsumerWidget {
  const _FavoriteStops();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final stopsByRoute = ref.watch(stopsByRouteProvider).value ?? const {};
    final buses = ref.watch(liveBusesProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    final items = [
      for (var i = 0; i < routes.length; i++)
        for (final s in stopsByRoute[routes[i].id] ?? const <Stop>[])
          if (favorites.stopIds.contains(s.id)) (i, routes[i], s),
    ];

    if (items.isEmpty) {
      return const LiquidGlass(
        radius: 22,
        shadow: false,
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.star_outline_rounded, color: StudentColors.accent),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Touchez l\'étoile d\'un arrêt (onglet Lignes) pour voir ici le temps d\'attente.',
                style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (final (i, route, stop) in items)
          Builder(
            builder: (context) {
              Duration? best;
              for (final b in buses.values.where((b) => b.routeId == route.id)) {
                final eta = estimateArrival(
                  bus: b,
                  route: route,
                  stops: stopsByRoute[route.id] ?? const [],
                  target: stop,
                  now: now,
                );
                if (eta.duration != null && (best == null || eta.duration! < best)) best = eta.duration;
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () => showStopSheet(context, stop, route),
                  child: LiquidGlass(
                    radius: 22,
                    shadow: false,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.lineColor(i),
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: [BoxShadow(color: AppColors.lineColor(i), blurRadius: 10)],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                stop.name,
                                style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                              Text(
                                '${route.name} · vers ${route.destination}',
                                style: const TextStyle(color: StudentColors.muted, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          best == null ? '--' : formatEta(best),
                          style: displayStyle(17, color: best == null ? StudentColors.muted : Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Choix de « ma ligne ».
Future<RouteLine?> showLinePicker(BuildContext context, WidgetRef ref) {
  final routes = ref.read(routesProvider).value ?? const <RouteLine>[];
  return showModalBottomSheet<RouteLine>(
    context: context,
    useSafeArea: true,
    backgroundColor: StudentColors.navy,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Quelle ligne prenez-vous ?', style: displayStyle(20)),
          const SizedBox(height: 14),
          if (routes.isEmpty)
            const Text('Lignes indisponibles pour le moment.', style: TextStyle(color: StudentColors.muted)),
          for (var i = 0; i < routes.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                tileColor: Colors.white.withValues(alpha: 0.05),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: StudentColors.hairline),
                ),
                leading: CircleAvatar(
                  backgroundColor: AppColors.lineColor(i),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                ),
                title: Text(
                  routes[i].name,
                  style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                ),
                subtitle: Text('vers ${routes[i].destination}', style: const TextStyle(color: StudentColors.muted)),
                onTap: () {
                  ref.read(myLineProvider.notifier).set(routes[i].id);
                  Navigator.pop(ctx, routes[i]);
                },
              ),
            ),
        ],
      ),
    ),
  );
}
