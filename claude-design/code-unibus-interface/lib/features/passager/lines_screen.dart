import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../models/transit.dart';
import '../../widgets/common.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Liste des lignes avec nombre de bus en circulation.
class LinesScreen extends ConsumerWidget {
  const LinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider);
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(routesProvider.future),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.md),
              sliver: SliverToBoxAdapter(child: Text('Lignes', style: displayStyle(28))),
            ),
            routes.when(
              loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
              error: (e, _) => SliverFillRemaining(
                child: MessageState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Lignes indisponibles',
                  message: ApiException.from(e).message,
                  actionLabel: 'Réessayer',
                  onAction: () => ref.invalidate(routesProvider),
                ),
              ),
              data: (list) => list.isEmpty
                  ? const SliverFillRemaining(
                      child: MessageState(
                        icon: Icons.route_outlined,
                        title: 'Aucune ligne',
                        message: "Aucune ligne n'est encore publiée.",
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                      sliver: SliverList.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                        itemBuilder: (_, i) => RouteTile(route: list[i], index: i),
                      ),
                    ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
          ],
        ),
      ),
    );
  }
}

class RouteTile extends ConsumerWidget {
  const RouteTile({super.key, required this.route, required this.index});
  final RouteLine route;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = AppColors.lineColor(index);
    final active = ref.watch(liveBusesProvider.select((m) => m.values.where((b) => b.routeId == route.id).length));
    final favorite = ref.watch(favoritesProvider.select((f) => f.routeIds.contains(route.id)));
    final text = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/passager/ligne/${route.id}'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 48,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(route.name, style: text.titleMedium),
                    Text(
                      '${route.startPoint ?? ''}${route.startPoint != null ? ' → ' : 'Vers '}${route.destination}',
                      style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    StatusPill(
                      dense: true,
                      icon: Icons.directions_bus_rounded,
                      label: active == 0 ? 'Aucun bus en route' : '$active bus en route',
                      tone: active == 0 ? Tone.neutral : Tone.success,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
                onPressed: () => ref.read(favoritesProvider.notifier).toggleRoute(route.id),
                icon: Icon(
                  favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: favorite ? AppColors.warning : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
