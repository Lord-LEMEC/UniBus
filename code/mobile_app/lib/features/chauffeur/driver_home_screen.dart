import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/trip.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../widgets/common.dart';
import '../passager/student_style.dart';
import 'driver_controller.dart';
import 'tracking_controller.dart';
import 'widgets/assignment_card.dart';
import 'widgets/driver_glass.dart';
import 'widgets/driver_map.dart';
import 'widgets/driver_ui.dart';
import 'widgets/incident_sheet.dart';
import 'widgets/status_row.dart';
import 'widgets/trip_panel.dart';

/// Tableau de bord du chauffeur (cahier 4.2).
class DriverHomeScreen extends ConsumerWidget {
  const DriverHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth is AuthSignedIn ? auth.user : null;
    final assignment = ref.watch(driverControllerProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: Stack(
        children: [
          // Fond : carte fixe de la ligne, sous un voile bleu nuit (support du verre).
          Positioned.fill(child: DriverBackdrop(route: assignment.value?.route)),
          SafeArea(
            child: Column(
              children: [
                const DemoBanner(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ref.read(driverControllerProvider.notifier).refresh(),
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            AppSpacing.lg,
                            AppSpacing.xl,
                            0,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        formatLongDate(DateTime.now()),
                                        style: text.bodyMedium?.copyWith(
                                          color: StudentColors.muted,
                                        ),
                                      ),
                                      Text(
                                        'Bonjour ${user?.firstName ?? ''}',
                                        style: displayStyle(24),
                                      ),
                                    ],
                                  ),
                                ),
                                _AccountButton(initials: user?.initials ?? '?'),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            AppSpacing.lg,
                            AppSpacing.xl,
                            AppSpacing.xxl,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: assignment.when(
                              skipLoadingOnRefresh: true,
                              loading: () => const _LoadingSkeleton(),
                              error: (e, _) => DriverGlass(
                                padding: EdgeInsets.zero,
                                child: MessageState(
                                  icon: Icons.cloud_off_outlined,
                                  title: 'Affectation indisponible',
                                  message: ApiException.from(e).message,
                                  actionLabel: 'Réessayer',
                                  onAction: () =>
                                      ref.read(driverControllerProvider.notifier).refresh(),
                                ),
                              ),
                              data: (a) => a == null
                                  ? DriverGlass(
                                      padding: EdgeInsets.zero,
                                      child: MessageState(
                                        icon: Icons.directions_bus_outlined,
                                        title: 'Aucun bus attribué',
                                        message:
                                            "L'administration ne vous a pas encore affecté de bus "
                                            'ni de trajet. Tirez vers le bas pour actualiser.',
                                        actionLabel: 'Actualiser',
                                        onAction: () =>
                                            ref.read(driverControllerProvider.notifier).refresh(),
                                      ),
                                    )
                                  : _Dashboard(assignment: a),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dashboard extends ConsumerWidget {
  const _Dashboard({required this.assignment});
  final DriverAssignment assignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = assignment.trip;
    final tracking = ref.watch(trackingControllerProvider);
    final running = trip?.status.isRunning ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DriverStatusRow(),
        ..._alerts(context, ref, tracking),
        const SizedBox(height: AppSpacing.lg),
        AssignmentCard(assignment: assignment, compact: running),
        const SizedBox(height: AppSpacing.lg),
        if (trip == null)
          DriverGlass(
            padding: EdgeInsets.zero,
            child: MessageState(
              icon: Icons.event_busy_outlined,
              title: 'Aucun trajet programmé',
              message: 'Aucun trajet ne vous est attribué pour le moment.',
              actionLabel: 'Actualiser',
              onAction: () => ref.read(driverControllerProvider.notifier).refresh(),
            ),
          )
        else
          TripPanel(trip: trip),
        if (running) ...[
          const SizedBox(height: AppSpacing.lg),
          DriverMap(route: assignment.route, paused: trip?.status == TripStatus.paused),
        ],
        const SizedBox(height: AppSpacing.lg),
        DriverGlass(
          padding: EdgeInsets.zero,
          child: TextButton.icon(
            onPressed: () => showIncidentSheet(context),
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.report_gmailerrorred_outlined, color: AppColors.nightDanger),
            label: const Text('Signaler un incident'),
          ),
        ),
      ],
    );
  }
}

/// Bandeaux d'alerte (maquette lot 03), du plus grave au moins grave.
List<Widget> _alerts(BuildContext context, WidgetRef ref, TrackingState tracking) {
  final online = ref.watch(onlineProvider).value ?? true;
  final location = ref.read(locationServiceProvider);
  final Widget? banner;
  if (tracking.gps == GpsHealth.denied) {
    banner = DriverBanner(
      danger: true,
      icon: Icons.location_disabled_rounded,
      title: 'Position refusée',
      message: "UniBus n'a pas l'autorisation d'utiliser la position.",
      actionLabel: 'Réglages',
      onAction: location.openAppSettings,
    );
  } else if (tracking.gps == GpsHealth.disabled) {
    banner = DriverBanner(
      danger: true,
      icon: Icons.location_off_rounded,
      title: 'Localisation désactivée',
      message: 'Activez la localisation du téléphone pour démarrer le trajet.',
      actionLabel: 'Réglages',
      onAction: location.openLocationSettings,
    );
  } else if (!online && tracking.pending > 0) {
    banner = DriverBanner(
      icon: Icons.cloud_upload_rounded,
      title: '${tracking.pending} position${tracking.pending > 1 ? 's' : ''} en attente',
      message: 'Elles sont gardées et seront envoyées dès le retour du réseau.',
    );
  } else if (online && tracking.lastError != null && tracking.pending > 0) {
    banner = DriverBanner(
      icon: Icons.sync_problem_rounded,
      title: 'Dernier envoi refusé ou impossible',
      message: '${tracking.lastError} Nouvel essai automatique.',
      actionLabel: 'Réessayer',
      onAction: () => ref.read(trackingControllerProvider.notifier).flushNow(),
    );
  } else {
    banner = null;
  }
  return banner == null ? const [] : [const SizedBox(height: AppSpacing.md), banner];
}

class _AccountButton extends ConsumerWidget {
  const _AccountButton({required this.initials});
  final String initials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'Mon compte',
      position: PopupMenuPosition.under,
      onSelected: (value) async {
        if (value != 'logout') return;
        final trip = ref.read(driverControllerProvider).value?.trip;
        if (trip != null && trip.status.isRunning) {
          showSnack(context, 'Terminez le trajet en cours avant de vous déconnecter.', error: true);
          return;
        }
        await ref.read(authControllerProvider.notifier).logout();
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'logout',
          child: ListTile(
            leading: Icon(Icons.logout),
            title: Text('Se déconnecter'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
      child: Avatar(initials: initials),
    );
  }
}

/// Chargement : blocs de verre pâle statiques (pas d'animation côté chauffeur).
class _LoadingSkeleton extends StatelessWidget {
  const _LoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget block(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
    );
    return Column(children: [block(32), block(190), block(170), block(56)]);
  }
}
