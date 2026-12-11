import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/bus_location.dart';
import '../../models/transit.dart';
import '../../widgets/common.dart';
import 'bus_sheet.dart';
import 'eta.dart';
import 'student_home_screen.dart' show CityBackdrop;
import 'student_motion.dart';
import 'student_providers.dart';
import 'transit_providers.dart';

/// Détail d'une ligne : arrêts dans l'ordre, bus en route et ETA par arrêt.
class LineDetailScreen extends ConsumerWidget {
  const LineDetailScreen({super.key, required this.routeId});
  final String routeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final index = routes.indexWhere((r) => r.id == routeId);
    if (index < 0) {
      return _OnCity(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: _bar(),
          body: const MessageState(
            icon: Icons.route_outlined,
            title: 'Ligne introuvable',
            message: "Cette ligne n'existe plus ou a été désactivée.",
          ),
        ),
      );
    }
    final route = routes[index];
    final color = AppColors.lineColor(index);
    final stops = ref.watch(stopsByRouteProvider).value?[routeId] ?? const <Stop>[];
    final buses = ref.watch(liveBusesProvider).values.where((b) => b.routeId == routeId).toList();
    final favorites = ref.watch(favoritesProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final text = Theme.of(context).textTheme;

    return _OnCity(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _bar(
          title: Text(route.name),
          actions: [
            IconButton(
              tooltip: 'Favori',
              onPressed: () => ref.read(favoritesProvider.notifier).toggleRoute(route.id),
              icon: Icon(
                favorites.routeIds.contains(route.id) ? Icons.star_rounded : Icons.star_outline_rounded,
                color: favorites.routeIds.contains(route.id) ? AppColors.warning : null,
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Text('Vers ${route.destination}', style: text.titleLarge),
            if (route.startPoint != null)
              Text('Depuis ${route.startPoint}', style: text.bodyMedium?.copyWith(color: AppColors.textMuted)),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.tonalIcon(
              onPressed: () {
                ref.read(mapFilterProvider.notifier).set(route.id);
                ref.read(passengerTabProvider.notifier).select(StudentTab.map);
                context.pop();
              },
              icon: const Icon(Icons.map_outlined),
              label: const Text('Voir la ligne sur la carte'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Bus en route', style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            if (buses.isEmpty)
              Text(
                'Aucun bus en circulation sur cette ligne.',
                style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
              )
            else
              for (final b in buses)
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: ListTile(
                    onTap: () => showBusSheet(context, b.busId),
                    leading: Icon(Icons.directions_bus_rounded, color: color),
                    title: Text('Bus ${b.busNumber ?? b.busId}'),
                    subtitle: Align(
                      alignment: Alignment.centerLeft,
                      child: FreshnessPill(bus: b, now: now, dense: true),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
            const SizedBox(height: AppSpacing.xl),
            Text('Arrêts (${stops.length})', style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < stops.length; i++)
              _StopRow(
                stop: stops[i],
                color: color,
                first: i == 0,
                last: i == stops.length - 1,
                favorite: favorites.stopIds.contains(stops[i].id),
                onFavorite: () => ref.read(favoritesProvider.notifier).toggleStop(stops[i].id),
                nextEta: _bestEta(buses, route, stops, stops[i], now),
              ),
          ],
        ),
      ),
    );
  }

  /// Barre du haut transparente : la ville de nuit passe dessous.
  static AppBar _bar({Widget? title, List<Widget>? actions}) => AppBar(
    title: title,
    actions: actions,
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
  );

  /// Meilleure estimation parmi les bus de la ligne qui n'ont pas dépassé l'arrêt.
  static String? _bestEta(List<BusLocation> buses, RouteLine route, List<Stop> stops, Stop stop, DateTime now) {
    Duration? best;
    for (final b in buses) {
      final eta = estimateArrival(bus: b, route: route, stops: stops, target: stop, now: now);
      if (eta.duration != null && (best == null || eta.duration! < best)) best = eta.duration;
    }
    return best == null ? null : formatEta(best);
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.color,
    required this.first,
    required this.last,
    required this.favorite,
    required this.onFavorite,
    this.nextEta,
  });

  final Stop stop;
  final Color color;
  final bool first;
  final bool last;
  final bool favorite;
  final VoidCallback onFavorite;
  final String? nextEta;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Expanded(child: Container(width: 4, color: first ? Colors.transparent : color)),
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 4),
                  ),
                ),
                Expanded(child: Container(width: 4, color: last ? Colors.transparent : color)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(stop.name, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (nextEta != null)
                    Text(
                      'Prochain bus : $nextEta (estimation)',
                      style: text.bodySmall?.copyWith(color: AppColors.success),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
            onPressed: onFavorite,
            icon: Icon(
              favorite ? Icons.star_rounded : Icons.star_outline_rounded,
              color: favorite ? AppColors.warning : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Même décor que Mon car (la ville de nuit) derrière la page.
class _OnCity extends StatelessWidget {
  const _OnCity({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned.fill(child: ClipRect(child: CityBackdrop())),
      const Positioned.fill(child: GrainOverlay()),
      child,
    ],
  );
}
