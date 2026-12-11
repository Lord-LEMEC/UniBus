import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../models/transit.dart';
import '../../widgets/common.dart';
import '../../widgets/liquid_glass.dart';
import 'student_layout.dart';
import 'student_style.dart';
import 'transit_providers.dart';

/// Onglet Lignes : le réseau en cartes de verre (une, deux ou trois colonnes
/// selon la largeur), chacune avec son trajet et ses cars en direct.
class LinesScreen extends ConsumerWidget {
  const LinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider);
    final buses = ref.watch(liveBusesProvider).values;
    final width = MediaQuery.sizeOf(context).width;
    final gutter = studentGutter(width);
    final count = routes.value?.length ?? 0;
    final live = buses.where((b) => routes.value?.any((r) => r.id == b.routeId) ?? false).length;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(routesProvider.future),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: StudentContent(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(gutter, 28, gutter, 24),
                  child: StudentPageHeader(
                    eyebrow: 'Réseau',
                    title: 'Lignes',
                    summary: routes.hasValue
                        ? Row(
                            children: [
                              Text('$count ${count > 1 ? 'lignes' : 'ligne'}'),
                              const _Dot(),
                              LiveDot(on: live > 0, size: 7),
                              const SizedBox(width: 4),
                              Text(live == 0 ? 'Aucun car en route' : '$live ${live > 1 ? 'cars' : 'car'} en route'),
                            ],
                          )
                        : null,
                  ),
                ),
              ),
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
                  : SliverToBoxAdapter(
                      child: StudentContent(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: gutter),
                          child: _LineGrid(routes: list),
                        ),
                      ),
                    ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text('·'));
}

/// Grille des lignes : colonnes selon la largeur disponible, cartes de même
/// hauteur pour un alignement net.
class _LineGrid extends StatelessWidget {
  const _LineGrid({required this.routes});
  final List<RouteLine> routes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 980 ? 3 : (box.maxWidth >= 620 ? 2 : 1);
      const gap = 16.0;
      final cardWidth = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < routes.length; i++)
            SizedBox(
              width: cardWidth,
              child: StaggeredIn(
                index: i,
                child: LineCard(route: routes[i], index: i),
              ),
            ),
        ],
      );
    },
  );
}

/// Carte d'une ligne : badge numéroté à la couleur de la ligne, trajet
/// départ → terminus, puis cars en direct et nombre d'arrêts.
class LineCard extends ConsumerWidget {
  const LineCard({super.key, required this.route, required this.index});
  final RouteLine route;
  final int index;

  /// Numéro affiché dans le badge : celui du nom (« Ligne 12 » → 12), sinon
  /// le rang de la ligne.
  String get _number => RegExp(r'\d+').firstMatch(route.name)?.group(0) ?? '${index + 1}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = AppColors.lineColor(index);
    final glow = Color.lerp(color, Colors.white, 0.25)!;
    final active = ref.watch(liveBusesProvider.select((m) => m.values.where((b) => b.routeId == route.id).length));
    final stops = ref.watch(stopsByRouteProvider.select((s) => s.value?[route.id]?.length));
    final favorite = ref.watch(favoritesProvider.select((f) => f.routeIds.contains(route.id)));

    return Semantics(
      button: true,
      label:
          '${route.name}, vers ${route.destination}, '
          '${active == 0 ? 'aucun car en route' : '$active ${active > 1 ? 'cars' : 'car'} en route'}',
      child: LiquidGlass(
        radius: 24,
        shadow: false,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                context.push('/passager/ligne/${route.id}');
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _LineBadge(number: _number, color: color),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            route.name,
                            style: displayStyle(17),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            ref.read(favoritesProvider.notifier).toggleRoute(route.id);
                          },
                          icon: Icon(
                            favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: favorite ? AppColors.nightWarning : StudentColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _Journey(from: route.startPoint, to: route.destination, color: glow),
                    ),
                    const SizedBox(height: 18),
                    Container(height: 1, color: StudentColors.hairline),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        LiveDot(on: active > 0, size: 7),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            active == 0 ? 'Aucun car en route' : '$active ${active > 1 ? 'cars' : 'car'} en route',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: active > 0 ? StudentColors.live : StudentColors.muted,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (stops != null) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text('·', style: TextStyle(color: StudentColors.muted)),
                          ),
                          Text(
                            '$stops ${stops > 1 ? 'arrêts' : 'arrêt'}',
                            style: const TextStyle(color: StudentColors.muted, fontSize: 13),
                          ),
                        ],
                        const Spacer(),
                        const Text(
                          'Voir',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge de ligne : carré arrondi plein à la couleur de la ligne.
class _LineBadge extends StatelessWidget {
  const _LineBadge({required this.number, required this.color});
  final String number;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(13),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(color, Colors.white, 0.18)!, color],
      ),
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 16, offset: const Offset(0, 6))],
    ),
    child: Text(number, style: displayStyle(number.length > 2 ? 13 : 17)),
  );
}

/// Trajet en mini-frise : départ (anneau) relié au terminus (point plein).
class _Journey extends StatelessWidget {
  const _Journey({required this.from, required this.to, required this.color});
  final String? from;
  final String to;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget stop(String label, String place, {required bool end}) => Row(
      children: [
        SizedBox(
          width: 14,
          child: Center(
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: end ? color : Colors.transparent,
                border: Border.all(color: color, width: 2),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 86,
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: StudentColors.muted,
              fontSize: 10.5,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            place,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14.5),
          ),
        ),
      ],
    );

    return Column(
      children: [
        stop('Départ', from ?? 'Non précisé', end: false),
        Row(
          children: [
            SizedBox(
              width: 14,
              height: 18,
              child: Center(child: Container(width: 2, color: color.withValues(alpha: 0.55))),
            ),
          ],
        ),
        stop('Terminus', to, end: true),
      ],
    );
  }
}
