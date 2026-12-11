import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/bus_location.dart';
import '../../models/transit.dart';
import '../../widgets/common.dart';
import 'eta.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Pastille de fraîcheur : « En direct », « Non actualisée », « Indisponible ».
class FreshnessPill extends StatelessWidget {
  const FreshnessPill({super.key, required this.bus, required this.now, this.dense = false});
  final BusLocation bus;
  final DateTime now;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (bus.paused) {
      return StatusPill(icon: Icons.pause_rounded, label: 'En pause', tone: Tone.warning, dense: dense);
    }
    return switch (bus.freshness(now)) {
      Freshness.live => StatusPill(icon: Icons.sensors_rounded, label: 'En direct', tone: Tone.success, dense: dense),
      Freshness.stale => StatusPill(
        icon: Icons.history_rounded,
        label: 'Position non actualisée · ${formatTime(bus.recordedAt)}',
        tone: Tone.warning,
        dense: dense,
      ),
      Freshness.unavailable => StatusPill(
        icon: Icons.location_disabled_outlined,
        label: 'Position indisponible',
        tone: Tone.danger,
        dense: dense,
      ),
    };
  }
}

Future<void> showBusSheet(BuildContext context, String busId) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  builder: (_) => BusSheet(busId: busId),
);

/// Fiche bus (cahier 4.3) : identifiant, ligne, destination, vitesse,
/// prochain arrêt, distance restante, ETA et dernière actualisation.
class BusSheet extends ConsumerWidget {
  const BusSheet({super.key, required this.busId});
  final String busId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bus = ref.watch(liveBusesProvider.select((m) => m[busId]));
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
    final stopsByRoute = ref.watch(stopsByRouteProvider).value ?? const {};
    final text = Theme.of(context).textTheme;

    if (bus == null) {
      return const MessageState(
        icon: Icons.flag_outlined,
        title: 'Trajet terminé',
        message: "Ce bus n'est plus en circulation.",
      );
    }
    final routeIndex = routes.indexWhere((r) => r.id == bus.routeId);
    final route = routeIndex >= 0 ? routes[routeIndex] : null;
    final color = AppColors.lineColor(routeIndex < 0 ? 0 : routeIndex);
    final eta = route == null
        ? null
        : estimateArrival(bus: bus, route: route, stops: stopsByRoute[route.id] ?? const [], now: now);
    final live = bus.freshness(now) == Freshness.live && !bus.paused;

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(Icons.directions_bus_rounded, color: color, size: 28),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bus ${bus.busNumber ?? bus.busId}', style: displayStyle(22)),
                    Text(
                      route == null ? 'Ligne inconnue' : '${route.name} · vers ${route.destination}',
                      style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: FreshnessPill(bus: bus, now: now),
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Prochain arrêt', style: text.bodySmall?.copyWith(color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text(eta?.nextStop?.name ?? '-', style: text.titleMedium),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    _Info(
                      label: 'Arrivée estimée',
                      value: eta?.duration == null ? 'Indisponible' : formatEta(eta!.duration!),
                      emphasis: eta?.reliability == EtaReliability.good,
                    ),
                    _Info(
                      label: 'Distance',
                      value: eta?.distanceMeters == null ? '-' : formatDistance(eta!.distanceMeters!),
                    ),
                    _Info(label: 'Vitesse', value: !live || bus.speed == null ? '-' : '${bus.speed!.round()} km/h'),
                  ],
                ),
                if (eta?.reason != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      const Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(eta!.reason!, style: text.bodySmall?.copyWith(color: AppColors.warning)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Dernière actualisation : ${formatTimeSeconds(bus.recordedAt)} (${formatAgo(bus.recordedAt, now)}). '
            "L'heure d'arrivée est une estimation, pas une heure garantie.",
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.value, this.emphasis = false});
  final String label;
  final String value;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall?.copyWith(color: AppColors.textMuted)),
          Text(
            value,
            style: text.titleMedium?.copyWith(color: emphasis ? Theme.of(context).colorScheme.primary : null),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

Future<void> showStopSheet(BuildContext context, Stop stop, RouteLine route) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  builder: (_) => _StopSheet(stop: stop, route: route),
);

/// Fiche arrêt : bus de la ligne qui approchent, avec ETA.
class _StopSheet extends ConsumerWidget {
  const _StopSheet({required this.stop, required this.route});
  final Stop stop;
  final RouteLine route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final buses = ref.watch(liveBusesProvider).values.where((b) => b.routeId == route.id).toList();
    final stops = ref.watch(stopsByRouteProvider).value?[route.id] ?? const <Stop>[];
    final favorite = ref.watch(favoritesProvider.select((f) => f.stopIds.contains(stop.id)));
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stop.name, style: text.titleLarge),
                    Text(
                      '${route.name} · vers ${route.destination}',
                      style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
                onPressed: () => ref.read(favoritesProvider.notifier).toggleStop(stop.id),
                icon: Icon(
                  favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: favorite ? AppColors.warning : null,
                  size: 30,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (buses.isEmpty)
            Text(
              'Aucun bus de cette ligne en circulation.',
              style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
            )
          else
            for (final bus in buses)
              Builder(
                builder: (context) {
                  final eta = estimateArrival(bus: bus, route: route, stops: stops, target: stop, now: now);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.directions_bus_rounded),
                    title: Text('Bus ${bus.busNumber ?? bus.busId}'),
                    subtitle: Text(
                      eta.reason ?? (eta.distanceMeters == null ? '' : 'À ${formatDistance(eta.distanceMeters!)}'),
                    ),
                    trailing: Text(eta.duration == null ? '-' : formatEta(eta.duration!), style: text.titleMedium),
                  );
                },
              ),
        ],
      ),
    );
  }
}
