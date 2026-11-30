import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/live_bus_map.dart';
import '../../providers/providers.dart';

/// Tableau de bord : vue d'ensemble chiffrée du réseau (cahier des charges, §5.1).
/// La carte des bus en circulation sera ajoutée à l'étape suivante.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dashboardStatsProvider);
    final admin = ref.watch(authProvider);

    final cards = <Widget>[
      StatCard(icon: Icons.directions_bus_outlined, value: '${stats.totalBuses}', label: 'Bus au total'),
      StatCard(icon: Icons.gps_fixed, value: '${stats.activeBuses}', label: 'Bus en circulation', accent: AppColors.liveFg),
      StatCard(icon: Icons.badge_outlined, value: '${stats.drivers}', label: 'Chauffeurs', accent: AppColors.skyDeep),
      StatCard(icon: Icons.school_outlined, value: '${stats.students}', label: 'Étudiants', accent: AppColors.skyDeep),
      StatCard(icon: Icons.route_outlined, value: '${stats.lines}', label: 'Lignes actives'),
      StatCard(icon: Icons.alt_route_outlined, value: '${stats.activeTrips}', label: 'Trajets en cours', accent: AppColors.liveFg),
      StatCard(icon: Icons.report_gmailerrorred_outlined, value: '${stats.openIncidents}', label: 'Incidents ouverts', accent: AppColors.warnFg),
    ];

    return ListView(
      children: [
        // Bandeau d'accueil « liquid glass » : base colorée + verre dépoli.
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              // Base colorée vive (ce que le flou vient dépolir).
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.sky, AppColors.skyDeep],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              ),
              Positioned(
                  top: -30, right: 60, child: _softBlob(Colors.white, 150, 0.28)),
              Positioned(
                  bottom: -40,
                  left: 140,
                  child: _softBlob(AppColors.gold, 170, 0.30)),
              // Couche de verre dépoli par-dessus.
              BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.22),
                        Colors.white.withValues(alpha: 0.05),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bonjour, ${admin?.name ?? 'Administrateur'} 👋',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Vue d\'ensemble du réseau UniBus en temps réel.',
                        style: TextStyle(fontSize: 14, color: AppColors.ink),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeader(
          title: 'Statistiques',
          subtitle: 'Données du réseau (démonstration)',
        ),
        const SizedBox(height: 16),

        // Grille de cartes « liquid glass » sur fond décoratif.
        GlassBackdrop(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final columns = width >= 1100
                  ? 4
                  : width >= 760
                      ? 3
                      : width >= 480
                          ? 2
                          : 1;
              const gap = 16.0;
              final cardWidth = (width - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final c in cards)
                    SizedBox(width: cardWidth, child: c),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: 28),
        const SectionHeader(
          title: 'Carte des bus en circulation',
          subtitle: 'Position et fraîcheur GPS en temps réel',
        ),
        const SizedBox(height: 16),
        const SizedBox(
          height: 420,
          child: LiveBusMap(tag: 'dashboard'),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Halo diffus coloré, utilisé en décor derrière le verre dépoli.
Widget _softBlob(Color color, double size, double alpha) {
  return IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: 0.0),
          ],
        ),
      ),
    ),
  );
}
