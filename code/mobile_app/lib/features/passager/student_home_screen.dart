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
import '../../widgets/basemap.dart';
import '../../widgets/common.dart';
import '../../widgets/liquid_glass.dart';
import 'bus_3d.dart';
import 'bus_sheet.dart';
import 'eta.dart';
import 'map_screen.dart' show kFloatingNavSpace;
import 'night_map.dart';
import 'student_motion.dart';
import 'student_providers.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Accueil étudiant « Mon car » (maquette Claude Design, lot 04) : titre
/// géant derrière le vrai car IUA en 3D sur son plateau (vues rapides et
/// angle affiché), temps d'attente avec son état, bandeau du réseau,
/// carrousel des lignes, mes arrêts. L'action principale reste sous le pouce.
class StudentHomeScreen extends ConsumerStatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  ConsumerState<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

/// État de « mon car », d'où découlent la carte d'attente et le bouton.
enum _CarState { noLine, noBus, live, stale, paused }

class _MyCar {
  const _MyCar({required this.state, this.line, this.index = 0, this.bus, this.eta});
  final _CarState state;
  final RouteLine? line;
  final int index;
  final BusLocation? bus;
  final EtaResult? eta;

  int? get minutes => eta?.duration == null ? null : (eta!.duration!.inSeconds / 60).round();
}

_MyCar _readMyCar(WidgetRef ref) {
  final line = ref.watch(effectiveMyLineProvider);
  if (line == null) return const _MyCar(state: _CarState.noLine);
  final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
  final index = math.max(0, routes.indexWhere((r) => r.id == line.id));
  final bus = ref.watch(myBusProvider);
  if (bus == null) return _MyCar(state: _CarState.noBus, line: line, index: index);
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  final stops = ref.watch(stopsByRouteProvider).value?[line.id] ?? const <Stop>[];
  final favStopIds = ref.watch(favoritesProvider).stopIds;
  final target = stops.where((s) => favStopIds.contains(s.id)).firstOrNull;
  final eta = estimateArrival(bus: bus, route: line, stops: stops, target: target, now: now);
  // Une position ancienne n'est jamais présentée « en direct ».
  final state = bus.paused
      ? _CarState.paused
      : bus.freshness(now) == Freshness.live
      ? _CarState.live
      : _CarState.stale;
  return _MyCar(state: state, line: line, index: index, bus: bus, eta: eta);
}

class _StudentHomeScreenState extends ConsumerState<StudentHomeScreen> {
  final _scroll = ScrollController();
  final _ctaKey = GlobalKey();
  final _car = Bus3DController();
  double _scrollY = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => setState(() => _scrollY = _scroll.offset));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _car.dispose();
    super.dispose();
  }

  /// Transition circulaire depuis le bouton, puis la carte.
  Future<void> _openMap({String? routeId, String? busId}) async {
    HapticFeedback.mediumImpact();
    final box = _ctaKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null
        ? MediaQuery.sizeOf(context).center(Offset.zero)
        : box.localToGlobal(box.size.centerRight(const Offset(-40, 0)));
    await circularReveal(
      context,
      origin: origin,
      onCovered: () {
        ref.read(mapFilterProvider.notifier).set(routeId);
        if (routeId != null) ref.read(mapFocusProvider.notifier).request(routeId: routeId, busId: busId);
        ref.read(passengerTabProvider.notifier).select(StudentTab.map);
      },
    );
  }

  Future<void> _onMainAction(_MyCar car) async {
    switch (car.state) {
      case _CarState.noLine:
        await showLinePicker(context, ref);
      case _CarState.noBus:
        await _openMap();
      case _CarState.live:
      case _CarState.stale:
      case _CarState.paused:
        await _openMap(routeId: car.line!.id, busId: car.bus?.busId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth is AuthSignedIn ? auth.user : null;
    final hour = DateTime.now().hour;
    final width = MediaQuery.sizeOf(context).width;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final car = _readMyCar(ref);

    final (label, caption, icon) = switch (car.state) {
      _CarState.noLine => ('Choisir ma ligne', 'Pour suivre votre car', Icons.keyboard_arrow_up_rounded),
      _CarState.noBus => ('Voir le réseau', 'Les cars des autres lignes sur la carte', Icons.map_rounded),
      _CarState.stale => (
        'Où est mon car ?',
        'Voir sa dernière position (${formatTime(car.bus!.recordedAt)})',
        Icons.arrow_forward_rounded,
      ),
      _CarState.paused => ('Où est mon car ?', 'Voir où il est en pause', Icons.arrow_forward_rounded),
      // Une fois la page défilée, le bouton rappelle le temps d'attente.
      _CarState.live => (
        'Où est mon car ?',
        _scrollY > 180 && car.minutes != null
            ? '${car.bus!.busNumber ?? car.bus!.busId} · ${car.minutes! < 1 ? '< 1' : car.minutes} min · en direct'
            : 'Le voir en direct sur la carte',
        Icons.arrow_forward_rounded,
      ),
    };

    return Stack(
      children: [
        // Découpé : sans cela, la carte décalée au défilement déborde vers le haut
        // et recouvre le bandeau du mode démo.
        Positioned.fill(
          child: ClipRect(child: CityBackdrop(parallax: _scrollY)),
        ),
        const Positioned.fill(child: GrainOverlay()),
        SafeArea(
          bottom: false,
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.only(bottom: kFloatingNavSpace + bottom + 110),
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
              _Hero(scrollY: _scrollY, width: width, car: car, controller: _car),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _ArrivalCard(car: car),
              ),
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
        // Action principale toujours sous le pouce, au-dessus des onglets.
        Positioned(
          left: 20,
          right: 20,
          bottom: kFloatingNavSpace + bottom + 4,
          child: KeyedSubtree(
            key: _ctaKey,
            child: PressableButton(label: label, caption: caption, icon: icon, onPressed: () => _onMainAction(car)),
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

/// Bloc principal : « MON CAR » en lettres géantes détourées derrière le vrai
/// car 3D ; sous le plateau, l'angle affiché et les vues rapides.
class _Hero extends ConsumerWidget {
  const _Hero({required this.scrollY, required this.width, required this.car, required this.controller});
  final double scrollY;
  final double width;
  final _MyCar car;
  final Bus3DController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = car.line;
    final color = Color.lerp(AppColors.lineColor(car.index), Colors.white, 0.1)!;
    final giant = math.min(width * 0.3, 132.0);

    final outline = displayStyle(giant, weight: FontWeight.w800).copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.22),
      height: 0.92,
      letterSpacing: -4,
    );

    return Column(
      children: [
        SizedBox(
          height: giant * 2 + 40,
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
              // Le car passe DEVANT le titre (profondeur). Grisé si aucun car ne roule.
              Positioned(
                left: 0,
                right: 0,
                top: giant * 0.55 + scrollY * 0.08,
                child: Bus3DView(
                  controller: controller,
                  dim: car.state == _CarState.noBus,
                  lineLabel: car.bus?.busNumber ?? line?.name.toUpperCase() ?? 'UNIBUS',
                  bodyColor: color,
                  moving: car.state == _CarState.live,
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
                        if (line == null)
                          const Icon(Icons.add_rounded, size: 18, color: Colors.white)
                        else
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
            ],
          ),
        ),
      ],
    );
  }
}

/// Temps d'attente et état du car : en direct, position ancienne, en pause,
/// aucun car, aucune ligne. Jamais « en direct » pour une position ancienne.
class _ArrivalCard extends ConsumerWidget {
  const _ArrivalCard({required this.car});
  final _MyCar car;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const orange = AppColors.nightWarning;
    final bus = car.bus;

    Widget tag(String text, Color color, {IconData? icon}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 13, color: color)
          else
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ],
      ),
    );

    // Chiffres absents : deux plaquettes grises (« estimation impossible »).
    Widget blanks() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 2; i++)
          Container(
            margin: const EdgeInsets.only(right: 6, bottom: 10),
            width: 28,
            height: 18,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );

    Widget numbers({
      required Widget big,
      required String l1,
      required String l2,
      Color l2Color = Colors.white,
      required String l3,
    }) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          big,
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 8),
            child: Text('MIN', style: displayStyle(16, color: StudentColors.muted)),
          ),
          const VerticalDivider(width: 28, thickness: 1, color: StudentColors.hairline),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (l1.isNotEmpty) Text(l1, style: const TextStyle(color: StudentColors.muted, fontSize: 12.5)),
                  Text(
                    l2,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: l2Color, fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  Text(l3, style: const TextStyle(color: StudentColors.muted, fontSize: 11.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final header = <Widget>[];
    Widget body;
    switch (car.state) {
      case _CarState.noLine:
        final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quelle ligne prenez-vous ?', style: displayStyle(19)),
            const SizedBox(height: 6),
            const Text(
              'Choisissez-la pour voir votre car et son temps d\'attente.',
              style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < routes.length; i++)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(myLineProvider.notifier).set(routes[i].id);
                    },
                    child: LiquidGlass(
                      radius: 999,
                      shadow: false,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: Color.lerp(AppColors.lineColor(i), Colors.white, 0.2),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            routes[i].name,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      case _CarState.noBus:
        header.add(tag('Aucun car en service', AppColors.nightDanger));
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Aucun car de la ${car.line!.name} ne circule pour le moment.', style: displayStyle(19)),
            const SizedBox(height: 8),
            const Text(
              'Le temps d\'attente s\'affichera dès qu\'un car démarre son trajet.',
              style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
            ),
          ],
        );
      case _CarState.live:
        final m = car.minutes;
        header.add(tag('En direct', StudentColors.live));
        body = numbers(
          big: RollingText(
            m == null ? '--' : (m < 1 ? '<1' : m.toString().padLeft(2, '0')),
            style: displayStyle(64, weight: FontWeight.w800).copyWith(height: 0.95),
          ),
          l1: car.eta?.nextStop == null ? '' : 'avant',
          l2: car.eta?.nextStop?.name ?? (car.eta?.reason ?? 'Estimation indisponible'),
          l3: 'Estimation',
        );
      case _CarState.stale:
        header.add(tag('Non actualisée · ${formatTime(bus!.recordedAt)}', orange));
        body = numbers(
          big: blanks(),
          l1: 'Dernière position',
          l2: 'à ${formatTime(bus.recordedAt)}',
          l2Color: orange,
          l3: 'Estimation impossible',
        );
      case _CarState.paused:
        header.add(tag('En pause depuis ${formatTime(bus!.recordedAt)}', Colors.white, icon: Icons.pause_rounded));
        body = numbers(big: blanks(), l1: 'Trajet suspendu', l2: 'par le chauffeur', l3: 'Estimation en attente');
    }

    return LiquidGlass(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header.isNotEmpty || bus != null) ...[
            Row(
              children: [
                ...header,
                const Spacer(),
                if (bus != null)
                  Text(
                    bus.busNumber ?? bus.busId,
                    style: displayStyle(13, color: StudentColors.muted).copyWith(letterSpacing: 1.5),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          body,
        ],
      ),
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
    final myLine = ref.watch(effectiveMyLineProvider);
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
            mine: myLine?.id == routes[i].id,
            cars: buses.values.where((b) => b.routeId == routes[i].id).length,
            live: buses.values.where((b) => b.routeId == routes[i].id && b.freshness() == Freshness.live).length,
          ),
        ),
      ),
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.route,
    required this.index,
    required this.mine,
    required this.cars,
    required this.live,
  });
  final RouteLine route;
  final int index;
  final bool mine;
  final int cars;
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
          tint: Color.lerp(StudentColors.glassTint, color, 0.25)!,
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
                  if (mine)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      child: const Text(
                        'Ma ligne',
                        style: TextStyle(color: StudentColors.ink, fontWeight: FontWeight.w800, fontSize: 11.5),
                      ),
                    )
                  else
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
                  dim: cars == 0,
                  moving: live > 0,
                  interactive: false,
                  height: 170,
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                  if (cars > 0)
                    Text(
                      '$cars car${cars > 1 ? 's' : ''}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Décor de l'espace étudiant (Mon car, Lignes, Profil) : la ville de nuit (vraie carte, lignes lumineuses, cars qui
/// bougent), assombrie, avec une légère parallaxe au défilement.
class CityBackdrop extends ConsumerWidget {
  const CityBackdrop({super.key, this.parallax = 0});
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
                    basemapLayer(ref.watch(studentBasemapProvider), fallback: nightTileLayer),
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
                colors: [StudentColors.veilStrong, StudentColors.veilMedium, StudentColors.veilDense],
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

/// Mes arrêts : un seul panneau en verre, une rangée par arrêt.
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiquidGlass(
          radius: 22,
          shadow: false,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (var k = 0; k < items.length; k++)
                Builder(
                  builder: (context) {
                    final (i, route, stop) = items[k];
                    Duration? best;
                    var anyBus = false;
                    for (final b in buses.values.where((b) => b.routeId == route.id)) {
                      anyBus = true;
                      if (b.freshness(now) != Freshness.live || b.paused) continue;
                      final eta = estimateArrival(
                        bus: b,
                        route: route,
                        stops: stopsByRoute[route.id] ?? const [],
                        target: stop,
                        now: now,
                      );
                      if (eta.duration != null && (best == null || eta.duration! < best)) best = eta.duration;
                    }
                    final lineColor = Color.lerp(AppColors.lineColor(i), Colors.white, 0.15)!;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showStopSheet(context, stop, route),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: k == items.length - 1
                              ? null
                              : const Border(bottom: BorderSide(color: StudentColors.hairline)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 36,
                              decoration: BoxDecoration(color: lineColor, borderRadius: BorderRadius.circular(2)),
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
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  best == null ? (anyBus ? '--' : 'Aucun car') : formatEta(best),
                                  style: displayStyle(16, color: best == null ? StudentColors.muted : Colors.white),
                                ),
                                Text(
                                  best != null ? 'En direct' : (anyBus ? 'Non actualisé' : 'Ligne à l\'arrêt'),
                                  style: TextStyle(
                                    color: best != null ? StudentColors.live : StudentColors.muted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Les heures d\'arrivée sont des estimations, pas des heures garanties.',
          style: TextStyle(color: StudentColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

/// Choix de « ma ligne » : grands numéros détourés à la couleur de la ligne,
/// nombre de cars en direct, coche sur la ligne actuelle.
Future<RouteLine?> showLinePicker(BuildContext context, WidgetRef ref) {
  final routes = ref.read(routesProvider).value ?? const <RouteLine>[];
  final current = ref.read(effectiveMyLineProvider);
  final buses = ref.read(liveBusesProvider).values.toList();
  return showModalBottomSheet<RouteLine>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: StudentColors.navy,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Quelle ligne prenez-vous ?', style: displayStyle(22))),
              IconButton(
                tooltip: 'Fermer',
                onPressed: () => Navigator.pop(ctx),
                style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.08)),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
          const Text(
            'Vous pourrez en changer à tout moment.',
            style: TextStyle(color: StudentColors.muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          if (routes.isEmpty)
            const Text('Lignes indisponibles pour le moment.', style: TextStyle(color: StudentColors.muted)),
          for (var i = 0; i < routes.length; i++)
            Builder(
              builder: (_) {
                final r = routes[i];
                final selected = current?.id == r.id;
                final live = buses.where((b) => b.routeId == r.id && b.freshness() == Freshness.live).length;
                final color = Color.lerp(AppColors.lineColor(i), Colors.white, 0.3)!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.white.withValues(alpha: selected ? 0.1 : 0.04),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: selected ? Colors.white.withValues(alpha: 0.7) : StudentColors.hairline),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        ref.read(myLineProvider.notifier).set(r.id);
                        Navigator.pop(ctx, r);
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(
                                (i + 1).toString().padLeft(2, '0'),
                                style: displayStyle(34, weight: FontWeight.w800).copyWith(
                                  foreground: Paint()
                                    ..style = PaintingStyle.stroke
                                    ..strokeWidth = 1.4
                                    ..color = color,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    '${r.startPoint ?? 'Campus'} → ${r.destination}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: StudentColors.muted),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    live == 0
                                        ? '● Aucun car en service'
                                        : '● $live car${live > 1 ? 's' : ''} en direct',
                                    style: TextStyle(
                                      color: live == 0 ? StudentColors.muted : StudentColors.live,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                              color: selected ? Colors.white : StudentColors.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    ),
  );
}
